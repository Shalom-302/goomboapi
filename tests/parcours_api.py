"""Parcours de GOOMBO joués contre l'API réelle : `python D:/agentsys/agentsys.py parcours goombo`.

Couvre le CONTRAT.md : référentiels et catalogue, lecture du jeu de démonstration, disponibilité,
cycle complet d'un bara (diffusion par cercles, premier arrivé premier pris, chat, démarrage, fin,
avis croisés, réputation), désistement, mise à l'écart, chevauchement, annulation en cours,
confidentialité des positions, signalements, modération, suspension, back-office, temps réel
(WebSocket `/api/v1/ws`, client écrit en bibliothèque standard).

Limites de débit à respecter (par adresse et par chemin) : 10 demandes de code en 10 minutes
(dix `p.login`, les connexions suivantes passent par `_login_ip` avec une autre adresse cliente),
20 `POST /jobs`, 10 `POST /reports`.
"""
import base64
import hashlib
import json
import math
import os
import re
import socket
import struct
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timedelta, timezone

REFUS = (401, 403, 404)
INVALIDE = (400, 422)
ANGRE = (5.3960, -3.9905)
LIEU = (5.3962, -3.9907)  # lieu exact des bara du scénario


# --- outils -----------------------------------------------------------------
def _items(d):
    return d.get('items', []) if isinstance(d, dict) else (d or [])


def _hav(a, b):
    p1, p2 = math.radians(a[0]), math.radians(b[0])
    x = math.sin((p2 - p1) / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(math.radians(b[1] - a[1]) / 2) ** 2
    return 2 * 6_371_000 * math.asin(min(1.0, math.sqrt(x)))


def _served(m):
    return max(100, int(round(m / 100.0)) * 100)


def _blur(lat, lng, cell=0.005):
    return round((math.floor(lat / cell) + 0.5) * cell, 6), round((math.floor(lng / cell) + 0.5) * cell, 6)


def _when(days, hour):
    return (datetime.now(timezone.utc) + timedelta(days=days)).replace(hour=hour, minute=0, second=0, microsecond=0).isoformat()


def _notifs(p, tok, job_id=None, kind=None):
    """Toutes mes notifications (toutes pages), filtrées."""
    out, page = [], 1
    while page < 20:
        c, d = p.call('GET', f'/notifications?size=50&page={page}', tok)
        if c != 200:
            break
        out += _items(d)
        if page >= (d.get('total_pages') or 1):
            break
        page += 1
    return [n for n in out if (job_id is None or n.get('job_id') == job_id) and (kind is None or n.get('kind') == kind)]


def _login_ip(p, phone, ip):
    """Connexion depuis une autre adresse cliente (la limite de 10 codes en 10 minutes est par adresse).
    Rend (code, data) de verify-otp, ou celui de request-otp s'il est refusé."""
    def post(path, body):
        req = urllib.request.Request(p.base + path, data=json.dumps(body).encode(), method='POST',
                                     headers={'Content-Type': 'application/json', 'X-Forwarded-For': ip})
        try:
            with urllib.request.urlopen(req, timeout=30) as res:
                payload = json.loads(res.read())
        except urllib.error.HTTPError as exc:
            try:
                payload = json.loads(exc.read())
            except ValueError:
                payload = {'code': exc.code}
        code = payload.get('code', 0)
        return code, (payload.get('data') if code == 200 else payload)

    c, d = post('/auth/whatsapp/request-otp', {'phone': phone})
    if c != 200:
        return c, d
    otp = None
    for _ in range(12):
        time.sleep(1)
        found = re.findall(re.escape(phone[-8:]) + r'.*?not sent: .*?(\d{6})', p.stack.logs(120))
        if found:
            otp = found[-1]
            break
    return post('/auth/whatsapp/verify-otp', {'phone': phone, 'code': otp or '000000'})


class WS:
    """Client WebSocket minimal (RFC 6455) : poignée de main HTTP Upgrade, trames masquées."""

    def __init__(self, root):
        u = urllib.parse.urlparse(root)
        self.sock = socket.create_connection((u.hostname, u.port), timeout=10)
        key = base64.b64encode(os.urandom(16)).decode()
        self.sock.sendall((f'GET /api/v1/ws HTTP/1.1\r\nHost: {u.netloc}\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n'
                           f'Sec-WebSocket-Key: {key}\r\nSec-WebSocket-Version: 13\r\n\r\n').encode())
        self.buf = b''
        while b'\r\n\r\n' not in self.buf:
            chunk = self.sock.recv(4096)
            if not chunk:
                break
            self.buf += chunk
        head, _, self.buf = self.buf.partition(b'\r\n\r\n')
        expected = base64.b64encode(hashlib.sha1((key + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').encode()).digest())
        self.upgraded = head.startswith(b'HTTP/1.1 101') and expected in head
        self.inbox = []      # messages JSON reçus, pas encore consommés
        self.closed = None   # code de fermeture reçu

    def _frame(self, opcode, payload):
        mask = os.urandom(4)
        n = len(payload)
        head = bytes([0x80 | opcode]) + (bytes([0x80 | n]) if n < 126 else bytes([0x80 | 126]) + struct.pack('>H', n))
        self.sock.sendall(head + mask + bytes(b ^ mask[i % 4] for i, b in enumerate(payload)))

    def send(self, obj):
        self._frame(1, (obj if isinstance(obj, str) else json.dumps(obj)).encode())

    def _need(self, n, deadline):
        while len(self.buf) < n:
            left = deadline - time.time()
            if left <= 0:
                return False
            self.sock.settimeout(left)
            try:
                chunk = self.sock.recv(4096)
            except (socket.timeout, TimeoutError):
                return False
            except OSError:
                self.closed = self.closed or 1006
                return False
            if not chunk:
                self.closed = self.closed or 1006
                return False
            self.buf += chunk
        return True

    def _pump(self, deadline):
        """Lit une trame si elle arrive avant l'échéance. Faux : rien de plus à lire."""
        if self.closed or not self._need(2, deadline):
            return False
        opcode, n, off = self.buf[0] & 0x0F, self.buf[1] & 0x7F, 2
        if n == 126:
            if not self._need(4, deadline):
                return False
            n, off = struct.unpack('>H', self.buf[2:4])[0], 4
        elif n == 127:
            if not self._need(10, deadline):
                return False
            n, off = struct.unpack('>Q', self.buf[2:10])[0], 10
        if not self._need(off + n, deadline):
            return False
        payload, self.buf = self.buf[off:off + n], self.buf[off + n:]
        if opcode == 8:
            self.closed = struct.unpack('>H', payload[:2])[0] if len(payload) >= 2 else 1005
            return False
        if opcode == 9:
            self._frame(10, payload)
        elif opcode == 1:
            try:
                self.inbox.append(json.loads(payload.decode()))
            except ValueError:
                pass
        return True

    def wait(self, match, seconds=8):
        """Premier message reçu qui satisfait `match` (consommé), ou None."""
        deadline = time.time() + seconds
        while True:
            for i, msg in enumerate(self.inbox):
                if match(msg):
                    return self.inbox.pop(i)
            if not self._pump(deadline):
                for i, msg in enumerate(self.inbox):
                    if match(msg):
                        return self.inbox.pop(i)
                return None

    def event(self, name, match=lambda d: True, seconds=8):
        msg = self.wait(lambda m: m.get('type') == 'event' and m.get('event') == name and match(m.get('data') or {}), seconds)
        return (msg or {}).get('data')

    def wait_close(self, seconds=8):
        deadline = time.time() + seconds
        while not self.closed and time.time() < deadline:
            self._pump(deadline)
        return self.closed

    def close(self):
        try:
            self._frame(8, struct.pack('>H', 1000))
        except OSError:
            pass
        try:
            self.sock.close()
        except OSError:
            pass


def _ws_ready(p, token):
    ws = WS(p.root)
    ws.send({'type': 'auth', 'token': token})
    ws.ready = ws.wait(lambda m: m.get('type') == 'ready', 10) is not None
    return ws


# --- scénario -----------------------------------------------------------------
def jouer(p):
    # ======================================================================
    # 1. Lecture publique et refus de l'anonyme
    # ======================================================================
    c, cats = p.call('GET', '/categories'); p.ok('catégories publiques : 10, avec slug', c == 200 and len(cats) == 10 and all(x.get('slug') and x.get('name') for x in cats), cats)
    cats = cats if c == 200 else []
    cat = {x['name']: x['id'] for x in cats}
    p.ok('catégories du cahier présentes', {'Manutention et déménagement', 'Événementiel', 'Automobile', 'Autres petits travaux'} <= set(cat), list(cat))
    c, d = p.call('GET', '/communes'); p.ok('13 communes, ordre alphabétique', c == 200 and len(d) == 13 and [x['value'] for x in d] == sorted(x['value'] for x in d), d)
    coco = next((x for x in (d if c == 200 else []) if x['value'] == 'cocody'), {})
    p.ok('centre de Cocody servi', coco.get('label') == 'Cocody' and abs(coco.get('latitude', 0) - 5.36) < 1e-6 and abs(coco.get('longitude', 0) + 3.967) < 1e-6, coco)
    c, types = p.call('GET', '/job-types'); types = types if c == 200 else []
    p.ok('catalogue public des bara : au moins 150 types', c == 200 and len(types) >= 150, (c, len(types)))
    p.ok('catalogue de démonstration : 204 types', len(types) == 204, len(types))
    per = {}
    for t in types:
        per[t['category_id']] = per.get(t['category_id'], 0) + 1
    p.ok('chaque catégorie a 12 à 25 types', set(per) == set(cat.values()) and all(12 <= n <= 25 for n in per.values()), per)
    p.ok('forme JobType : id, name, category_id', bool(types) and all({'id', 'name', 'category_id'} <= set(t) for t in types), types[:1])
    names = {t['name'] for t in types}
    p.ok('intitulés attendus au catalogue', {'Décharger un camion', 'Laver une voiture', 'Monter des bâches', 'Distribuer des flyers', 'Porter des sacs de ciment'} <= names, sorted(names)[:20])
    auto = cat.get('Automobile')
    c, d = p.call('GET', f'/job-types?category_id={auto}'); p.ok('catalogue filtré par catégorie', c == 200 and len(d) == per.get(auto) and all(t['category_id'] == auto for t in d), d)
    c, d = p.call('GET', '/job-types?q=DECHARGER'); p.ok('recherche sans casse ni accent', c == 200 and len(d) >= 2 and all('décharger' in t['name'].lower() for t in d), d)
    c, d = p.call('GET', '/job-types?q=camion%20decharger'); p.ok('recherche : tous les mots saisis', c == 200 and any(t['name'] == 'Décharger un camion' for t in d) and all('camion' in t['name'].lower() for t in d), d)
    for label, method, path in (('liste des bara', 'GET', '/jobs'), ('bara proches', 'GET', '/jobs/nearby?lat=5.39&lng=-3.99'), ('compétences', 'GET', '/skills'),
                                ('profil', 'GET', '/profile/me'), ('notifications', 'GET', '/notifications'), ('conversations', 'GET', '/conversations'),
                                ('disponibilités proches', 'GET', '/availability/nearby?lat=5.39&lng=-3.99'), ('back-office', 'GET', '/backoffice/stats')):
        c, d = p.call(method, path); p.ok(f'anonyme refusé : {label}', c in (401, 403), (c, d))

    # ======================================================================
    # Comptes (dix codes au plus par adresse en dix minutes)
    # ======================================================================
    adm = p.login('2250700000001'); awa = p.login('2250700000002')
    koffi = p.login('2250700000003'); mariam = p.login('2250700000004'); serge = p.login('2250700000005'); fatou = p.login('2250700000006')
    ibra = p.login('2250700000007'); chris = p.login('2250700000008'); moussa = p.login('2250700000009'); aya = p.login('2250700000010')
    toks = {'awa': awa, 'koffi': koffi, 'mariam': mariam, 'serge': serge, 'fatou': fatou, 'ibra': ibra, 'chris': chris, 'moussa': moussa, 'aya': aya}
    if not p.ok('connexions (administrateur, Awa, huit goomboistes)', adm and all(toks.values()), {k: bool(v) for k, v in toks.items()}):
        return
    uid = {}
    for k, t in toks.items():
        c, d = p.call('GET', '/profile/me', t); uid[k] = d.get('id') if c == 200 else None
    p.ok('identifiants des comptes lus', all(uid.values()), uid)
    c, d = p.call('GET', '/auth/me', awa); p.ok('auth/me', c == 200 and isinstance(d, dict), d)

    # ======================================================================
    # 5. Back-office : droits, chiffres du jeu de démonstration
    # ======================================================================
    p.ok('/admin/api/v1 refusé à un membre', p.admin_status('/role/all', awa) in (401, 403), p.admin_status('/role/all', awa))
    p.ok('/admin/api/v1 refusé à un anonyme', p.admin_status('/role/all') in (401, 403), p.admin_status('/role/all'))
    p.ok('/admin/api/v1 ouvert à l\'administrateur', p.admin_status('/role/all', adm) == 200, p.admin_status('/role/all', adm))
    for path in ('/backoffice/stats', '/backoffice/users', '/backoffice/reports', '/backoffice/jobs', '/backoffice/categories', '/backoffice/job-types', '/backoffice/skills', '/backoffice/diffusion-settings'):
        c, d = p.call('GET', path, koffi); p.ok(f'membre refusé sur {path}', c in (401, 403), (c, d))
    c, st = p.call('GET', '/backoffice/stats', adm); st = st if c == 200 else {}
    attendu = dict(users_total=11, users_suspended=1, reports_open=3, available_now=7, jobs_total=36, jobs_open=16, jobs_in_progress=2,
                   jobs_completed=10, reviews_total=21, jobs_assigned=3, jobs_cancelled=3, jobs_expired=2)
    for k, v in attendu.items():
        p.ok(f'stats : {k} = {v}', st.get(k) == v, (k, st.get(k)))
    p.ok('stats : taux entiers bornés, moyenne globale', isinstance(st.get('completion_rate_percent'), int) and 0 <= st['completion_rate_percent'] <= 100 and isinstance(st.get('fill_rate_percent'), int) and 1 <= (st.get('rating_avg_global') or 0) <= 5, st)
    c, d = p.call('GET', '/backoffice/users?size=50', adm); p.ok('membres : 11, sans administrateur, téléphone visible', c == 200 and d.get('total') == 11 and all(u.get('phone') and u['phone'] != '2250700000001' for u in _items(d)), d)
    c, d = p.call('GET', '/backoffice/users?suspended=true', adm); p.ok('membres suspendus : Brice Tanoh', c == 200 and d.get('total') == 1 and _items(d)[0].get('full_name') == 'Brice Tanoh' and _items(d)[0].get('is_active') is False and _items(d)[0].get('suspended_reason'), d)
    brice = (_items(d) or [{}])[0].get('id') if c == 200 else None
    c, d = p.call('GET', '/backoffice/users?q=Koffi', adm); p.ok('membres : recherche par nom', c == 200 and d.get('total') == 1 and _items(d)[0].get('rating_avg') == 4.7 and _items(d)[0].get('is_available') is True, d)
    c, d = p.call('GET', '/backoffice/users?q=0700000004', adm); p.ok('membres : recherche par téléphone', c == 200 and d.get('total') == 1 and _items(d)[0].get('full_name') == 'Mariam Traoré', d)
    c, d = p.call('GET', '/backoffice/users?role=goombosend&size=50', adm); p.ok('filtre goombosends : tous ont publié', c == 200 and d.get('total', 0) >= 8 and all(u['jobs_published'] > 0 for u in _items(d)), d)
    c, d = p.call('GET', '/backoffice/users?role=goomboiste&size=50', adm); p.ok('filtre goomboistes : Awa absente', c == 200 and d.get('total', 0) >= 7 and all(u['id'] != uid['awa'] for u in _items(d)), d)
    c, d = p.call('GET', f"/backoffice/users/{uid['koffi']}", adm); p.ok('fiche membre : compétences, bara, avis, jamais de position', c == 200 and len(d.get('skills', [])) == 3 and d.get('recent_jobs') and d.get('recent_accepted') and len(d.get('reviews', [])) == 3 and 'latitude' not in json.dumps(d), d)
    c, d = p.call('GET', '/backoffice/reports', adm); reps = _items(d)
    p.ok('signalements : 5, ceux à traiter d\'abord', c == 200 and d.get('total') == 5 and [r['status'] for r in reps[:3]] == ['open'] * 3 and {r['status'] for r in reps[3:]} == {'resolved', 'dismissed'}, d)
    c, d = p.call('GET', '/backoffice/reports?status=resolved', adm); p.ok('signalements traités : 1, avec note', c == 200 and d.get('total') == 1 and _items(d)[0].get('admin_note') and _items(d)[0].get('reporter', {}).get('full_name') == 'Awa Koné', d)
    c, d = p.call('GET', '/backoffice/reports?reason=fake_job', adm); p.ok('signalements par motif', c == 200 and d.get('total') == 1 and _items(d)[0].get('job', {}).get('title') == 'Décharger des ballots de friperie', d)
    c, d = p.call('GET', '/backoffice/jobs?size=50', adm); p.ok('back-office : 36 bara', c == 200 and d.get('total') == 36, d)
    c, d = p.call('GET', '/backoffice/jobs?status=completed', adm); p.ok('back-office : 10 bara terminés', c == 200 and d.get('total') == 10, d)
    c, d = p.call('GET', '/backoffice/jobs?hidden=true', adm); p.ok('back-office : aucun bara masqué au départ', c == 200 and d.get('total') == 0, d)
    c, d = p.call('GET', '/backoffice/jobs?q=minibus', adm); p.ok('back-office : recherche de bara', c == 200 and d.get('total') == 1 and _items(d)[0].get('owner', {}).get('full_name') == 'Serge Kouassi', d)
    c, d = p.call('GET', '/backoffice/categories', adm); p.ok('back-office : catégories avec compteur', c == 200 and len(d) == 10 and sum(x['jobs_count'] for x in d) == 36, d)
    c, d = p.call('GET', '/backoffice/job-types', adm); p.ok('back-office : catalogue paginé par 50', c == 200 and d.get('total') == 204 and d.get('size') == 50 and len(_items(d)) == 50 and 'jobs_count' in _items(d)[0], d)
    c, d = p.call('GET', '/backoffice/skills', adm); p.ok('back-office : 12 compétences', c == 200 and len(d) == 12 and 'users_count' in d[0], d)

    # --- réglages de diffusion : défauts et bornes
    c, d = p.call('GET', '/backoffice/diffusion-settings', adm); p.ok('réglages de diffusion par défaut (5, 5 km, 300 s, 10 et 20 km)', c == 200 and (d.get('first_circle_size'), d.get('initial_radius_km'), d.get('circle_delay_seconds'), d.get('radius_steps_km')) == (5, 5, 300, [10, 20]), d)
    bon = dict(first_circle_size=5, initial_radius_km=5, circle_delay_seconds=3600, radius_steps_km=[10, 20])
    for label, patch in (('premier cercle à 0', dict(first_circle_size=0)), ('premier cercle à 51', dict(first_circle_size=51)), ('rayon initial à 0', dict(initial_radius_km=0)),
                         ('rayon initial à 51', dict(initial_radius_km=51)), ('délai de 4 s', dict(circle_delay_seconds=4)), ('délai de 86 401 s', dict(circle_delay_seconds=86401)),
                         ('rayons non croissants', dict(radius_steps_km=[20, 10])), ('rayon d\'élargissement égal au rayon initial', dict(radius_steps_km=[5, 10])),
                         ('cinq rayons', dict(radius_steps_km=[6, 7, 8, 9, 10])), ('rayon de 101 km', dict(radius_steps_km=[10, 101]))):
        c, d = p.call('PUT', '/backoffice/diffusion-settings', adm, {**bon, **patch}); p.ok(f'réglages refusés : {label}', c in INVALIDE, (c, d))
    c, d = p.call('PUT', '/backoffice/diffusion-settings', koffi, bon); p.ok('réglages : membre refusé', c in (401, 403), (c, d))
    c, d = p.call('PUT', '/backoffice/diffusion-settings', adm, {**bon, 'first_circle_size': 50, 'initial_radius_km': 50, 'circle_delay_seconds': 86400, 'radius_steps_km': [51, 60, 80, 100]}); p.ok('réglages aux bornes hautes acceptés', c == 200 and d.get('radius_steps_km') == [51, 60, 80, 100], (c, d))
    c, d = p.call('PUT', '/backoffice/diffusion-settings', adm, {**bon, 'radius_steps_km': []}); p.ok('réglages sans élargissement acceptés', c == 200 and d.get('radius_steps_km') == [], (c, d))
    # Délai d'une heure : la tâche périodique n'avance aucun cercle pendant le scénario.
    c, d = p.call('PUT', '/backoffice/diffusion-settings', adm, bon); p.ok('réglages enregistrés (délai 3 600 s)', c == 200 and d.get('circle_delay_seconds') == 3600 and d.get('first_circle_size') == 5, (c, d))

    # ======================================================================
    # 1 (suite). Lecture du jeu de démonstration par un membre
    # ======================================================================
    c, skills = p.call('GET', '/skills', koffi); skills = skills if c == 200 else []
    sk = {s['name']: s['id'] for s in skills}
    p.ok('12 compétences', len(skills) == 12 and {'Port de charges', 'Lavage auto', 'Distribution de flyers'} <= set(sk), skills)
    c, d = p.call('GET', '/jobs?size=50', koffi); ouverts = _items(d)
    p.ok('explorer : 16 bara aux candidatures ouvertes', c == 200 and d.get('total') == 16 and all(j['applications_open'] and j['status'] in ('broadcasting', 'open') for j in ouverts), d)
    p.ok('explorer : plus récents d\'abord', [j['created_time'] for j in ouverts] == sorted((j['created_time'] for j in ouverts), reverse=True), [j['created_time'] for j in ouverts])
    cles = {'id', 'title', 'category', 'pay_amount', 'pay_unit', 'duration_minutes', 'workers_needed', 'places_left', 'scheduled_at', 'commune', 'quartier', 'approx_latitude', 'approx_longitude', 'distance_m', 'status', 'is_hidden', 'cover_url', 'candidates_count', 'created_time', 'is_mine', 'my_candidate_status', 'applications_open'}
    p.ok('forme JobSummary complète, sans lieu exact', bool(ouverts) and all(cles <= set(j) and not ({'latitude', 'longitude', 'address', 'location'} & set(j)) for j in ouverts), sorted(cles - set(ouverts[0])) if ouverts else c)
    p.ok('positions floutées : centres de maille de 0,005°', bool(ouverts) and all(_blur(j['approx_latitude'], j['approx_longitude']) == (j['approx_latitude'], j['approx_longitude']) for j in ouverts), [(j['approx_latitude'], j['approx_longitude']) for j in ouverts][:4])
    p.ok('sans position envoyée : distance absente', all(j['distance_m'] is None for j in ouverts), ouverts[:1])
    titre = {j['title']: j for j in ouverts}
    a1 = titre.get('Décharger un camion de cartons', {}); a4 = titre.get('Monter une armoire et un lit', {}); a6 = titre.get('Laver deux voitures à domicile', {})
    o2 = titre.get('Plonge et aide en cuisine pour une soirée', {}); o8 = titre.get('Installer chaises et bâches pour un mariage', {}); o10 = titre.get('Faire des courses et les livrer', {})
    p.ok('A1 : 3 places, 2 prises, Koffi pris', a1.get('workers_needed') == 3 and a1.get('places_left') == 1 and a1.get('candidates_count') == 2 and a1.get('my_candidate_status') == 'accepted' and a1.get('is_mine') is False, a1)
    p.ok('bara de Koffi marqué « à moi »', o8.get('is_mine') is True and o8.get('places_left') == 2, o8)
    p.ok('photo de couverture : chemin /api/v1/media', str(a1.get('cover_url') or '').startswith('/api/v1/media/'), a1.get('cover_url'))
    s, content = p._send(p.root + str(a1.get('cover_url')), 'GET', None, None, None); p.ok('photo de démonstration servie sans session (JPEG)', s == 200 and content[:2] == b'\xff\xd8', (s, content[:20]))
    c, d = p.call('GET', '/jobs?commune=cocody', koffi); p.ok('filtre commune : 7 à Cocody', c == 200 and d.get('total') == 7 and all(j['commune'] == 'cocody' for j in _items(d)), d)
    c, d = p.call('GET', '/jobs?pay_min=10000&sort=pay_desc', koffi); p.ok('montant minimum et tri « mieux payés » : 15 000, 12 000, 10 000', c == 200 and [j['pay_amount'] for j in _items(d)] == [15000, 12000, 10000], d)
    c, d = p.call('GET', '/jobs?q=flyers', koffi); p.ok('recherche « flyers » : 1 bara ouvert', c == 200 and d.get('total') == 1 and _items(d)[0]['title'] == 'Distribuer des flyers devant les bureaux', d)
    c, d = p.call('GET', '/jobs?q=cagettes', koffi); p.ok('recherche dans la description', c == 200 and d.get('total') == 1 and _items(d)[0]['title'] == 'Récolter et trier des légumes', d)
    c, d = p.call('GET', f"/jobs?category_id={cat.get('Manutention et déménagement')}", koffi); p.ok('filtre catégorie : 3 en manutention', c == 200 and d.get('total') == 3, d)
    c, d = p.call('GET', '/jobs?sort=soonest&size=50', koffi); p.ok('tri « bientôt »', c == 200 and [j['scheduled_at'] for j in _items(d)] == sorted(j['scheduled_at'] for j in _items(d)), d)
    c, d = p.call('GET', '/jobs?size=5&page=4', koffi); p.ok('pagination : 4 pages de 5, 1 sur la dernière', c == 200 and d.get('total_pages') == 4 and len(_items(d)) == 1 and d.get('page') == 4, d)
    c, d = p.call('GET', '/jobs?size=51', koffi); p.ok('taille de page au-delà de 50 refusée', c in INVALIDE, (c, d))
    c, d = p.call('GET', '/jobs?sort=prix', koffi); p.ok('tri inconnu refusé', c in INVALIDE, (c, d))
    c, d = p.call('GET', '/jobs?lat=5.39', koffi); p.ok('lat sans lng refusé', c in INVALIDE, (c, d))
    c, d = p.call('GET', f'/jobs/nearby?lat={ANGRE[0]}&lng={ANGRE[1]}&radius_km=3', fatou); pres = d if c == 200 else []
    p.ok('bara proches d\'Angré (3 km) : les 6 d\'Awa', c == 200 and len(pres) == 6 and all(j['commune'] == 'cocody' for j in pres), d)
    p.ok('bara proches : distance croissante, à la centaine de mètres', bool(pres) and [j['distance_m'] for j in pres] == sorted(j['distance_m'] for j in pres) and all(j['distance_m'] >= 100 and j['distance_m'] % 100 == 0 for j in pres), [j.get('distance_m') for j in pres])
    c, d = p.call('GET', f"/jobs/nearby?lat={ANGRE[0]}&lng={ANGRE[1]}&radius_km=3&category_id={cat.get('Automobile')}", fatou); p.ok('bara proches filtrés par catégorie', c == 200 and len(d) == 1 and d[0]['title'] == 'Laver deux voitures à domicile', d)
    c, d = p.call('GET', f'/jobs/nearby?lat={ANGRE[0]}&lng={ANGRE[1]}&radius_km=51', fatou); p.ok('rayon de 51 km refusé', c in INVALIDE, (c, d))
    c, d = p.call('GET', '/jobs/nearby?lat=5.39', fatou); p.ok('bara proches sans longitude refusé', c in INVALIDE, (c, d))
    c, d = p.call('GET', '/jobs/mine?size=50', awa); p.ok('mes bara publiés : 15 pour Awa, tous statuts', c == 200 and d.get('total') == 15 and all(j['is_mine'] for j in _items(d)) and {'cancelled', 'expired', 'completed', 'in_progress', 'assigned'} <= {j['status'] for j in _items(d)}, d)
    c, d = p.call('GET', '/jobs/mine?status=cancelled', awa); p.ok('mes bara annulés : 1', c == 200 and d.get('total') == 1 and _items(d)[0]['title'] == 'Peindre un portail et une clôture', d)
    c, d = p.call('GET', '/candidates/mine?size=50', koffi); p.ok('bara acceptés par Koffi (dont un désistement, un écart)', c == 200 and d.get('total') == 6 and {'accepted', 'rejected', 'withdrawn'} == {x['status'] for x in _items(d)} and all('job' in x for x in _items(d)), d)
    c, d = p.call('GET', '/candidates/mine?status=withdrawn', koffi); p.ok('candidatures filtrées par statut', c == 200 and d.get('total') == 1 and _items(d)[0]['job']['title'] == 'Nettoyer une cour après une fête', d)

    # --- détail, confidentialité sur le jeu de démonstration
    c, d = p.call('GET', f"/jobs/{a1.get('id')}", koffi); p.ok('fiche A1, Koffi pris : lieu exact et adresse', c == 200 and (d.get('location') or {}).get('address') == 'Près de la pharmacie des Oscars, portail vert' and d.get('diffusion') is None and d.get('owner', {}).get('full_name') == 'Awa Koné', d)
    p.ok('fiche : donneuse sans téléphone, type et compétence', c == 200 and 'phone' not in d.get('owner', {}) and (d.get('job_type') or {}).get('name') == 'Décharger un camion' and (d.get('required_skill') or {}).get('name') == 'Port de charges' and d.get('can_start') is False and d.get('can_cancel') is False, d)
    c, d = p.call('GET', f"/jobs/{a1.get('id')}", fatou); p.ok('fiche A1, tiers : aucun lieu exact', c == 200 and d.get('location') is None and d.get('diffusion') is None and 'portail vert' not in json.dumps(d, ensure_ascii=False), d)
    c, d = p.call('GET', f"/jobs/{a1.get('id')}", adm); p.ok('fiche A1, administrateur : aucun lieu exact', c == 200 and d.get('location') is None, d)
    c, d = p.call('GET', f"/jobs/{a1.get('id')}", awa); p.ok('fiche A1, donneuse : lieu, diffusion terminée, gestes', c == 200 and d.get('location') and (d.get('diffusion') or {}).get('circle') == 4 and d['diffusion'].get('next_at') is None and d.get('can_start') is True and d.get('can_cancel') is True and d.get('can_complete') is False, d)
    c, d = p.call('GET', '/jobs/999999', koffi); p.ok('bara inconnu : 404', c == 404, (c, d))

    # --- profils, réputation, avis
    c, d = p.call('GET', '/profile/me', koffi); p.ok('mon profil (Koffi) : 4,7 sur 3 avis, 2 bara réalisés', c == 200 and d.get('rating_avg') == 4.7 and d.get('rating_count') == 3 and d.get('jobs_done') == 2 and d.get('phone') and len(d.get('skills', [])) == 3 and d.get('commune') == 'cocody', d)
    c, d = p.call('GET', '/profile/me', awa); p.ok('mon profil (Awa) : 4,8 sur 6 avis, 15 bara publiés', c == 200 and d.get('rating_avg') == 4.8 and d.get('rating_count') == 6 and d.get('jobs_published') == 15, d)
    for nom, cle, note, nb in (('Mariam', 'mariam', 4.3, 3), ('Serge', 'serge', 3.0, 2), ('Fatou', 'fatou', 5.0, 2), ('Ibrahim', 'ibra', 3.5, 2), ('Christelle', 'chris', 4.5, 2), ('Moussa', 'moussa', 4.0, 1), ('Aya', 'aya', None, 0)):
        c, d = p.call('GET', f'/profiles/{uid[cle]}', awa); p.ok(f'profil public de {nom} : {note if note else "Nouveau"} ({nb} avis), sans téléphone', c == 200 and d.get('rating_avg') == note and d.get('rating_count') == nb and 'phone' not in d and 'is_available' in d, d)
    c, d = p.call('GET', f"/profiles/{uid['aya']}", awa); p.ok('Aya indisponible, Koffi disponible', c == 200 and d.get('is_available') is False and p.call('GET', f"/profiles/{uid['koffi']}", awa)[1].get('is_available') is True, d)
    c, d = p.call('GET', f'/profiles/{brice}', awa); p.ok('profil d\'un compte suspendu : 404', c == 404, (c, d))
    c, d = p.call('GET', f'/profiles/{brice}/reviews', awa); p.ok('avis d\'un compte suspendu : 404', c == 404, (c, d))
    c, d = p.call('GET', f"/profiles/{uid['koffi']}/reviews", awa); p.ok('avis reçus par Koffi : 3, avec auteur et bara', c == 200 and d.get('total') == 3 and all(r.get('author', {}).get('full_name') and r.get('job_title') and r.get('target_id') == uid['koffi'] for r in _items(d)), d)
    c, d = p.call('GET', '/reviews/pending', awa); p.ok('avis à donner par Awa : Moussa Bamba', c == 200 and len(d) == 1 and d[0]['target']['full_name'] == 'Moussa Bamba' and d[0]['job']['title'] == 'Porter des meubles au 3e étage' and d[0]['target_is_owner'] is False, d)
    c, d = p.call('GET', '/reviews/pending', koffi); p.ok('aucun avis à donner pour Koffi', c == 200 and d == [], d)

    # --- conversations et notifications du jeu de démonstration
    c, d = p.call('GET', '/conversations', awa); convs = _items(d)
    p.ok('conversations d\'Awa : 3, dernier message d\'abord', c == 200 and d.get('total') == 3 and all(x['i_am_owner'] and x['last_message'] for x in convs) and [x['last_message']['created_time'] for x in convs] == sorted((x['last_message']['created_time'] for x in convs), reverse=True), d)
    c, d = p.call('GET', '/conversations/unread-count', awa); p.ok('messages non lus d\'Awa : 2', c == 200 and d.get('count') == 2, d)
    conv_a1 = next((x for x in convs if x['other']['full_name'] == 'Koffi Yao'), {}); conv_a2 = next((x for x in convs if x['other']['full_name'] == 'Mariam Traoré'), {})
    p.ok('conversation avec Mariam : 2 non lus', conv_a2.get('unread_count') == 2 and conv_a2.get('can_write') is True, conv_a2)
    c, d = p.call('GET', f"/conversations/{conv_a1.get('id')}/messages", awa); p.ok('messages : 6, du plus récent au plus ancien', c == 200 and len(d) == 6 and [m['id'] for m in d] == sorted((m['id'] for m in d), reverse=True) and d[0]['body'] == 'Très bien, à demain.' and d[0]['is_mine'] is True, d)
    msgs = d if c == 200 else []
    c, d = p.call('GET', f"/conversations/{conv_a1.get('id')}/messages?size=2&before_id={msgs[2]['id'] if len(msgs) > 2 else 0}", awa); p.ok('messages plus anciens (before_id, size)', c == 200 and [m['id'] for m in d] == [m['id'] for m in msgs[3:5]], d)
    c, d = p.call('GET', f"/conversations/{conv_a1.get('id')}/messages", mariam); p.ok('tiers refusé sur une conversation (403)', c == 403, (c, d))
    c, d = p.call('GET', f"/conversations/{conv_a1.get('id')}/messages", adm); p.ok('administrateur refusé sur une conversation (403)', c == 403, (c, d))
    c, d = p.call('POST', f"/conversations/{conv_a1.get('id')}/messages", mariam, {'body': 'Je passe'}); p.ok('tiers ne peut pas écrire dans une conversation', c in REFUS, (c, d))
    c, d = p.call('POST', f"/conversations/{conv_a1.get('id')}/read", mariam); p.ok('tiers ne peut pas marquer une conversation lue', c in REFUS, (c, d))
    c, d = p.call('GET', '/notifications/unread-count', awa); non_lues = d.get('count') if c == 200 else None
    c, d = p.call('GET', '/notifications?unread_only=true&size=50', awa); p.ok('notifications non lues d\'Awa cohérentes avec le compteur', c == 200 and non_lues and d.get('total') == non_lues and all(not n['is_read'] for n in _items(d)), (non_lues, d))
    n0 = (_items(d) or [{}])[0]
    p.ok('forme Notification', {'id', 'kind', 'title', 'body', 'job_id', 'is_read', 'created_time'} <= set(n0), n0)
    awa_notifs = _notifs(p, awa)
    p.ok('notifications d\'Awa : acceptations, complet, expiré, avis, message', {'candidate_received', 'job_full', 'job_expired', 'review_received', 'message_new', 'job_completed'} <= {n['kind'] for n in awa_notifs}, sorted({n['kind'] for n in awa_notifs}))
    kn = _notifs(p, koffi, kind='job_nearby')
    p.ok('Koffi a reçu des « Nouveau bara à … » du journal de diffusion', bool(kn) and all(re.match(r'Nouveau bara à \d+(,\d)? (m|km) : .+ — [\d ]+ FCFA$', n['body']) for n in kn), kn[:2])
    c, d = p.call('POST', f"/notifications/{n0.get('id')}/read", awa); p.ok('notification marquée lue', c == 200 and d.get('is_read') is True, d)
    c, d = p.call('POST', f"/notifications/{n0.get('id')}/read", awa); p.ok('marquer lue : idempotent', c == 200 and d.get('is_read') is True, d)
    c, d = p.call('GET', '/notifications/unread-count', awa); p.ok('compteur non lu diminué de 1', c == 200 and d.get('count') == non_lues - 1, (non_lues, d))
    c, d = p.call('POST', f"/notifications/{n0.get('id')}/read", koffi); p.ok('notification d\'un autre : 404', c == 404, (c, d))
    c, d = p.call('POST', '/notifications/read-all', serge); c2, d2 = p.call('GET', '/notifications/unread-count', serge); p.ok('tout marquer comme lu', c == 200 and isinstance(d.get('count'), int) and d2.get('count') == 0, (d, d2))

    # ======================================================================
    # Disponibilité (règle d'or 2) et zones
    # ======================================================================
    c, d = p.call('GET', '/availability/me', koffi); p.ok('Koffi disponible : compte à rebours, 120 min, rayon 5 km, aucune position servie', c == 200 and d.get('status') == 'active' and 0 < d.get('remaining_seconds', 0) <= 7200 and d.get('duration_minutes') == 120 and d.get('radius_km') == 5 and 'latitude' not in d, d)
    c, d = p.call('GET', '/availability/me', aya); p.ok('Aya : disponibilité « off »', c == 200 and d.get('status') == 'off' and d.get('remaining_seconds') == 0, d)
    c, d = p.call('GET', f'/availability/nearby?lat={ANGRE[0]}&lng={ANGRE[1]}&radius_km=5', awa); zones = d.get('zones', []) if c == 200 else []
    p.ok('6 goomboistes disponibles à 5 km d\'Angré', c == 200 and d.get('count') == 6 and sum(z['count'] for z in zones) == 6, d)
    p.ok('zones : centres de maille de 0,01°, aucun identifiant', bool(zones) and all(set(z) == {'latitude', 'longitude', 'count'} and _blur(z['latitude'], z['longitude'], 0.01) == (z['latitude'], z['longitude']) for z in zones), zones)
    c, d = p.call('GET', f'/availability/nearby?lat={ANGRE[0]}&lng={ANGRE[1]}&radius_km=10', awa); p.ok('7 disponibles à 10 km', c == 200 and d.get('count') == 7, d)
    c, d = p.call('GET', f'/availability/nearby?lat={ANGRE[0]}&lng={ANGRE[1]}&radius_km=5', koffi); p.ok('l\'appelant n\'est pas compté (5 pour Koffi)', c == 200 and d.get('count') == 5, d)
    c, d = p.call('GET', f'/availability/nearby?lat={ANGRE[0]}&lng={ANGRE[1]}&radius_km=51', awa); p.ok('zones : rayon de 51 km refusé', c in INVALIDE, (c, d))
    c, d = p.call('POST', '/availability/activate', aya, {'latitude': 5.3255}); p.ok('activation sans longitude refusée', c in INVALIDE, (c, d))
    c, d = p.call('POST', '/availability/activate', adm, {'latitude': 5.33, 'longitude': -4.09}); p.ok('administrateur : pas de disponibilité (403)', c == 403 and 'administrateurs' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', '/availability/activate', None, {'latitude': 5.33, 'longitude': -4.09}); p.ok('anonyme : pas de disponibilité', c in (401, 403), (c, d))
    c, d = p.call('POST', '/availability/activate', aya, {'latitude': 5.3300, 'longitude': -4.0900}); p.ok('Aya se rend disponible (2 h)', c == 200 and d.get('status') == 'active' and 7100 <= d.get('remaining_seconds', 0) <= 7200, d)
    debut = d.get('started_at') if c == 200 else None; fin = d.get('expires_at') if c == 200 else ''
    c, d = p.call('GET', '/availability/nearby?lat=5.33&lng=-4.09&radius_km=1', awa); p.ok('Aya comptée dans sa zone', c == 200 and d.get('count') == 1, d)
    time.sleep(1.2)
    c, d = p.call('POST', '/availability/activate', aya, {'latitude': 5.3310, 'longitude': -4.0910}); p.ok('réactiver = renouveler la même session', c == 200 and d.get('status') == 'active' and d.get('started_at') == debut and d.get('expires_at', '') > fin, (debut, fin, d))
    c, d = p.call('GET', '/availability/nearby?lat=5.33&lng=-4.09&radius_km=1', awa); p.ok('une seule session active par membre', c == 200 and d.get('count') == 1, d)
    c, d = p.call('POST', '/availability/deactivate', aya); p.ok('Aya se rend indisponible', c == 200 and d.get('status') == 'off', d)
    c, d = p.call('POST', '/availability/deactivate', aya); p.ok('désactivation idempotente', c == 200 and d.get('status') == 'off', d)
    c, d = p.call('GET', '/availability/nearby?lat=5.33&lng=-4.09&radius_km=1', awa); p.ok('position effacée à la fin de la session', c == 200 and d.get('count') == 0, d)
    c, d = p.call('GET', f"/profiles/{uid['aya']}", awa); p.ok('profil : Aya n\'est plus disponible', c == 200 and d.get('is_available') is False, d)

    # ======================================================================
    # Profil : modification, compétences, photo (dépôt, téléchargement, empreinte)
    # ======================================================================
    ids = [s['id'] for s in skills]
    c, d = p.call('PUT', '/profile/me', aya, {'full_name': 'Aya Konan', 'commune': 'yopougon', 'quartier': 'Niangon Nord', 'bio': 'Ménage et cuisine.', 'skill_ids': ids[:2]}); p.ok('profil modifié, compétences remplacées', c == 200 and d.get('quartier') == 'Niangon Nord' and sorted(s['id'] for s in d.get('skills', [])) == sorted(ids[:2]), d)
    c, d = p.call('PUT', '/profile/me', aya, {'full_name': 'Aya Konan', 'skill_ids': ids[:9]}); p.ok('9 compétences refusées', c in INVALIDE, (c, d))
    c, d = p.call('PUT', '/profile/me', aya, {'full_name': 'Aya Konan', 'commune': 'yopougon', 'quartier': 'Niangon Nord', 'bio': 'Ménage et cuisine.', 'skill_ids': ids[:8]}); p.ok('8 compétences acceptées', c == 200 and len(d.get('skills', [])) == 8, d)
    c, d = p.call('PUT', '/profile/me', aya, {'full_name': 'Aya Konan', 'skill_ids': [999999]}); p.ok('compétence inconnue refusée (400)', c == 400, (c, d))
    c, d = p.call('PUT', '/profile/me', aya, {'full_name': 'A', 'skill_ids': []}); p.ok('nom d\'une lettre refusé', c in INVALIDE, (c, d))
    c, d = p.call('PUT', '/profile/me', aya, {'full_name': 'Aya Konan', 'commune': 'dakar', 'skill_ids': []}); p.ok('commune inconnue refusée', c in INVALIDE, (c, d))
    c, d = p.call('POST', '/profile/me/photo', aya, files={'file': ('moi.png', 'image/png', p.PNG)}); p.ok('photo de profil déposée', c == 200 and str(d.get('photo_url') or '').startswith('/api/v1/media/'), d)
    url = d.get('photo_url') if c == 200 else ''
    s, content = p._send(p.root + str(url), 'GET', None, None, None); p.ok('photo de profil téléchargée, empreinte SHA-256 identique', s == 200 and hashlib.sha256(content).hexdigest() == hashlib.sha256(p.PNG).hexdigest(), (s, url))
    c, d = p.call('POST', '/profile/me/photo', aya, files={'file': ('moi.pdf', 'application/pdf', p.PDF)}); p.ok('PDF refusé comme photo (403)', c == 403, (c, d))
    c, d = p.call('POST', '/profile/me/photo', aya, files={'file': ('moi.png', 'image/png', p.PDF)}); p.ok('faux PNG refusé (contenu vérifié)', c in (400, 403), (c, d))
    c, d = p.call('GET', f"/profiles/{uid['aya']}", koffi); p.ok('profil public mis à jour, photo visible, pas de téléphone', c == 200 and d.get('photo_url') == url and d.get('quartier') == 'Niangon Nord' and 'phone' not in d, d)
    s, content = p.call('GET', '/media/job/1/../../etc/passwd', raw=True); p.ok('média : clé invalide refusée', s in (400, 404), s)

    # ======================================================================
    # Référentiels du back-office (catégories, types, compétences)
    # ======================================================================
    c, d = p.call('POST', '/backoffice/categories', adm, {'name': 'Garde d’enfants'}); p.ok('catégorie créée, slug dérivé', c == 200 and d.get('slug') == 'garde-denfants' and d.get('is_active') is True, d)
    kat = d if c == 200 else {}
    c, d = p.call('POST', '/backoffice/categories', adm, {'name': 'Garde d’enfants'}); p.ok('catégorie en double refusée (400)', c == 400, (c, d))
    c, d = p.call('POST', '/backoffice/categories', koffi, {'name': 'Pirate'}); p.ok('membre ne crée pas de catégorie', c in (401, 403), (c, d))
    c, d = p.call('PATCH', f"/backoffice/categories/{kat.get('id')}", adm, {'name': 'Garde ponctuelle', 'sort_order': 99}); p.ok('catégorie renommée : le slug ne change pas', c == 200 and d.get('name') == 'Garde ponctuelle' and d.get('slug') == 'garde-denfants' and d.get('sort_order') == 99, d)
    c, d = p.call('GET', '/categories'); p.ok('catégorie active visible du public, en dernier', c == 200 and len(d) == 11 and d[-1]['name'] == 'Garde ponctuelle', d)
    c, d = p.call('POST', '/backoffice/job-types', adm, {'category_id': kat.get('id'), 'name': 'Garder des enfants pendant une fête'}); p.ok('type de bara ajouté au catalogue', c == 200 and d.get('category', {}).get('id') == kat.get('id') and d.get('is_active') is True, d)
    jt_new = d if c == 200 else {}
    c, d = p.call('POST', '/backoffice/job-types', adm, {'category_id': kat.get('id'), 'name': 'Garder des enfants pendant une fête'}); p.ok('type en double dans la catégorie refusé (400)', c == 400, (c, d))
    c, d = p.call('GET', '/job-types?q=enfants%20fete'); p.ok('nouveau type visible dans le catalogue public', c == 200 and any(t['id'] == jt_new.get('id') for t in d), d)
    c, d = p.call('PATCH', f"/backoffice/categories/{kat.get('id')}", adm, {'is_active': False}); p.ok('catégorie désactivée', c == 200 and d.get('is_active') is False, d)
    c, d = p.call('GET', '/categories'); p.ok('catégorie inactive absente du public', c == 200 and len(d) == 10, d)
    c, d = p.call('GET', '/job-types'); p.ok('types d\'une catégorie inactive écartés du catalogue', c == 200 and len(d) == 204 and all(t['id'] != jt_new.get('id') for t in d), len(d) if c == 200 else d)
    c, d = p.call('GET', '/backoffice/categories', adm); p.ok('back-office : catégorie inactive toujours listée', c == 200 and len(d) == 11, d)
    c, d = p.call('GET', f"/backoffice/job-types?category_id={kat.get('id')}", adm); p.ok('back-office : types filtrés par catégorie', c == 200 and d.get('total') == 1, d)
    laver = next((t for t in types if t['name'] == 'Laver une voiture'), {}); decharger = next((t for t in types if t['name'] == 'Décharger un camion'), {})
    c, d = p.call('GET', '/backoffice/job-types?q=minibus', adm); jt_mini = (_items(d) or [{}])[0]
    c, d = p.call('PATCH', f"/backoffice/job-types/{jt_mini.get('id')}", adm, {'is_active': False}); p.ok('type de bara désactivé', c == 200 and d.get('is_active') is False and d.get('jobs_count') == 1, d)
    c, d = p.call('GET', '/job-types?q=minibus'); p.ok('type inactif absent du catalogue public', c == 200 and all(t['id'] != jt_mini.get('id') for t in d), d)
    c, d = p.call('POST', '/backoffice/skills', adm, {'name': 'Repassage'}); p.ok('compétence créée', c == 200 and d.get('is_active') is True, d)
    sk_new = d if c == 200 else {}
    c, d = p.call('POST', '/backoffice/skills', adm, {'name': 'repassage'}); p.ok('compétence en double (sans casse) refusée', c == 400, (c, d))
    c, d = p.call('PATCH', f"/backoffice/skills/{sk_new.get('id')}", adm, {'is_active': False}); p.ok('compétence désactivée', c == 200 and d.get('is_active') is False, d)
    c, d = p.call('GET', '/skills', koffi); p.ok('compétence inactive absente de la liste', c == 200 and len(d) == 12, d)
    c, d = p.call('PUT', '/profile/me', aya, {'full_name': 'Aya Konan', 'commune': 'yopougon', 'quartier': 'Niangon', 'skill_ids': [sk_new.get('id')]}); p.ok('compétence inactive refusée sur un profil (400)', c == 400, (c, d))

    # ======================================================================
    # 2 + 4. Cœur du produit : un bara à Angré, de la publication aux avis
    # ======================================================================
    manut = cat.get('Manutention et déménagement')

    def bara(**kw):
        base = dict(title='Décharger une camionnette de cartons', category_id=manut,
                    description='Cinquante cartons à décharger et à ranger au rez-de-chaussée. Gants fournis.',
                    pay_amount=5000, pay_unit='forfait', duration_minutes=120, workers_needed=1, scheduled_at=_when(20, 10),
                    commune='cocody', quartier='Angré 7e tranche', address='Portail bleu, rue des Jardins',
                    latitude=LIEU[0], longitude=LIEU[1])
        base.update(kw)
        return base

    wa = _ws_ready(p, awa); wk = _ws_ready(p, koffi); wm = _ws_ready(p, mariam)
    p.ok('WebSocket : poignée de main 101 sur /api/v1/ws', wa.upgraded and wk.upgraded, (wa.upgraded, wk.upgraded))
    p.ok('WebSocket : jeton valide → « ready »', wa.ready and wk.ready and wm.ready, (wa.ready, wk.ready, wm.ready))
    wk.send({'type': 'ping'}); p.ok('WebSocket : ping → pong', wk.wait(lambda m: m.get('type') == 'pong', 5) is not None, wk.inbox)
    wx = WS(p.root); wx.send({'type': 'auth', 'token': 'jeton.invalide.xyz'}); p.ok('WebSocket : jeton invalide → fermeture 4401', wx.wait_close(8) == 4401, wx.closed); wx.close()
    wx = WS(p.root); wx.send({'type': 'ping'}); p.ok('WebSocket : premier message autre que « auth » → 4401', wx.wait_close(8) == 4401, wx.closed); wx.close()
    wx = WS(p.root); wx.send({'type': 'auth'}); p.ok('WebSocket : jeton absent → 4401', wx.wait_close(8) == 4401, wx.closed); wx.close()

    c, d = p.call('POST', '/jobs', awa, bara()); j1 = d if c == 200 else {}
    p.ok('Awa publie un bara à Angré : « diffusion en cours », cercle 1', c == 200 and j1.get('status') == 'broadcasting' and (j1.get('diffusion') or {}).get('circle') == 1 and j1['diffusion'].get('radius_km') == 5 and j1['diffusion'].get('next_at'), (c, d))
    J1 = j1.get('id')
    p.ok('six disponibles à 5 km : seuls les cinq plus proches sont notifiés au cercle 1', (j1.get('diffusion') or {}).get('notified_count') == 5, j1.get('diffusion'))
    p.ok('fiche de la donneuse : lieu exact, places, gestes', (j1.get('location') or {}).get('latitude') == LIEU[0] and j1['location'].get('longitude') == LIEU[1] and j1['location'].get('address') == 'Portail bleu, rue des Jardins' and j1.get('places_left') == 1 and j1.get('is_mine') is True and j1.get('can_start') is False and j1.get('can_cancel') is True and j1.get('applications_open') is True, j1)
    flou = _blur(*LIEU)
    p.ok('position floutée : centre de la maille de 0,005°', (j1.get('approx_latitude'), j1.get('approx_longitude')) == flou and flou != LIEU, (j1.get('approx_latitude'), j1.get('approx_longitude'), flou))
    for cle in ('koffi', 'mariam', 'serge', 'fatou', 'ibra'):
        n = _notifs(p, toks[cle], J1, 'job_nearby'); p.ok(f'cercle 1 : {cle} notifié une fois', len(n) == 1, n)
    n = _notifs(p, koffi, J1, 'job_nearby'); p.ok('texte de la notification : distance (depuis le point flouté), titre, montant', bool(n) and n[0]['body'] == 'Nouveau bara à 400 m : Décharger une camionnette de cartons — 5 000 FCFA' and n[0]['is_read'] is False, n)
    p.ok('cercle 1 : la sixième (Christelle, 4,5 km) n\'est pas notifiée', _notifs(p, chris, J1) == [], _notifs(p, chris, J1))
    p.ok('cercle 1 : Moussa (8 km) n\'est pas notifié', _notifs(p, moussa, J1) == [], _notifs(p, moussa, J1))
    ev = wk.event('notification_new', lambda x: (x.get('notification') or {}).get('job_id') == J1)
    p.ok('WebSocket : « notification_new » (job_nearby) poussé au goomboiste proche', bool(ev) and ev['notification'].get('kind') == 'job_nearby' and isinstance(ev.get('unread_count'), int), ev)

    # --- confidentialité (règle d'or 1)
    c, d = p.call('GET', f'/jobs/{J1}?lat={LIEU[0]}&lng={LIEU[1]}', mariam); brut = json.dumps(d)
    p.ok('tiers : « location » nul, aucune coordonnée exacte ni adresse', c == 200 and d.get('location') is None and str(LIEU[0]) not in brut and str(LIEU[1]) not in brut and 'Portail bleu' not in brut and d.get('diffusion') is None, d)
    attendue = _served(_hav(LIEU, flou))
    p.ok(f'tiers placé sur le lieu exact : distance depuis le point flouté ({attendue} m, pas 100 m)', c == 200 and d.get('distance_m') == attendue and attendue > 100, (d.get('distance_m'), attendue))
    c, d = p.call('GET', f'/jobs/{J1}?lat={LIEU[0]}&lng={LIEU[1]}', awa); p.ok('donneuse placée sur le lieu : distance exacte (100 m)', c == 200 and d.get('distance_m') == 100, d.get('distance_m'))
    c, d = p.call('GET', f'/jobs/{J1}', adm); p.ok('administrateur : « location » nul sur la fiche membre', c == 200 and d.get('location') is None and str(LIEU[1]) not in json.dumps(d), d)
    c, d = p.call('GET', f'/backoffice/jobs/{J1}', adm); brut = json.dumps(d)
    p.ok('back-office : fiche sans adresse ni position exacte', c == 200 and str(LIEU[0]) not in brut and str(LIEU[1]) not in brut and 'Portail bleu' not in brut and 'location' not in d and 'address' not in d, d)
    p.ok('back-office : tableau de diffusion par cercle', c == 200 and d.get('diffusion', {}).get('circle') == 1 and d['diffusion'].get('circles') == [{'circle': 1, 'notified': 5}], d.get('diffusion') if c == 200 else d)
    k = 900 / _hav(LIEU, flou); dv = (flou[0] - LIEU[0], flou[1] - LIEU[1])
    loin = (LIEU[0] - dv[0] * k, LIEU[1] - dv[1] * k)   # à 900 m du lieu exact, 1,1 km du point flouté
    pres_flou = (flou[0] + dv[0] * k, flou[1] + dv[1] * k)  # à 900 m du point flouté, 1,1 km du lieu exact
    c, d = p.call('GET', f'/jobs/nearby?lat={loin[0]}&lng={loin[1]}&radius_km=1', mariam); p.ok('rayon de recherche mesuré depuis le point flouté : bara absent à 900 m du lieu exact', c == 200 and all(j['id'] != J1 for j in d), [(j['id'], j['distance_m']) for j in d] if c == 200 else d)
    c, d = p.call('GET', f'/jobs/nearby?lat={pres_flou[0]}&lng={pres_flou[1]}&radius_km=1', mariam); moi = next((j for j in (d if c == 200 else []) if j['id'] == J1), None)
    p.ok('… et présent à 900 m du point flouté (distance 900 m)', bool(moi) and moi['distance_m'] == 900 and 'location' not in moi, moi or d)
    c, d = p.call('GET', f'/jobs?q=camionnette&lat={LIEU[0]}&lng={LIEU[1]}', mariam); moi = next((j for j in _items(d) if j['id'] == J1), {})
    p.ok('explorer avec position : distance depuis le point flouté aussi', c == 200 and moi.get('distance_m') == attendue, moi or d)
    c, d = p.call('GET', f'/jobs/{J1}/candidates', mariam); p.ok('équipe : tiers refusé (403)', c == 403, (c, d))
    c, d = p.call('GET', f'/jobs/{J1}/candidates', adm); p.ok('équipe : administrateur refusé (403)', c == 403, (c, d))
    c, d = p.call('GET', f'/jobs/{J1}/candidates', awa); p.ok('équipe vide avant toute acceptation', c == 200 and d == [], d)

    # --- diffuse-next : le cercle 2 élargit sans doublon
    c, d = p.call('POST', f'/backoffice/jobs/{J1}/diffuse-next', koffi); p.ok('diffuse-next : membre refusé', c in (401, 403), (c, d))
    c, d = p.call('POST', f'/backoffice/jobs/{J1}/diffuse-next', adm); p.ok('diffuse-next : cercle 2, une seule personne de plus', c == 200 and d.get('diffusion', {}).get('circle') == 2 and d['diffusion'].get('circles') == [{'circle': 1, 'notified': 5}, {'circle': 2, 'notified': 1}], d.get('diffusion') if c == 200 else d)
    p.ok('cercle 2 : Christelle notifiée', len(_notifs(p, chris, J1, 'job_nearby')) == 1, _notifs(p, chris, J1))
    p.ok('cercle 2 : aucun doublon chez les cinq premiers', all(len(_notifs(p, toks[x], J1, 'job_nearby')) == 1 for x in ('koffi', 'mariam', 'serge', 'fatou', 'ibra')), [len(_notifs(p, toks[x], J1, 'job_nearby')) for x in ('koffi', 'mariam', 'serge', 'fatou', 'ibra')])
    p.ok('cercle 2 : Moussa (8 km) toujours hors rayon', _notifs(p, moussa, J1) == [], _notifs(p, moussa, J1))
    c, d = p.call('GET', f'/jobs/{J1}', awa); p.ok('donneuse : 6 personnes notifiées, cercle 2', c == 200 and d.get('diffusion', {}).get('notified_count') == 6 and d['diffusion'].get('circle') == 2 and d.get('status') == 'broadcasting', d.get('diffusion') if c == 200 else d)

    # --- droits avant acceptation
    c, d = p.call('POST', f'/jobs/{J1}/apply', None); p.ok('accepter un bara : anonyme refusé', c in (401, 403), (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/apply', adm); p.ok('accepter un bara : administrateur refusé (403)', c == 403 and 'administrateurs' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/apply', awa); p.ok('accepter son propre bara refusé (400)', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/apply', koffi, {'latitude': 5.39}); p.ok('accepter : latitude sans longitude refusée', c in INVALIDE, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/start', awa); p.ok('démarrer sans personne : 400 « Personne n\'a encore pris ce bara. »', c == 400 and 'Personne' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/conversations', koffi); p.ok('écrire avant d\'avoir accepté : 400', c == 400 and 'une fois le bara accepté' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/withdraw', koffi); p.ok('se désister d\'un bara non accepté refusé', c in (400, 404), (c, d))

    # --- premier arrivé, premier pris
    c, d = p.call('POST', f'/jobs/{J1}/apply', koffi); cand_k = d if c == 200 else {}
    p.ok('Koffi accepte : pris immédiatement', c == 200 and d.get('status') == 'accepted' and d.get('job_id') == J1 and d.get('decided_at'), (c, d))
    p.ok('distance enregistrée depuis sa disponibilité (300 m, arrondie)', cand_k.get('distance_m') == 300, cand_k)
    ev = wa.event('notification_new', lambda x: (x.get('notification') or {}).get('kind') == 'candidate_received' and x['notification'].get('job_id') == J1)
    p.ok('WebSocket : l\'acceptation arrive en « notification_new » chez la goombosend', bool(ev) and 'Koffi' in ev['notification'].get('body', '') and isinstance(ev.get('unread_count'), int) and ev['unread_count'] >= 1, ev)
    ev = wa.event('notification_new', lambda x: (x.get('notification') or {}).get('kind') == 'job_full' and x['notification'].get('job_id') == J1)
    p.ok('WebSocket : « Votre bara est complet » poussé à la goombosend', bool(ev), wa.inbox)
    ev = wk.event('notification_new', lambda x: (x.get('notification') or {}).get('kind') == 'candidate_accepted' and x['notification'].get('job_id') == J1)
    p.ok('WebSocket : « Ce bara est pour vous » poussé au goomboiste', bool(ev), wk.inbox)
    c, d = p.call('POST', f'/jobs/{J1}/apply', mariam); p.ok('la suivante est refusée : « Trop tard, ce bara vient d\'être pris. »', c == 400 and 'Trop tard' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/apply', koffi); p.ok('accepter deux fois : même ligne (idempotent)', c == 200 and d.get('id') == cand_k.get('id') and d.get('status') == 'accepted', (c, d))
    c, d = p.call('GET', f'/jobs/{J1}', awa); p.ok('dernière place pourvue : bara « complet », plus de cercle prévu', c == 200 and d.get('status') == 'assigned' and d.get('places_left') == 0 and d.get('candidates_count') == 1 and d.get('applications_open') is False and d.get('diffusion', {}).get('next_at') is None and d.get('can_start') is True, d)
    p.ok('notifications : acceptation et « complet » pour Awa, « pour vous » pour Koffi', len(_notifs(p, awa, J1, 'candidate_received')) == 1 and len(_notifs(p, awa, J1, 'job_full')) == 1 and len(_notifs(p, koffi, J1, 'candidate_accepted')) == 1, _notifs(p, awa, J1))
    c, d = p.call('POST', f'/backoffice/jobs/{J1}/diffuse-next', adm); p.ok('bara complet : plus aucun cercle (diffuse-next 400)', c == 400, (c, d))
    c, d = p.call('GET', f'/jobs/{J1}?lat={LIEU[0]}&lng={LIEU[1]}', koffi); p.ok('goomboiste pris : lieu exact, adresse, distance exacte', c == 200 and (d.get('location') or {}).get('latitude') == LIEU[0] and d['location'].get('longitude') == LIEU[1] and d['location'].get('address') == 'Portail bleu, rue des Jardins' and d.get('distance_m') == 100 and d.get('my_candidate_status') == 'accepted', d)
    c, d = p.call('GET', f'/jobs/{J1}', mariam); p.ok('tiers : toujours aucun lieu exact une fois le bara pris', c == 200 and d.get('location') is None and d.get('my_candidate_status') is None, d)
    c, d = p.call('GET', f'/jobs/{J1}/candidates', awa); p.ok('équipe : Koffi, profil public sans téléphone, distance approximative', c == 200 and len(d) == 1 and d[0]['status'] == 'accepted' and d[0]['user']['full_name'] == 'Koffi Yao' and 'phone' not in d[0]['user'] and d[0]['distance_m'] == 300 and 'latitude' not in json.dumps(d), d)
    c, d = p.call('GET', f'/jobs/{J1}/candidates', koffi); p.ok('équipe : même un goomboiste pris ne la lit pas (403)', c == 403, (c, d))
    c, d = p.call('GET', '/jobs?q=camionnette', mariam); p.ok('bara complet retiré de l\'exploration', c == 200 and all(j['id'] != J1 for j in _items(d)), d)
    c, d = p.call('PATCH', f'/jobs/{J1}', awa, {'title': 'Décharger deux camionnettes'}); p.ok('bara complet : plus modifiable (400)', c == 400 and 'plus être modifié' in str(d.get('msg')), (c, d))

    # --- chat en direct
    c, d = p.call('POST', f'/jobs/{J1}/conversations', mariam); p.ok('conversation : tiers sans acceptation refusé (400)', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/conversations', adm); p.ok('conversation : administrateur refusé', c in (400, 403), (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/conversations', awa); p.ok('conversation : la donneuse doit préciser le goomboiste (400)', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/conversations', awa, {'user_id': uid['mariam']}); p.ok('conversation : la donneuse n\'écrit pas à qui n\'a pas accepté (400)', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/conversations', koffi); conv = d if c == 200 else {}
    p.ok('Koffi ouvre la conversation avec la donneuse', c == 200 and d.get('can_write') is True and d.get('i_am_owner') is False and d.get('other', {}).get('full_name') == 'Awa Koné' and d.get('job', {}).get('id') == J1 and d.get('last_message') is None and d.get('unread_count') == 0, (c, d))
    CID = conv.get('id')
    c, d = p.call('POST', f'/jobs/{J1}/conversations', awa, {'user_id': uid['koffi']}); p.ok('la donneuse retrouve la même conversation', c == 200 and d.get('id') == CID and d.get('i_am_owner') is True and d.get('other', {}).get('id') == uid['koffi'], (c, d))
    c, d = p.call('GET', '/conversations', koffi); p.ok('conversation sans message : exclue de la liste', c == 200 and all(x['id'] != CID for x in _items(d)), d)
    c, d = p.call('GET', '/conversations/unread-count', awa); lus0 = d.get('count', 0) if c == 200 else 0
    c, d = p.call('POST', f'/conversations/{CID}/messages', koffi, {'body': '  Bonjour, je pars maintenant, je suis là dans 10 minutes.  '}); m1 = d if c == 200 else {}
    p.ok('Koffi envoie un message par REST', c == 200 and d.get('body') == 'Bonjour, je pars maintenant, je suis là dans 10 minutes.' and d.get('is_mine') is True and d.get('conversation_id') == CID and d.get('sender_id') == uid['koffi'], (c, d))
    ev = wa.event('message_new', lambda x: x.get('conversation_id') == CID)
    p.ok('WebSocket : le message arrive en « message_new » chez l\'autre partie', bool(ev) and ev['message'].get('id') == m1.get('id') and ev['message'].get('body') == m1.get('body') and ev['message'].get('is_mine') is False, ev)
    ev = wk.event('message_new', lambda x: x.get('conversation_id') == CID)
    p.ok('WebSocket : l\'auteur reçoit aussi « message_new » (ses autres appareils)', bool(ev) and ev['message'].get('is_mine') is True, ev)
    p.ok('WebSocket : un tiers connecté ne reçoit rien de cette conversation', wm.event('message_new', lambda x: x.get('conversation_id') == CID, 2) is None)
    ev = wa.event('notification_new', lambda x: (x.get('notification') or {}).get('kind') == 'message_new' and x['notification'].get('conversation_id') == CID)
    p.ok('WebSocket : notification « Nouveau message » avec conversation_id', bool(ev), wa.inbox)
    c, d = p.call('POST', f'/conversations/{CID}/messages', koffi, {'body': 'Je viens avec mes gants.'}); p.ok('deuxième message', c == 200, (c, d))
    p.ok('une seule notification « Nouveau message » par salve', len([n for n in _notifs(p, awa, J1, 'message_new') if n.get('conversation_id') == CID]) == 1, _notifs(p, awa, J1, 'message_new'))
    c, d = p.call('GET', '/conversations/unread-count', awa); p.ok('compteur de messages non lus : +2 pour Awa', c == 200 and d.get('count') == lus0 + 2, (lus0, d))
    c, d = p.call('GET', '/conversations', awa); p.ok('conversation en tête de liste, 2 non lus, dernier message', c == 200 and _items(d)[0]['id'] == CID and _items(d)[0]['unread_count'] == 2 and _items(d)[0]['last_message']['body'] == 'Je viens avec mes gants.' and d.get('total') == 4, d)
    c, d = p.call('GET', f'/conversations/{CID}/messages', awa); p.ok('Awa lit les messages (récent d\'abord, pas les siens)', c == 200 and [m['body'] for m in d] == ['Je viens avec mes gants.', m1.get('body')] and all(m['is_mine'] is False for m in d), d)
    c, d = p.call('GET', f'/conversations/{CID}/messages', mariam); p.ok('conversation du bara : tiers refusé (403)', c == 403, (c, d))
    c, d = p.call('GET', f'/conversations/{CID}/messages', adm); p.ok('conversation du bara : administrateur refusé (403)', c == 403, (c, d))
    c, d = p.call('POST', f'/conversations/{CID}/messages', mariam, {'body': 'Coucou'}); p.ok('conversation du bara : tiers ne peut pas écrire', c in REFUS, (c, d))
    c, d = p.call('POST', f'/conversations/{CID}/messages', koffi, {'body': '   '}); p.ok('message vide refusé', c in INVALIDE, (c, d))
    c, d = p.call('POST', f'/conversations/{CID}/messages', koffi, {'body': 'x' * 1001}); p.ok('message de plus de 1 000 caractères refusé', c in INVALIDE, (c, d))
    c, d = p.call('POST', f'/conversations/{CID}/read', awa); p.ok('Awa marque la conversation lue', c == 200 and d.get('unread_count') == 0, (c, d))
    ev = wk.event('conversation_read', lambda x: x.get('conversation_id') == CID); p.ok('WebSocket : « conversation_read » poussé à l\'autre partie', bool(ev), wk.inbox)
    c, d = p.call('POST', f'/conversations/{CID}/read', awa); p.ok('marquer lue : idempotent', c == 200 and d.get('unread_count') == 0, (c, d))
    c, d = p.call('GET', '/conversations/unread-count', awa); p.ok('compteur revenu à sa valeur', c == 200 and d.get('count') == lus0, (lus0, d))
    p.ok('lire la conversation marque lue sa notification « Nouveau message »', all(n['is_read'] for n in _notifs(p, awa, J1, 'message_new')), _notifs(p, awa, J1, 'message_new'))
    c, d = p.call('POST', f'/conversations/{CID}/messages', awa, {'body': 'Parfait, je vous attends devant le portail bleu.'}); p.ok('Awa répond', c == 200 and d.get('is_mine') is True, (c, d))
    ev = wk.event('message_new', lambda x: x.get('conversation_id') == CID and x['message'].get('is_mine') is False); p.ok('WebSocket : la réponse arrive chez Koffi', bool(ev) and 'portail bleu' in ev['message'].get('body', ''), wk.inbox)

    # --- démarrer
    for nom, t in (('tiers', mariam), ('goomboiste pris', koffi), ('administrateur', adm)):
        c, d = p.call('POST', f'/jobs/{J1}/start', t); p.ok(f'démarrer : {nom} refusé', c in REFUS, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/complete', awa); p.ok('terminer un bara pas encore démarré : 400', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', awa, {'target_id': uid['koffi'], 'rating': 5}); p.ok('avis avant la fin du bara : 400', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/start', awa); p.ok('Awa démarre : « en cours », heure de début posée', c == 200 and d.get('status') == 'in_progress' and d.get('started_at') and d.get('can_complete') is True and d.get('can_start') is False and d.get('can_cancel') is True and d.get('workers_needed') == 1, (c, d))
    debut = d.get('started_at') if c == 200 else None
    c, d = p.call('POST', f'/jobs/{J1}/start', awa); p.ok('démarrer deux fois : idempotent', c == 200 and d.get('status') == 'in_progress' and d.get('started_at') == debut, (c, d))
    p.ok('notification « Le bara commence » pour Koffi, une seule', len(_notifs(p, koffi, J1, 'job_started')) == 1, _notifs(p, koffi, J1, 'job_started'))
    ev = wk.event('notification_new', lambda x: (x.get('notification') or {}).get('kind') == 'job_started'); p.ok('WebSocket : « job_started » poussé à Koffi', bool(ev), wk.inbox)
    c, d = p.call('POST', f'/jobs/{J1}/withdraw', koffi); p.ok('se désister d\'un bara commencé : 400', c == 400 and 'commencé' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/release', awa, {'candidate_id': cand_k.get('id')}); p.ok('écarter une fois le bara commencé : 400', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/apply', mariam); p.ok('accepter un bara déjà démarré : 400', c == 400, (c, d))
    c, d = p.call('PATCH', f'/jobs/{J1}', awa, {'title': 'Décharger deux camionnettes'}); p.ok('bara en cours : plus modifiable (400)', c == 400, (c, d))
    c, d = p.call('POST', f'/conversations/{CID}/messages', koffi, {'body': 'Je suis devant le portail.'}); p.ok('on s\'écrit encore pendant le bara', c == 200, (c, d))
    c, d = p.call('GET', f'/jobs/{J1}', koffi); p.ok('goomboiste pris : lieu exact toujours servi pendant le bara', c == 200 and d.get('location') and d.get('status') == 'in_progress' and d.get('can_complete') is False, d)

    # --- terminer
    for nom, t in (('tiers', mariam), ('goomboiste pris', koffi), ('administrateur', adm)):
        c, d = p.call('POST', f'/jobs/{J1}/complete', t); p.ok(f'terminer : {nom} refusé', c in REFUS, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/complete', awa); p.ok('Awa termine : « terminé », heure de fin posée', c == 200 and d.get('status') == 'completed' and d.get('completed_at') and d.get('can_complete') is False and d.get('can_cancel') is False, (c, d))
    p.ok('fiche : avis à donner sur Koffi', c == 200 and len(d.get('pending_reviews', [])) == 1 and d['pending_reviews'][0]['target']['id'] == uid['koffi'] and d['pending_reviews'][0]['target_is_owner'] is False, d.get('pending_reviews') if c == 200 else d)
    c, d = p.call('POST', f'/jobs/{J1}/complete', awa); p.ok('terminer deux fois : idempotent', c == 200 and d.get('status') == 'completed', (c, d))
    p.ok('notification « Bara terminé : donnez votre avis » aux deux parties, une seule chacun', len(_notifs(p, awa, J1, 'job_completed')) == 1 and len(_notifs(p, koffi, J1, 'job_completed')) == 1, (_notifs(p, awa, J1, 'job_completed'), _notifs(p, koffi, J1, 'job_completed')))
    c, d = p.call('POST', f'/jobs/{J1}/cancel', awa, {'reason': 'Finalement non merci'}); p.ok('annuler un bara terminé : 400', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/start', awa); p.ok('redémarrer un bara terminé : 400', c == 400, (c, d))
    c, d = p.call('POST', f'/conversations/{CID}/messages', koffi, {'body': 'Merci !'}); p.ok('bara terminé : « Cette conversation est terminée. »', c == 400 and 'terminée' in str(d.get('msg')), (c, d))
    c, d = p.call('GET', f'/conversations/{CID}/messages', koffi); p.ok('conversation terminée : toujours lisible', c == 200 and len(d) == 4, d)
    c, d = p.call('POST', f'/jobs/{J1}/conversations', koffi); p.ok('conversation terminée : can_write faux', c == 200 and d.get('id') == CID and d.get('can_write') is False and d.get('job', {}).get('status') == 'completed', (c, d))
    c, d = p.call('GET', f'/jobs/{J1}', koffi); p.ok('fiche du goomboiste : avis à donner sur la goombosend', c == 200 and len(d.get('pending_reviews', [])) == 1 and d['pending_reviews'][0]['target_is_owner'] is True and d['pending_reviews'][0]['target']['id'] == uid['awa'], d.get('pending_reviews') if c == 200 else d)
    c, d = p.call('GET', '/reviews/pending', awa); p.ok('avis à donner par Awa : 2 (Moussa et Koffi)', c == 200 and len(d) == 2 and {x['target']['full_name'] for x in d} == {'Moussa Bamba', 'Koffi Yao'}, d)

    # --- avis croisés et réputation
    c, d = p.call('POST', f'/jobs/{J1}/reviews', awa, {'target_id': uid['koffi'], 'rating': 2}); p.ok('note ≤ 3 sans explication refusée', c in INVALIDE, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', awa, {'target_id': uid['koffi'], 'rating': 6}); p.ok('note de 6 refusée', c in INVALIDE, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', awa, {'target_id': uid['koffi'], 'rating': 4, 'issues': ['unpaid']}); p.ok('point de la famille « goombosend » sur un goomboiste : 400', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', awa, {'target_id': uid['mariam'], 'rating': 5}); p.ok('noter quelqu\'un qui n\'a pas fait le bara : 400', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', awa, {'target_id': uid['awa'], 'rating': 5}); p.ok('se noter soi-même : 400', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', mariam, {'target_id': uid['awa'], 'rating': 5}); p.ok('avis d\'un tiers qui n\'a pas participé : 403', c == 403, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', adm, {'target_id': uid['koffi'], 'rating': 5}); p.ok('avis de l\'administrateur refusé', c in REFUS, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', koffi, {'target_id': uid['awa'], 'rating': 3, 'issues': ['late']}); p.ok('point de la famille « goomboiste » sur une goombosend : 400', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', awa, {'target_id': uid['koffi'], 'rating': 4, 'issues': ['late'], 'comment': 'Bon travail, dix minutes de retard.'})
    p.ok('Awa note Koffi : 4, « en retard »', c == 200 and d.get('rating') == 4 and d.get('issues') == ['late'] and d.get('author', {}).get('id') == uid['awa'] and d.get('target_id') == uid['koffi'] and d.get('job_id') == J1 and d.get('job_title') == 'Décharger une camionnette de cartons', (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', awa, {'target_id': uid['koffi'], 'rating': 5}); p.ok('second avis : « Vous avez déjà donné votre avis. »', c == 400 and 'déjà donné' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f'/jobs/{J1}/reviews', koffi, {'target_id': uid['awa'], 'rating': 5}); p.ok('Koffi note Awa : 5, tout s\'est bien passé', c == 200 and d.get('rating') == 5 and d.get('issues') == [] and d.get('comment') is None, (c, d))
    c, d = p.call('GET', f"/profiles/{uid['koffi']}", mariam); p.ok('réputation de Koffi recalculée : 4,5 sur 4 avis, 3 bara réalisés', c == 200 and d.get('rating_avg') == 4.5 and d.get('rating_count') == 4 and d.get('jobs_done') == 3, d)
    c, d = p.call('GET', f"/profiles/{uid['awa']}", mariam); p.ok('réputation d\'Awa recalculée : 4,9 sur 7 avis', c == 200 and d.get('rating_avg') == 4.9 and d.get('rating_count') == 7, d)
    c, d = p.call('GET', f"/profiles/{uid['koffi']}/reviews", mariam); p.ok('avis publics de Koffi : le nouveau en tête, auteur compris', c == 200 and d.get('total') == 4 and _items(d)[0].get('job_id') == J1 and _items(d)[0]['author']['full_name'] == 'Awa Koné', d)
    p.ok('notification « Vous avez reçu un avis » aux deux', len(_notifs(p, koffi, J1, 'review_received')) == 1 and len(_notifs(p, awa, J1, 'review_received')) == 1, _notifs(p, koffi, J1, 'review_received'))
    c, d = p.call('GET', '/reviews/pending', awa); p.ok('avis à donner par Awa : retour à 1', c == 200 and len(d) == 1, d)
    c, d = p.call('GET', f'/jobs/{J1}', awa); p.ok('fiche : plus d\'avis à donner', c == 200 and d.get('pending_reviews') == [], d.get('pending_reviews') if c == 200 else d)
    c, d = p.call('GET', f'/jobs/{J1}', mariam); p.ok('bara terminé : tiers toujours sans lieu exact', c == 200 and d.get('location') is None and d.get('status') == 'completed', d)

    # ======================================================================
    # 2. Désistement, mise à l'écart, modification, chevauchement, annulation en cours
    # ======================================================================
    c, d = p.call('POST', '/jobs', awa, bara(title='Ranger une réserve de boutique', workers_needed=2, scheduled_at=_when(21, 10), pay_amount=4000)); j2 = d if c == 200 else {}
    J2 = j2.get('id'); p.ok('deuxième bara publié, 2 places', c == 200 and j2.get('places_left') == 2 and j2.get('status') == 'broadcasting', (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/apply', mariam, {'latitude': 5.30, 'longitude': -4.00}); cand_m = d if c == 200 else {}
    p.ok('Mariam prend la première place (distance de sa disponibilité, pas celle du corps)', c == 200 and d.get('status') == 'accepted' and d.get('distance_m') in (700, 800), (c, d))
    c, d = p.call('GET', f'/jobs/{J2}', awa); p.ok('une place prise : diffusion toujours en cours, 1 place restante', c == 200 and d.get('status') == 'broadcasting' and d.get('places_left') == 1 and d.get('applications_open') is True and d.get('can_start') is True, d)
    c, d = p.call('POST', f'/jobs/{J2}/apply', aya, {'latitude': LIEU[0] + 0.01, 'longitude': LIEU[1]}); cand_a = d if c == 200 else {}
    p.ok('Aya (indisponible) prend la dernière place : distance depuis la position envoyée', c == 200 and d.get('status') == 'accepted' and d.get('distance_m') == 1100, (c, d))
    c, d = p.call('GET', f'/jobs/{J2}', awa); p.ok('bara complet', c == 200 and d.get('status') == 'assigned' and d.get('places_left') == 0, d)
    c, d = p.call('POST', f'/jobs/{J2}/apply', serge); p.ok('troisième personne refusée : plus de place', c == 400 and 'Trop tard' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/withdraw', aya); p.ok('Aya se désiste', c == 200 and d.get('status') == 'withdrawn' and d.get('id') == cand_a.get('id'), (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/withdraw', aya); p.ok('désistement idempotent', c == 200 and d.get('status') == 'withdrawn', (c, d))
    c, d = p.call('GET', f'/jobs/{J2}', awa); p.ok('le désistement rouvre la place : bara « ouvert », 1 place', c == 200 and d.get('status') == 'open' and d.get('places_left') == 1 and d.get('candidates_count') == 1 and d.get('applications_open') is True, d)
    p.ok('notification « Un goomboiste s\'est désisté » pour Awa', len(_notifs(p, awa, J2, 'candidate_withdrawn')) == 1, _notifs(p, awa, J2))
    c, d = p.call('GET', f'/jobs/{J2}/candidates', awa); p.ok('équipe : les désistés n\'y figurent pas', c == 200 and [x['user']['full_name'] for x in d] == ['Mariam Traoré'], d)
    c, d = p.call('GET', f'/jobs/{J2}', aya); p.ok('désistée : plus de lieu exact', c == 200 and d.get('location') is None and d.get('my_candidate_status') == 'withdrawn', d)
    c, d = p.call('GET', '/candidates/mine?status=withdrawn', aya); p.ok('mes bara : le désistement y figure', c == 200 and any(x['job']['id'] == J2 for x in _items(d)), d)
    c, d = p.call('POST', f'/jobs/{J2}/conversations', aya); p.ok('désistée : ne peut pas ouvrir de conversation (400)', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/apply', aya); p.ok('après un désistement, reprendre la place : même ligne, « pris »', c == 200 and d.get('status') == 'accepted' and d.get('id') == cand_a.get('id'), (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/conversations', aya); conv_aya = d if c == 200 else {}
    c, d = p.call('POST', f"/conversations/{conv_aya.get('id')}/messages", aya, {'body': 'Je serai là à 10 h.'}); p.ok('Aya, prise, écrit à la donneuse', c == 200, (c, d))
    # mise à l'écart
    c, d = p.call('POST', f'/jobs/{J2}/release', mariam, {'candidate_id': cand_a.get('id')}); p.ok('écarter : une autre goomboiste refusée', c in REFUS, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/release', adm, {'candidate_id': cand_a.get('id')}); p.ok('écarter : administrateur refusé', c in REFUS, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/release', awa, {'candidate_id': cand_k.get('id')}); p.ok('écarter une personne d\'un autre bara : 404', c == 404, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/release', awa, {'candidate_id': cand_a.get('id')}); p.ok('Awa écarte Aya', c == 200 and d.get('status') == 'rejected' and d.get('user', {}).get('full_name') == 'Aya Konan', (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/release', awa, {'candidate_id': cand_a.get('id')}); p.ok('mise à l\'écart idempotente', c == 200 and d.get('status') == 'rejected', (c, d))
    c, d = p.call('GET', f'/jobs/{J2}', awa); p.ok('la mise à l\'écart rouvre la place', c == 200 and d.get('status') == 'open' and d.get('places_left') == 1, d)
    p.ok('notification « Le donneur vous a écarté » pour Aya', len(_notifs(p, aya, J2, 'candidate_rejected')) == 1, _notifs(p, aya, J2))
    c, d = p.call('POST', f'/jobs/{J2}/apply', aya); p.ok('écartée : ne peut plus accepter ce bara', c == 400 and 'pas retenu' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/withdraw', aya); p.ok('écartée : pas de désistement possible', c == 400, (c, d))
    c, d = p.call('GET', f'/jobs/{J2}', aya); p.ok('écartée : plus de lieu exact', c == 200 and d.get('location') is None and d.get('my_candidate_status') == 'rejected', d)
    c, d = p.call('POST', f"/conversations/{conv_aya.get('id')}/messages", aya, {'body': 'Pourquoi ?'}); p.ok('écartée : la conversation n\'accepte plus de message', c == 400, (c, d))
    c, d = p.call('GET', f"/conversations/{conv_aya.get('id')}/messages", aya); p.ok('écartée : conversation toujours lisible', c == 200 and len(d) == 1, d)
    c, d = p.call('GET', f'/jobs/{J2}/candidates', awa); p.ok('équipe : prises d\'abord, écartées ensuite', c == 200 and [(x['user']['full_name'], x['status']) for x in d] == [('Mariam Traoré', 'accepted'), ('Aya Konan', 'rejected')], d)
    # modification
    c, d = p.call('PATCH', f'/jobs/{J2}', mariam, {'title': 'Ranger autre chose'}); p.ok('modifier : goomboiste prise refusée', c in REFUS, (c, d))
    c, d = p.call('PATCH', f'/jobs/{J2}', adm, {'title': 'Ranger autre chose'}); p.ok('modifier : administrateur refusé', c in REFUS, (c, d))
    c, d = p.call('PATCH', f'/jobs/{J2}', awa, {'title': 'Ranger la réserve de la boutique', 'description': 'Ranger les cartons par taille et balayer la réserve.'}); p.ok('Awa modifie titre et description', c == 200 and d.get('title') == 'Ranger la réserve de la boutique' and d.get('pay_amount') == 4000, (c, d))
    p.ok('notification « Bara modifié » à la goomboiste prise', len(_notifs(p, mariam, J2, 'job_updated')) == 1, _notifs(p, mariam, J2))
    for champ, val in (('pay_amount', 9000), ('pay_unit', 'heure'), ('scheduled_at', _when(22, 10)), ('duration_minutes', 240), ('latitude', 5.40), ('longitude', -3.98)):
        c, d = p.call('PATCH', f'/jobs/{J2}', awa, {champ: val}); p.ok(f'bara déjà pris : modifier {champ} refusé (400)', c == 400 and 'annulez et republiez' in str(d.get('msg')), (c, d))
    c, d = p.call('PATCH', f'/jobs/{J2}', awa, {'pay_amount': 50}); p.ok('modifier : montant hors bornes refusé', c in INVALIDE, (c, d))
    c, d = p.call('PATCH', f'/jobs/{J2}', awa, {'workers_needed': 3}); p.ok('augmenter le nombre de places', c == 200 and d.get('workers_needed') == 3 and d.get('places_left') == 2 and d.get('status') == 'open', (c, d))
    c, d = p.call('PATCH', f'/jobs/{J2}', awa, {'workers_needed': 1}); p.ok('ramener les places au nombre déjà pris : bara « complet »', c == 200 and d.get('workers_needed') == 1 and d.get('places_left') == 0 and d.get('status') == 'assigned', (c, d))

    # chevauchement : Mariam est prise sur J2 (J+21, 10 h à 12 h)
    c, d = p.call('POST', '/jobs', awa, bara(title='Porter des cartons au premier étage', scheduled_at=_when(21, 11), pay_amount=3000)); j3 = d if c == 200 else {}
    J3 = j3.get('id'); p.ok('troisième bara, créneau qui chevauche (11 h à 13 h)', c == 200 and j3.get('status') == 'broadcasting', (c, d))
    p.ok('diffusion : une goomboiste déjà prise sur ce créneau n\'est pas notifiée', _notifs(p, mariam, J3) == [] and (j3.get('diffusion') or {}).get('notified_count') == 5, (j3.get('diffusion'), _notifs(p, mariam, J3)))
    p.ok('… et la sixième disponible prend sa place dans le cercle 1', len(_notifs(p, chris, J3, 'job_nearby')) == 1, _notifs(p, chris, J3))
    c, d = p.call('POST', f'/jobs/{J3}/apply', mariam); p.ok('chevauchement : « Vous avez déjà un bara sur ce créneau. »', c == 400 and 'créneau' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/diffuse-next', adm); p.ok('cercle 2 vide : avance quand même', c == 200 and d.get('diffusion', {}).get('circle') == 2 and sum(x['notified'] for x in d['diffusion'].get('circles', [])) == 5 and d.get('status') == 'broadcasting', d.get('diffusion') if c == 200 else d)
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/diffuse-next', adm); p.ok('cercle 3 : rayon de 10 km, Moussa (8 km) notifié', c == 200 and d.get('diffusion', {}).get('circle') == 3 and d['diffusion'].get('radius_km') == 10 and len(_notifs(p, moussa, J3, 'job_nearby')) == 1 and d.get('status') == 'broadcasting', d.get('diffusion') if c == 200 else d)
    n = _notifs(p, moussa, J3, 'job_nearby'); p.ok('notification de Moussa : « à 7,7 km » (depuis le point flouté)', bool(n) and '7,7 km' in n[0]['body'] and '3 000 FCFA' in n[0]['body'], n)
    # masquage par la modération pendant la diffusion
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/hide', koffi, {'reason': 'Annonce douteuse'}); p.ok('masquer : membre refusé', c in (401, 403), (c, d))
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/hide', adm, {'reason': 'abc'}); p.ok('masquer sans motif suffisant refusé', c in INVALIDE, (c, d))
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/hide', adm, {'reason': 'Annonce à vérifier avant diffusion.'}); p.ok('l\'administrateur masque le bara', c == 200 and d.get('is_hidden') is True and d.get('hidden_reason') == 'Annonce à vérifier avant diffusion.', (c, d))
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/hide', adm, {'reason': 'Annonce à vérifier avant diffusion.'}); p.ok('masquer : idempotent', c == 200 and d.get('is_hidden') is True, (c, d))
    c, d = p.call('GET', f'/jobs/{J3}', koffi); p.ok('bara masqué : 404 pour un tiers', c == 404, (c, d))
    c, d = p.call('POST', f'/jobs/{J3}/apply', koffi); p.ok('bara masqué : impossible de l\'accepter', c in (400, 404), (c, d))
    c, d = p.call('GET', '/jobs?q=premier%20%C3%A9tage', koffi); p.ok('bara masqué : absent de l\'exploration', c == 200 and all(j['id'] != J3 for j in _items(d)), d)
    c, d = p.call('GET', f'/jobs/nearby?lat={ANGRE[0]}&lng={ANGRE[1]}&radius_km=3', koffi); p.ok('bara masqué : absent des bara proches', c == 200 and all(j['id'] != J3 for j in d), d)
    c, d = p.call('GET', f'/jobs/{J3}', awa); p.ok('bara masqué : visible de sa donneuse, avec le motif', c == 200 and d.get('is_hidden') is True and d.get('hidden_reason') == 'Annonce à vérifier avant diffusion.' and d.get('applications_open') is False, d)
    p.ok('notification « Bara masqué par la modération » à la donneuse', len(_notifs(p, awa, J3, 'job_hidden')) == 1, _notifs(p, awa, J3))
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/diffuse-next', adm); p.ok('diffuse-next sur un bara masqué : 400', c == 400, (c, d))
    c, d = p.call('GET', '/backoffice/jobs?hidden=true', adm); p.ok('back-office : filtre des bara masqués', c == 200 and d.get('total') == 1 and _items(d)[0]['id'] == J3, d)
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/unhide', adm); p.ok('l\'administrateur réaffiche le bara', c == 200 and d.get('is_hidden') is False, (c, d))
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/unhide', adm); p.ok('réafficher : idempotent', c == 200 and d.get('is_hidden') is False, (c, d))
    c, d = p.call('GET', f'/jobs/{J3}', koffi); p.ok('bara réaffiché : de nouveau visible, sans motif pour un tiers', c == 200 and d.get('hidden_reason') is None and d.get('applications_open') is True, d)
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/diffuse-next', adm); p.ok('dernier cercle (20 km) : bara « ouvert », plus d\'échéance', c == 200 and d.get('status') == 'open' and d.get('diffusion', {}).get('circle') == 4 and d['diffusion'].get('radius_km') == 20 and d['diffusion'].get('next_at') is None, d.get('diffusion') if c == 200 else d)
    p.ok('journal de diffusion : 6 personnes, chacune une seule fois', c == 200 and sum(x['notified'] for x in d['diffusion'].get('circles', [])) == 6 and all(len(_notifs(p, toks[x], J3, 'job_nearby')) == 1 for x in ('koffi', 'serge', 'fatou', 'ibra', 'chris', 'moussa')), d.get('diffusion') if c == 200 else d)
    c, d = p.call('POST', f'/backoffice/jobs/{J3}/diffuse-next', adm); p.ok('diffusion terminée : diffuse-next 400', c == 400, (c, d))
    c, d = p.call('POST', '/backoffice/jobs/999999/diffuse-next', adm); p.ok('diffuse-next sur un bara inconnu : 404', c == 404, (c, d))

    # annulation en cours (J2 : Mariam seule prise)
    c, d = p.call('POST', f'/jobs/{J2}/start', awa); p.ok('Awa démarre le deuxième bara', c == 200 and d.get('status') == 'in_progress', (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/apply', ibra); p.ok('bara démarré : candidatures fermées', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/withdraw', mariam); p.ok('bara démarré : désistement refusé', c == 400 and 'commencé' in str(d.get('msg')), (c, d))
    for nom, t in (('goomboiste prise', mariam), ('tiers', koffi), ('administrateur', adm)):
        c, d = p.call('POST', f'/jobs/{J2}/cancel', t, {'reason': 'Je ne veux plus de ce bara.'}); p.ok(f'annuler : {nom} refusé', c in REFUS, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/cancel', awa, {'reason': 'non'}); p.ok('annuler sans motif suffisant refusé', c in INVALIDE, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/cancel', awa, {}); p.ok('annuler sans motif refusé', c in INVALIDE, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/cancel', awa, {'reason': 'La livraison est reportée, désolée.'}); p.ok('Awa annule en cours de bara, comme une course', c == 200 and d.get('status') == 'cancelled' and d.get('cancel_reason') == 'La livraison est reportée, désolée.' and d.get('started_at') and d.get('can_cancel') is False, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/cancel', awa, {'reason': 'Encore une fois pour voir.'}); p.ok('annuler deux fois : idempotent, motif conservé', c == 200 and d.get('status') == 'cancelled' and d.get('cancel_reason') == 'La livraison est reportée, désolée.', (c, d))
    n = _notifs(p, mariam, J2, 'job_cancelled'); p.ok('notification « Bara annulé » à la goomboiste prise, une seule', len(n) == 1, n)
    p.ok('pas de notification d\'annulation pour l\'écartée', _notifs(p, aya, J2, 'job_cancelled') == [], _notifs(p, aya, J2))
    c, d = p.call('GET', f'/jobs/{J2}', mariam); p.ok('fiche annulée : motif visible de la goomboiste', c == 200 and d.get('status') == 'cancelled' and d.get('cancel_reason'), d)
    for action in ('start', 'complete'):
        c, d = p.call('POST', f'/jobs/{J2}/{action}', awa); p.ok(f'bara annulé : {action} refusé (400)', c == 400, (c, d))
    c, d = p.call('PATCH', f'/jobs/{J2}', awa, {'title': 'Encore un essai de titre'}); p.ok('bara annulé : plus modifiable', c == 400, (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/conversations', mariam); p.ok('bara annulé : conversation fermée à l\'écriture', c in (200, 400) and (c == 400 or d.get('can_write') is False), (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/reviews', mariam, {'target_id': uid['awa'], 'rating': 2, 'issues': ['job_differs'], 'comment': 'Annulé une fois sur place.'}); p.ok('avis possible sur un bara annulé après démarrage', c == 200 and d.get('issues') == ['job_differs'], (c, d))
    c, d = p.call('POST', f'/jobs/{J2}/reviews', aya, {'target_id': uid['awa'], 'rating': 1, 'comment': 'Écartée sans raison.'}); p.ok('avis d\'une personne écartée refusé', c in (400, 403), (c, d))
    c, d = p.call('GET', f"/profiles/{uid['awa']}", koffi); p.ok('réputation d\'Awa : 4,5 sur 8 avis', c == 200 and d.get('rating_avg') == 4.5 and d.get('rating_count') == 8, d)
    c, d = p.call('POST', f'/jobs/{J3}/apply', mariam); cand_m3 = d if c == 200 else {}
    p.ok('le bara annulé ne bloque plus le créneau : Mariam peut prendre l\'autre', c == 200 and d.get('status') == 'accepted', (c, d))
    c, d = p.call('GET', '/jobs/mine?status=assigned', awa); p.ok('mes bara filtrés par statut', c == 200 and any(j['id'] == J3 for j in _items(d)) and all(j['status'] == 'assigned' for j in _items(d)), d)

    # ======================================================================
    # Publication : catalogue, compétence exigée, photos, bornes, droits
    # ======================================================================
    c, d = p.call('POST', '/jobs/photos', awa, files={'file': ('bara.png', 'image/png', p.PNG)}); ph = d if c == 200 else {}
    p.ok('photo de bara déposée : clé et chemin', c == 200 and ph.get('key') and str(ph.get('url')).startswith('/api/v1/media/'), (c, d))
    s, content = p._send(p.root + str(ph.get('url')), 'GET', None, None, None); p.ok('photo de bara téléchargée, empreinte SHA-256 identique', s == 200 and hashlib.sha256(content).digest() == hashlib.sha256(p.PNG).digest(), (s, ph))
    c, d = p.call('POST', '/jobs/photos', koffi, files={'file': ('k.png', 'image/png', p.PNG)}); ph_k = d if c == 200 else {}
    c, d = p.call('POST', '/jobs/photos', awa, files={'file': ('doc.pdf', 'application/pdf', p.PDF)}); p.ok('photo de bara : PDF refusé (403)', c == 403, (c, d))
    c, d = p.call('POST', '/jobs/photos', None, files={'file': ('a.png', 'image/png', p.PNG)}); p.ok('photo de bara : anonyme refusé', c in (401, 403), (c, d))
    j4_body = bara(title='Laver une voiture', job_type_id=laver.get('id'), category_id=auto, required_skill_id=sk.get('Lavage auto'), scheduled_at=_when(22, 9), pay_amount=1500, pay_unit='heure', duration_minutes=60, photos=[ph.get('key')])
    c, d = p.call('POST', '/jobs', awa, {**j4_body, 'photos': [ph_k.get('key')]}); p.ok('photo téléversée par un autre : clé refusée (400)', c == 400, (c, d))
    cinq = [ph.get('key')]
    for i in range(4):
        c, d = p.call('POST', '/jobs/photos', awa, files={'file': (f'b{i}.png', 'image/png', p.PNG)}); cinq.append(d.get('key') if c == 200 else None)
    c, d = p.call('POST', '/jobs', awa, {**j4_body, 'photos': cinq}); p.ok('cinq photos distinctes refusées (4 au plus)', len(set(cinq)) == 5 and c in INVALIDE, (c, cinq, d))
    c, d = p.call('POST', '/jobs', awa, {**j4_body, 'category_id': manut}); p.ok('type de bara d\'une autre catégorie : 400', c == 400, (c, d))
    c, d = p.call('POST', '/jobs', awa, {**j4_body, 'job_type_id': jt_mini.get('id')}); p.ok('type de bara inactif : 400', c == 400, (c, d))
    c, d = p.call('POST', '/jobs', awa, {**j4_body, 'category_id': kat.get('id'), 'job_type_id': None}); p.ok('catégorie inactive : 400', c == 400, (c, d))
    c, d = p.call('POST', '/jobs', awa, {**j4_body, 'required_skill_id': sk_new.get('id')}); p.ok('compétence exigée inactive refusée', c in INVALIDE, (c, d))
    c, d = p.call('POST', '/jobs', awa, j4_body); j4 = d if c == 200 else {}; J4 = j4.get('id')
    p.ok('bara choisi dans le catalogue : type, compétence, photo, unité « par heure »', c == 200 and (j4.get('job_type') or {}).get('id') == laver.get('id') and (j4.get('required_skill') or {}).get('name') == 'Lavage auto' and j4.get('photo_urls') == [ph.get('url')] and j4.get('cover_url') == ph.get('url') and j4.get('pay_unit') == 'heure' and j4.get('category', {}).get('id') == auto, (c, d))
    p.ok('compétence exigée : seul Serge (Lavage auto) est notifié', (j4.get('diffusion') or {}).get('notified_count') == 1 and len(_notifs(p, serge, J4, 'job_nearby')) == 1 and _notifs(p, koffi, J4) == [], j4.get('diffusion'))
    n = _notifs(p, serge, J4, 'job_nearby'); p.ok('notification : « à 1,1 km » (depuis le point flouté), « 1 500 FCFA »', bool(n) and '1,1 km' in n[0]['body'] and '1 500 FCFA' in n[0]['body'], n)
    dans = datetime.now(timezone.utc)
    for label, patch in (('date passée', dict(scheduled_at=(dans - timedelta(hours=2)).isoformat())), ('date à plus de 60 jours', dict(scheduled_at=(dans + timedelta(days=61)).isoformat())),
                         ('date sans fuseau', dict(scheduled_at=(dans + timedelta(days=3)).replace(tzinfo=None).isoformat())), ('montant de 50 FCFA', dict(pay_amount=50))):
        c, d = p.call('POST', '/jobs', awa, {**j4_body, **patch}); p.ok(f'publication refusée : {label}', c in INVALIDE, (c, d))
    c, d = p.call('POST', '/jobs', awa, {**j4_body, 'title': 'Abc'}); p.ok('publication refusée : titre de 3 lettres, message en français', c in INVALIDE and re.search(r'[a-zé]', str(d.get('msg', ''))) and 'String should' not in str(d.get('msg', '')), (c, d))
    for label, patch in (('montant de 1 000 001 FCFA', dict(pay_amount=1_000_001)), ('durée de 10 minutes', dict(duration_minutes=10)), ('durée de plus de 24 h', dict(duration_minutes=1441)),
                         ('21 personnes', dict(workers_needed=21)), ('aucune personne', dict(workers_needed=0)), ('description trop courte', dict(description='Court')),
                         ('unité inconnue', dict(pay_unit='semaine')), ('commune inconnue', dict(commune='dakar')), ('catégorie inconnue', dict(category_id=999999)),
                         ('date passée', dict(scheduled_at=(dans - timedelta(hours=2)).isoformat())), ('date à plus de 60 jours', dict(scheduled_at=(dans + timedelta(days=61)).isoformat()))):
        c, d = p.call('PATCH', f'/jobs/{J4}', awa, patch); p.ok(f'modification refusée : {label}', c in (400, 404, 422), (c, d))
    c, d = p.call('POST', '/jobs', adm, bara()); p.ok('administrateur : ne publie pas (403)', c == 403 and 'administrateurs' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', '/jobs', None, bara()); p.ok('anonyme : ne publie pas', c in (401, 403), (c, d))
    c, d = p.call('PATCH', f'/jobs/{J4}', awa, {'category_id': manut}); p.ok('modifier : catégorie incompatible avec le type (400)', c == 400, (c, d))
    c, d = p.call('PATCH', f'/jobs/{J4}', awa, {'pay_amount': 2000, 'scheduled_at': _when(22, 10)}); p.ok('sans personne prise : montant et horaire modifiables', c == 200 and d.get('pay_amount') == 2000, (c, d))
    c, d = p.call('POST', f'/jobs/{J4}/cancel', awa, {'reason': 'La voiture est vendue.'}); p.ok('annulation pendant la diffusion', c == 200 and d.get('status') == 'cancelled' and d.get('diffusion', {}).get('next_at') is None, (c, d))
    c, d = p.call('POST', f'/jobs/{J4}/apply', serge); p.ok('bara annulé : plus proposé (400)', c == 400, (c, d))
    c, d = p.call('POST', f'/backoffice/jobs/{J4}/diffuse-next', adm); p.ok('bara annulé : plus aucun cercle (400)', c == 400, (c, d))

    # --- droits sur les bara des autres (bara O8 de Koffi, A1 d'Awa)
    O8 = o8.get('id')
    for label, method, path, body in (('modifier', 'PATCH', f'/jobs/{O8}', {'title': 'Titre détourné par une autre'}), ('annuler', 'POST', f'/jobs/{O8}/cancel', {'reason': 'Pas mon bara mais tant pis'}),
                                      ('démarrer', 'POST', f'/jobs/{O8}/start', None), ('terminer', 'POST', f'/jobs/{O8}/complete', None), ('lire l\'équipe', 'GET', f'/jobs/{O8}/candidates', None),
                                      ('écarter', 'POST', f'/jobs/{O8}/release', {'candidate_id': 1})):
        c, d = p.call(method, path, awa, body); p.ok(f'bara d\'un autre membre : {label} refusé', c in REFUS, (c, d))
        c, d = p.call(method, path, adm, body); p.ok(f'administrateur à la place du donneur : {label} refusé', c in REFUS, (c, d))
    c, d = p.call('GET', f'/jobs/{O8}', koffi); p.ok('le bara de Koffi est intact', c == 200 and d.get('title') == 'Installer chaises et bâches pour un mariage' and d.get('status') == 'open' and d.get('candidates_count') == 2, d)
    c, d = p.call('POST', f"/jobs/{a4.get('id')}/apply", koffi); p.ok('bara de démonstration ouvert : Koffi le prend, il devient complet', c == 200 and d.get('status') == 'accepted', (c, d))
    c, d = p.call('POST', f"/jobs/{a6.get('id')}/apply", ibra); p.ok('écarté dans le jeu de démonstration (Ibrahim, A6) : refusé', c == 400 and 'pas retenu' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', f"/jobs/{a4.get('id')}/withdraw", koffi); p.ok('Koffi se désiste du bara de démonstration', c == 200 and d.get('status') == 'withdrawn', (c, d))

    # ======================================================================
    # Signalements
    # ======================================================================
    c, d = p.call('POST', '/reports', mariam, {'target_user_id': uid['awa'], 'job_id': J2, 'reason': 'unpaid', 'details': 'Bara annulé sur place, déplacement non payé.'}); rep = d if c == 200 else {}
    p.ok('Mariam signale la donneuse d\'un bara partagé', c == 200 and d.get('status') == 'open' and d.get('reason') == 'unpaid' and d.get('target_user_id') == uid['awa'] and d.get('job_id') == J2, (c, d))
    c, d = p.call('POST', '/reports', mariam, {'target_user_id': uid['awa'], 'job_id': J2, 'reason': 'other', 'details': 'Je le redis une deuxième fois.'}); p.ok('second signalement ouvert identique : 400', c == 400 and 'déjà signalé' in str(d.get('msg')), (c, d))
    c, d = p.call('POST', '/reports', mariam, {'target_user_id': uid['mariam'], 'job_id': J2, 'reason': 'other', 'details': 'Je me signale moi-même.'}); p.ok('se signaler soi-même : 400', c == 400, (c, d))
    c, d = p.call('POST', '/reports', koffi, {'target_user_id': uid['awa'], 'job_id': J2, 'reason': 'unpaid', 'details': 'Je n\'ai rien partagé avec elle sur ce bara.'}); p.ok('signaler une personne sans bara partagé : 400', c == 400, (c, d))
    c, d = p.call('POST', '/reports', mariam, {'target_user_id': uid['awa'], 'reason': 'unpaid', 'details': 'Sans préciser le bara concerné.'}); p.ok('signaler une personne sans bara : 400', c == 400, (c, d))
    c, d = p.call('POST', '/reports', koffi, {'job_id': J3, 'reason': 'fake_job', 'details': 'L\'annonce ne correspond pas au travail.'}); rep2 = d if c == 200 else {}
    p.ok('tout membre peut signaler un bara', c == 200 and d.get('job_id') == J3 and d.get('target_user_id') is None, (c, d))
    c, d = p.call('POST', '/reports', awa, {'job_id': J3, 'reason': 'other', 'details': 'Je signale mon propre bara.'}); p.ok('signaler son propre bara : 400', c == 400, (c, d))
    c, d = p.call('POST', '/reports', koffi, {'reason': 'other', 'details': 'Ni bara ni personne visée.'}); p.ok('signalement sans cible refusé', c in INVALIDE, (c, d))
    c, d = p.call('POST', '/reports', awa, {'target_user_id': uid['aya'], 'job_id': J2, 'reason': 'no_show', 'details': 'Écartée car injoignable avant le bara.'}); p.ok('la donneuse signale une goomboiste écartée de son bara', c == 200, (c, d))
    c, d = p.call('GET', '/backoffice/reports?status=open', adm); p.ok('back-office : 6 signalements à traiter', c == 200 and d.get('total') == 6, d)
    c, d = p.call('GET', f"/backoffice/reports/{rep.get('id')}", adm); p.ok('fiche du signalement : auteur, personne et bara visés', c == 200 and d.get('reporter', {}).get('full_name') == 'Mariam Traoré' and d.get('target_user', {}).get('full_name') == 'Awa Koné' and d['target_user'].get('is_active') is True and d.get('job', {}).get('id') == J2 and d['job'].get('status') == 'cancelled', d)
    c, d = p.call('GET', f"/backoffice/reports/{rep.get('id')}", mariam); p.ok('fiche du signalement : membre refusé', c in (401, 403), (c, d))
    c, d = p.call('POST', f"/backoffice/reports/{rep.get('id')}/resolve", mariam, {'status': 'resolved', 'admin_note': 'Je me fais justice.'}); p.ok('traiter un signalement : membre refusé', c in (401, 403), (c, d))
    c, d = p.call('POST', f"/backoffice/reports/{rep.get('id')}/resolve", adm, {'status': 'resolved', 'admin_note': 'ok'}); p.ok('traiter sans note suffisante refusé', c in INVALIDE, (c, d))
    c, d = p.call('POST', f"/backoffice/reports/{rep.get('id')}/resolve", adm, {'status': 'open', 'admin_note': 'On le laisse ouvert.'}); p.ok('traiter : statut « open » refusé', c in INVALIDE, (c, d))
    c, d = p.call('POST', f"/backoffice/reports/{rep.get('id')}/resolve", adm, {'status': 'resolved', 'admin_note': 'Donneuse contactée, rappel des règles.'}); p.ok('signalement marqué traité, avec note et date', c == 200 and d.get('status') == 'resolved' and d.get('admin_note') == 'Donneuse contactée, rappel des règles.' and d.get('resolved_at'), (c, d))
    c, d = p.call('POST', f"/backoffice/reports/{rep.get('id')}/resolve", adm, {'status': 'dismissed', 'admin_note': 'Finalement classé.'}); p.ok('signalement déjà traité : 400', c == 400, (c, d))
    c, d = p.call('POST', f"/backoffice/reports/{rep2.get('id')}/resolve", adm, {'status': 'dismissed', 'admin_note': 'Annonce vérifiée, rien à signaler.'}); p.ok('signalement classé sans suite', c == 200 and d.get('status') == 'dismissed', (c, d))
    c, d = p.call('POST', '/reports', mariam, {'target_user_id': uid['awa'], 'job_id': J2, 'reason': 'other', 'details': 'Toujours pas de nouvelles de la donneuse.'}); p.ok('une fois le premier traité, un nouveau signalement est accepté', c == 200, (c, d))
    c, d = p.call('GET', f"/backoffice/users/{uid['awa']}", adm); p.ok('fiche d\'Awa : signalements la visant', c == 200 and d.get('reports_against', 0) >= 3 and len(d.get('reports', [])) == d.get('reports_against'), d)

    # ======================================================================
    # Suspension d'un compte (Fatou : disponible, deux bara ouverts, O2 et O10)
    # ======================================================================
    wf = _ws_ready(p, fatou)
    c, d = p.call('GET', '/jobs?size=1', koffi); avant = d.get('total') if c == 200 else None
    c, d = p.call('POST', f"/backoffice/users/{uid['fatou']}/suspend", koffi, {'reason': 'Je suspends ma concurrente.'}); p.ok('suspendre : membre refusé', c in (401, 403), (c, d))
    c, d = p.call('POST', f"/backoffice/users/{uid['fatou']}/suspend", adm, {'reason': 'non'}); p.ok('suspendre sans motif suffisant refusé', c in INVALIDE, (c, d))
    c, d = p.call('GET', '/backoffice/users?q=Admin', adm); p.ok('l\'administrateur n\'apparaît pas parmi les membres', c == 200 and d.get('total') == 0, d)
    c, me = p.call('GET', '/auth/me', adm); adm_id = me.get('id') if c == 200 else None
    c, d = p.call('POST', f'/backoffice/users/{adm_id}/suspend', adm, {'reason': 'Je me suspends moi-même.'}); p.ok('un administrateur ne se suspend pas', isinstance(adm_id, int) and c in (400, 404), (adm_id, c, d))
    c, d = p.call('GET', f'/backoffice/users/{adm_id}', adm); p.ok('fiche membre d\'un administrateur : 404', isinstance(adm_id, int) and c == 404, (adm_id, c, d))
    c, d = p.call('POST', f"/backoffice/users/{uid['fatou']}/suspend", adm, {'reason': 'Deux absences signalées sur des bara acceptés.'})
    p.ok('Fatou suspendue : motif, plus disponible', c == 200 and d.get('is_active') is False and d.get('suspended_reason') == 'Deux absences signalées sur des bara acceptés.' and d.get('is_available') is False, (c, d))
    p.ok('WebSocket : la suspension ferme la socket ouverte', wf.ready and wf.wait_close(8) is not None, (wf.ready, wf.closed))
    c, d = p.call('POST', f"/backoffice/users/{uid['fatou']}/suspend", adm, {'reason': 'Encore une fois, autre motif.'}); p.ok('suspendre : idempotent', c == 200 and d.get('is_active') is False and d.get('suspended_reason') == 'Deux absences signalées sur des bara acceptés.', (c, d))
    c, d = p.call('GET', '/profile/me', fatou); p.ok('jeton d\'un compte suspendu coupé (401)', c == 401, (c, d))
    c, d = p.call('POST', '/availability/activate', fatou, {'latitude': 5.39, 'longitude': -3.99}); p.ok('compte suspendu : plus aucune action', c in (401, 403), (c, d))
    wx = WS(p.root); wx.send({'type': 'auth', 'token': fatou}); p.ok('WebSocket : jeton d\'un compte suspendu → 4401', wx.wait_close(8) == 4401, wx.closed); wx.close()
    c, d = _login_ip(p, '2250700000006', '203.0.113.7'); p.ok('compte suspendu : connexion refusée', c != 200, (c, d))
    c, d = p.call('GET', f"/profiles/{uid['fatou']}", koffi); p.ok('profil d\'un compte suspendu : 404', c == 404, (c, d))
    c, d = p.call('GET', f'/availability/nearby?lat={ANGRE[0]}&lng={ANGRE[1]}&radius_km=5', awa); p.ok('suspension : disponibilité terminée, position effacée (5 au lieu de 6)', c == 200 and d.get('count') == 5, d)
    for nom, j in (('O2', o2), ('O10', o10)):
        c, d = p.call('GET', f"/jobs/{j.get('id')}", serge); p.ok(f'bara {nom} de la suspendue : masqué (404 pour un tiers)', c == 404, (c, d))
        c, d = p.call('GET', f"/backoffice/jobs/{j.get('id')}", adm); p.ok(f'bara {nom} : motif « Compte suspendu »', c == 200 and d.get('is_hidden') is True and d.get('hidden_reason') == 'Compte suspendu', d)
    c, d = p.call('GET', '/jobs?size=50', koffi); p.ok('bara de la suspendue retirés de l\'exploration', c == 200 and d.get('total') == avant - 2 and all(j['id'] not in (o2.get('id'), o10.get('id')) for j in _items(d)), (avant, d.get('total') if c == 200 else d))
    c, d = p.call('GET', f"/jobs/{o2.get('id')}", mariam); p.ok('bara masqué : toujours visible de qui l\'a accepté', c == 200 and d.get('is_hidden') is True and d.get('my_candidate_status') == 'accepted' and d.get('hidden_reason') is None, d)
    c, st2 = p.call('GET', '/backoffice/stats', adm); p.ok('stats : 2 comptes suspendus, 6 disponibles', c == 200 and st2.get('users_suspended') == 2 and st2.get('available_now') == 6, st2)
    c, d = p.call('GET', '/backoffice/users?suspended=true', adm); p.ok('back-office : 2 membres suspendus', c == 200 and d.get('total') == 2, d)
    c, d = p.call('POST', f"/backoffice/users/{uid['fatou']}/reactivate", koffi); p.ok('réactiver : membre refusé', c in (401, 403), (c, d))
    c, d = p.call('POST', f"/backoffice/users/{uid['fatou']}/reactivate", adm); p.ok('Fatou réactivée : motif effacé', c == 200 and d.get('is_active') is True and d.get('suspended_reason') is None, (c, d))
    c, d = p.call('POST', f"/backoffice/users/{uid['fatou']}/reactivate", adm); p.ok('réactiver : idempotent', c == 200 and d.get('is_active') is True, (c, d))
    c, d = p.call('GET', f"/backoffice/jobs/{o2.get('id')}", adm); p.ok('réactivation : ses bara restent masqués', c == 200 and d.get('is_hidden') is True, d)
    c, d = p.call('GET', '/profile/me', fatou); p.ok('réactivation : l\'ancienne session reste fermée', c == 401, (c, d))
    time.sleep(62)  # délai entre deux codes pour un même numéro
    c, d = _login_ip(p, '2250700000006', '203.0.113.7'); fatou2 = (d or {}).get('access_token') if c == 200 else None
    p.ok('réactivation : la connexion est rétablie', c == 200 and fatou2, (c, d))
    c, d = p.call('GET', '/availability/me', fatou2); p.ok('après suspension : disponibilité « off »', c == 200 and d.get('status') == 'off', (c, d))
    p.ok('notification « Compte suspendu » reçue', len(_notifs(p, fatou2, kind='account_suspended')) == 1, _notifs(p, fatou2, kind='account_suspended'))
    c, d = p.call('GET', f"/jobs/{o2.get('id')}", fatou2); p.ok('la donneuse voit toujours son bara masqué, avec le motif', c == 200 and d.get('is_hidden') is True and d.get('hidden_reason') == 'Compte suspendu', d)
    c, d = _login_ip(p, '2250700000012', '203.0.113.8'); p.ok('compte suspendu du jeu de démonstration (Brice) : connexion refusée', c != 200, (c, d))

    # ======================================================================
    # Inscription : numéro WhatsApp + nom, rien d'autre
    # ======================================================================
    c, d = _login_ip(p, '2250799000042', '203.0.113.9'); neuf = (d or {}).get('access_token') if c == 200 else None
    p.ok('nouveau numéro : compte créé à la première connexion', c == 200 and neuf and d.get('needs_profile') is True, (c, d))
    c, d = p.call('PATCH', '/auth/me', neuf, {'full_name': 'Kader'}); p.ok('nom ou pseudo enregistré', c == 200, (c, d))
    c, d = p.call('GET', '/profile/me', neuf); p.ok('profil créé à la première lecture : « Nouveau », aucun bara', c == 200 and d.get('full_name') == 'Kader' and d.get('rating_avg') is None and d.get('rating_count') == 0 and d.get('jobs_done') == 0 and d.get('jobs_published') == 0 and d.get('skills') == [], d)
    c, d = p.call('GET', f'/jobs/{J3}', neuf); p.ok('nouveau membre : voit les bara, jamais le lieu exact', c == 200 and d.get('location') is None, d)
    c, d = p.call('GET', '/backoffice/stats', neuf); p.ok('nouveau membre refusé au back-office', c in (401, 403), (c, d))
    c, st3 = p.call('GET', '/backoffice/stats', adm); st3 = st3 if c == 200 else {}
    p.ok('stats finales : 12 membres, 40 bara, 11 terminés, 24 avis, 5 annulés', st3.get('users_total') == 12 and st3.get('jobs_total') == 40 and st3.get('jobs_completed') == 11 and st3.get('reviews_total') == 24 and st3.get('jobs_cancelled') == 5, st3)
    p.ok('stats finales : signalements ouverts et taux bornés', st3.get('reports_open') == 5 and 0 <= st3.get('completion_rate_percent', -1) <= 100 and 0 <= st3.get('fill_rate_percent', -1) <= 100, st3)

    # --- déconnexion
    c, d = p.call('POST', '/auth/logout', aya); c2, d2 = p.call('GET', '/profile/me', aya); p.ok('déconnexion : le jeton ne sert plus', c == 200 and c2 == 401, (c, d, c2))
    for w in (wa, wk, wm, wf):
        w.close()
