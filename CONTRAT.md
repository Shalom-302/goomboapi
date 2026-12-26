# Contrat de GOOMBO

Source de vérité partagée par le backend, le mobile et le web. Écrit AVANT le code,
à partir de `CAHIER_DES_CHARGES.md`. Qui s'en écarte le corrige ici d'abord.

**Ce contrat couvre tout le cycle d'un bara**, comme une course de VTC : un goombosend choisit
un type de bara dans la liste (ou l'écrit), les goomboistes proches le voient, le premier qui
accepte est pris et vient au plus vite, les deux se parlent en direct, le goombosend démarre le
bara (« en cours »), peut l'annuler à tout moment, le termine, puis chacun note l'autre et dit ce
qui n'a pas marché. S'y ajoutent les signalements et le back-office de gestion.
Reste pour plus tard : litiges arbitrés, code de démarrage, journal des actions administratives,
préférences de notification, suppression de compte, abonnements.

## 1. Produit

- Promesse : Les petits bara sont ici. Publier un petit travail physique, ponctuel et rémunéré,
  et trouver des personnes disponibles à proximité.
- Utilisateurs visés : particuliers d'Abidjan. **Compte unique, double usage** : la même personne
  est « donneur de bara » quand elle publie et « goomboiste » quand elle accepte un bara.
- Vocabulaire de l'interface : « bara » (la mission), « goomboiste » (celui qui fait le travail),
  « donneur de bara » (celui qui publie), « Je suis disponible », « J'accepte ce bara ». Dans le back-office, les donneurs sont les
  « goombosends ».
- Règles d'or (tenues par le serveur, pas seulement par l'interface) :
  1. **Aucune position GPS exacte ne sort du serveur**, sauf le lieu de travail vers le donneur
     lui-même et vers les goomboistes qui ont pris le bara. Partout ailleurs : distance arrondie
     et position « floutée » (§4, Confidentialité).
  2. **La position d'un goomboiste n'existe que pendant sa disponibilité** : elle est effacée
     quand la session se termine (désactivation ou expiration).
  3. **100 % gratuit** : aucun prix, abonnement, commission ni paiement dans l'application.
     Le montant d'un bara est une information ; l'argent passe de la main à la main.
  4. **Premier arrivé, premier pris**, comme pour une course de VTC : le bara est proposé aux
     goomboistes proches, les premiers qui acceptent occupent les places, et c'est terminé. Le
     donneur ne trie pas de candidatures ; il peut seulement écarter quelqu'un, ce qui rouvre la place.
- Hors périmètre de cette version, prévu ensuite : code de démarrage à quatre chiffres, statut
  « en litige » arbitré par l'administration, journal des actions administratives, préférences de
  notification, suppression de compte. Abonnement des deux côtés : pas avant plusieurs mois et
  10 000 utilisateurs ; rien n'est payant et rien ne le prépare dans le code.
- Hors périmètre du MVP (cahier §16) : portefeuille, paiement intégré, abonnements, suivi GPS
  permanent, appels, offres d'emploi classiques, prestations numériques, matching par IA,
  fidélité. Push Firebase : remplacé par des notifications dans l'application (§11).

## 2. Rôles

| Rôle (valeur d'API) | Libellé | Peut faire |
|---|---|---|
| `user` | Membre | tout le parcours : profil, disponibilité, publier, accepter un bara, écrire, signaler |
| `admin` | Administrateur | le back-office. **Ne publie pas, n'accepte pas de bara, n'active pas de disponibilité** (403 « Les comptes administrateurs n'utilisent pas cette fonction. ») |

Aucun rôle métier à ajouter. « Le donneur » d'un bara est son `owner_id` : toujours comparer
l'identifiant, jamais un rôle.

## 3. Énumérations

Valeurs d'API en minuscules sans accent ; libellés français côté mobile et web.

| Nom | Valeurs d'API → libellés |
|---|---|
| `JobStatus` | `broadcasting` Diffusion en cours, `open` Ouvert, `assigned` Complet, `in_progress` En cours, `completed` Terminé, `cancelled` Annulé, `expired` Expiré ; réservées (présentes dans l'énumération, jamais produites) : `draft` Brouillon, `published` Publié, `disputed` En litige |
| `ReviewIssue` | sur un goomboiste : `late` En retard, `no_show` N'est pas venu, `poor_work` Travail mal fait, `left_early` Parti avant la fin, `rude` Comportement déplacé ; sur un goombosend : `unpaid` N'a pas payé, `paid_less` A payé moins que prévu, `job_differs` Travail différent de l'annonce, `unsafe` Conditions dangereuses, `rude` Comportement déplacé |
| `PayUnit` | `forfait` pour la mission, `heure` par heure, `jour` par jour |
| `CandidateStatus` | `accepted` Pris, `rejected` Écarté par le donneur, `withdrawn` Désisté ; réservée, jamais produite : `pending` En attente |
| `ReportReason` | `no_show` Ne s'est pas présenté, `unpaid` N'a pas payé, `fake_job` Annonce fausse ou trompeuse, `inappropriate` Comportement déplacé, `unsafe` Travail dangereux ou illégal, `other` Autre |
| `ReportStatus` | `open` À traiter, `resolved` Traité, `dismissed` Classé sans suite |
| `AvailabilityStatus` | `active` Disponible, `expired` Expirée, `deactivated` Désactivée |
| `NotificationKind` | `job_nearby` Nouveau bara près de vous, `candidate_received` Un goomboiste a accepté votre bara, `candidate_accepted` Ce bara est pour vous, `candidate_rejected` Le donneur vous a écarté, `candidate_withdrawn` Un goomboiste s'est désisté, `job_full` Votre bara est complet, `account_suspended` Compte suspendu, `job_started` Le bara commence, `job_completed` Bara terminé : donnez votre avis, `review_received` Vous avez reçu un avis, `job_updated` Bara modifié, `job_cancelled` Bara annulé, `job_expired` Bara expiré, `job_hidden` Bara masqué par la modération, `availability_expiring` Disponibilité bientôt terminée, `availability_expired` Disponibilité terminée, `message_new` Nouveau message |
| `Commune` | `abobo` Abobo, `adjame` Adjamé, `anyama` Anyama, `attecoube` Attécoubé, `bingerville` Bingerville, `cocody` Cocody, `koumassi` Koumassi, `marcory` Marcory, `plateau` Plateau, `port_bouet` Port-Bouët, `songon` Songon, `treichville` Treichville, `yopougon` Yopougon |
| `JobSort` | `recent` Plus récents, `soonest` Bientôt, `pay_desc` Mieux payés |

Centres des communes (servis par `GET /communes`, repris tels quels dans le mock mobile) :
abobo 5.4160,-4.0160 · adjame 5.3650,-4.0230 · anyama 5.4940,-4.0520 · attecoube 5.3360,-4.0410 ·
bingerville 5.3550,-3.8850 · cocody 5.3600,-3.9670 · koumassi 5.2970,-3.9480 · marcory 5.3030,-3.9830 ·
plateau 5.3230,-4.0180 · port_bouet 5.2560,-3.9260 · songon 5.3170,-4.2560 · treichville 5.2950,-4.0080 ·
yopougon 5.3390,-4.0850.

« Candidatures ouvertes » est une notion calculée, utilisée partout ci-dessous :
`status ∈ {broadcasting, open}` ET `scheduled_at > maintenant` ET `is_hidden = false`.

## 4. Entités

Identifiants entiers. Dates ISO 8601 avec fuseau. Montants : entiers FCFA.

**User** (hérité, ne pas modifier la table) : `full_name` est le **nom d'affichage**, un nom ou un
simple pseudo (2..40, obligatoire ; l'étape héritée s'intitule « Votre nom ou pseudo »). Inscription =
numéro WhatsApp + ce nom, rien d'autre : ni e-mail, ni mot de passe, ni pièce d'identité. `phone` n'est jamais servi à un autre utilisateur.

**UserProfile** (1-1 avec User, créé à la première lecture) : `user_id` unique, `photo_key` str?,
`commune` Commune?, `quartier` str? (≤ 80), `bio` str? (≤ 500), `suspended_reason` str? (≤ 300),
`suspended_at`? (posés à la suspension, effacés à la réactivation).

**Skill** : `name` (2..60, unique sans casse), `is_active` bool (défaut vrai), `sort_order` int.
**UserSkill** : association (`user_id`, `skill_id`) unique. 8 compétences au plus par utilisateur.

**JobCategory** : `name` (2..60, unique), `slug` (unique, dérivé du nom, immuable), `is_active`, `sort_order`.
**JobType** (le catalogue des petits bara) : `category_id`, `name` (3..80, unique dans sa catégorie),
`is_active`, `sort_order`. C'est la liste dans laquelle le goombosend choisit ; il peut aussi écrire
son propre intitulé. Le catalogue est une donnée de référence, pas une donnée de démonstration :
il est chargé par `seed.py`, par `cli.py vitrine` ET par `cli.py referentiel` (catégories, types,
compétences seulement ; idempotent ; à lancer en production).


**AvailabilitySession** : `user_id`, `status` AvailabilityStatus, `started_at`, `expires_at`,
`ended_at`?, `latitude` float?, `longitude` float?, `position_at` datetime?, `warned` bool.
- Une seule session `active` par utilisateur. Activer quand une session est active = la
  **renouveler** (même ligne : nouvelle position, `expires_at = maintenant + 2 h`, `warned = false`).
- « Disponible » est calculé : `status = active` ET `expires_at > maintenant`. Jamais le statut seul.
- À la fin (désactivation ou expiration) : `ended_at` posé, `latitude`/`longitude`/`position_at`
  remis à NULL (règle d'or 2). Tient lieu de l'entité `WorkerLocation` du cahier.

**Job** (le bara) : `owner_id`, `category_id`, `job_type_id`? (si choisi dans le catalogue ; `title` vaut alors le nom du type, sauf si le goombosend le réécrit), `required_skill_id`?, `title` (5..80), `started_at`?, `completed_at`?,
`description` (10..1000), `pay_amount` int (100..1 000 000), `pay_unit` PayUnit,
`duration_minutes` int (15..1440), `workers_needed` int (1..20), `scheduled_at` datetime
(dans le futur à la création, au plus 60 jours), `commune` Commune, `quartier` str (2..80),
`address` str? (≤ 200, privé), `latitude` float, `longitude` float (lieu exact, privé),
`photos` liste de clés (0..4), `status` JobStatus, `cancel_reason` str?, `cancelled_at`?,
`is_hidden` bool, `hidden_reason` str?, `accepted_count` int, `candidates_count` int
(égal à `accepted_count` ; gardé pour la passe 2), `diffusion_circle` int (0 avant le premier cercle),
`diffusion_radius_km` int, `next_diffusion_at` datetime?.
- `places_left = workers_needed - accepted_count`, jamais négatif.
- Créneau d'un bara : `[scheduled_at, scheduled_at + duration_minutes]`. Deux bara « se
  chevauchent » si leurs créneaux se coupent.
- Transitions : création → `broadcasting` ; fin des cercles → `open` ; dernière place
  pourvue → `assigned` ; désistement ou mise à l'écart sur un bara `assigned` → `open` ;
  `broadcasting`/`open`/`assigned` → `cancelled` (donneur) ; `broadcasting`/`open` dont
  `scheduled_at` est passée → `expired`.
  `open`/`assigned` avec au moins une personne prise → `in_progress` (le goombosend démarre : les
  places restantes sont fermées, `workers_needed` n'est pas modifié) ; `in_progress` → `completed`
  (le goombosend termine, ou automatiquement `GOOMBO_AUTOCOMPLETE_HOURS` après la fin du créneau) ;
  `in_progress` → `cancelled` (goombosend) ; `assigned` jamais démarré, `GOOMBO_AUTOCOMPLETE_HOURS`
  après la fin du créneau → `expired`. Aucune autre transition.

**JobCandidate** : `job_id`, `user_id`, `status` CandidateStatus, `distance_m` int?
(distance au lieu de travail au moment de la candidature), `decided_at`?. Unique (`job_id`, `user_id`).
Accepter un bara crée directement une ligne `accepted` (ou la repasse `accepted` après un
désistement). Tient lieu de l'entité `JobAssignment` du cahier (créée en passe 2).

**JobBroadcast** (journal de diffusion) : `job_id`, `user_id`, `circle` int, `distance_m` int.
Unique (`job_id`, `user_id`) : personne n'est notifié deux fois du même bara.

**Notification** : `user_id`, `kind` NotificationKind, `title` (≤ 120), `body` (≤ 300), `job_id`?, `conversation_id`?,
`is_read` bool, `read_at`?. Créée uniquement par `notification_service.notify(...)` (un seul
point d'entrée : le push s'y branchera plus tard).

**Conversation** : `job_id`, `worker_id` (le goomboiste) ; le donneur est `job.owner_id`. Unique
(`job_id`, `worker_id`). `last_message_at`?, `owner_unread` int, `worker_unread` int.
- Existe seulement entre le donneur d'un bara et un goomboiste qui l'a accepté : il faut une
  ligne JobCandidate `accepted` pour l'ouvrir. Créée à la première ouverture.
- `can_write` (calculé) : candidature `accepted` ET bara `broadcasting`, `open` ou
  `assigned`. Sinon la conversation reste lisible, plus personne n'écrit.
- Visible des deux parties seulement (403 pour tout autre, administrateur compris en passe 1).

**Message** : `conversation_id`, `sender_id`, `body` (1..1000, texte seul). Jamais modifié ni supprimé.

**Review** (avis) : `job_id`, `author_id`, `target_id`, `rating` int (1..5), `issues` liste de
ReviewIssue (0..5, vide = « tout s'est bien passé »), `comment` str? (≤ 500).
Unique (`job_id`, `author_id`, `target_id`). Jamais modifié.
- Seulement sur un bara `completed`, ou `cancelled` après avoir été démarré (`started_at` posé).
- Seulement entre participants : le goombosend note chaque goomboiste `accepted` ; chaque
  goomboiste `accepted` note le goombosend. Les `issues` doivent appartenir à la famille de la
  personne notée (§3), sinon 400.
- Si `rating ≤ 3`, au moins une `issue` ou un `comment` est obligatoire (« Dites-nous ce qui n'a
  pas marché. »).
- Réputation, calculée à la lecture (ou dénormalisée et recalculée à chaque avis) : `rating_avg`
  (une décimale, null sans avis), `rating_count`, `jobs_done` (bara `completed` où la personne
  était `accepted`). Un profil sans avis s'affiche « Nouveau », jamais « 0 ».
**Report** (signalement) : `reporter_id`, `target_user_id`?, `job_id`?, `reason` ReportReason,
`details` (10..1000), `status` ReportStatus (défaut `open`), `admin_note` str? (≤ 1000),
`resolved_at`?, `resolved_by`?.
- Au moins l'un de `target_user_id` / `job_id`. On ne se signale pas soi-même.
- Signaler un bara : tout membre. Signaler une personne : seulement si l'on a partagé un bara
  avec elle (donneur ↔ goomboiste `accepted`, `rejected` ou `withdrawn` de ce bara) ; `job_id`
  est alors obligatoire.
- Un seul signalement `open` par (auteur, personne visée, bara) : le second → 400 « Vous avez
  déjà signalé ceci, notre équipe s'en occupe. »

**Suspension d'un compte** (`User.status = false`, hérité : la connexion est alors refusée) :
sa disponibilité est terminée et sa position effacée, ses bara `broadcasting`/`open` sont
masqués (`hidden_reason` « Compte suspendu »), ses sessions sont fermées. La réactivation
rétablit seulement la connexion (ses bara restent masqués jusqu'à décision de l'administrateur).


**DiffusionSetting** (une seule ligne, créée à la première lecture avec les défauts du §10) :
`first_circle_size` int (1..50), `initial_radius_km` int (1..50), `circle_delay_seconds` int
(5..86400), `radius_steps_km` liste d'entiers strictement croissants, tous > `initial_radius_km`,
0 à 4 valeurs, 100 au plus.

### Confidentialité des positions (une seule implémentation, `geo_service`)

- Distance : haversine en mètres. Pré-filtre SQL par boîte englobante sur `latitude`/`longitude`
  (colonnes indexées), puis calcul exact. Pas de PostGIS.
- `distance_m` servi : **arrondi à la centaine de mètres** (minimum 100).
- Pour qui n'a pas droit au lieu exact (tout le monde sauf le donneur et les goomboistes `accepted`),
  la distance ET le filtre de rayon (`/jobs/nearby`, `/jobs`, `/jobs/{id}`) partent du **point flouté**,
  jamais du point exact : plusieurs lectures ne permettent pas de retrouver le lieu. Le moteur de
  diffusion (interne) et la distance enregistrée à l'acceptation utilisent le point exact.
- Position floutée d'un bara (`approx_latitude`, `approx_longitude`) : coordonnées ramenées au
  centre de la maille de 0,005° (≈ 550 m) qui les contient. Déterministe : même bara, même point.
- Zones de disponibilité : maille de 0,01° (≈ 1,1 km), un compte par maille, aucun identifiant.
- `location` exact (`address`, `latitude`, `longitude`) dans le détail d'un bara : seulement pour
  le donneur et pour un candidat `accepted`. `null` pour tous les autres, administrateur compris.

### Moteur de diffusion (`diffusion_service`)

Un goomboiste est **admissible** pour un bara s'il est disponible (défini plus haut), que son
compte est actif, qu'il n'est ni le donneur ni administrateur, qu'il n'a pas déjà une ligne
`JobBroadcast` ni une candidature pour ce bara, qu'il n'est `accepted` sur aucun bara dont le
créneau chevauche celui-ci, qu'il possède `required_skill_id` si le bara en exige une, et qu'il
se trouve dans le rayon courant.

1. **Cercle 1**, dans la transaction de publication : les `first_circle_size` admissibles les
   plus proches dans `initial_radius_km`. `diffusion_circle = 1`,
   `next_diffusion_at = maintenant + circle_delay_seconds`.
2. **Cercle 2**, à l'échéance : tous les autres admissibles dans `initial_radius_km`.
3. **Cercles suivants**, un par valeur de `radius_steps_km` : tous les admissibles dans ce rayon.
4. Après le dernier cercle : `status = open`, `next_diffusion_at = NULL`.
5. Arrêt immédiat (plus aucun cercle) dès que le bara n'est plus `broadcasting`.

Chaque personne retenue reçoit une ligne `JobBroadcast` et une notification `job_nearby`
(« Nouveau bara à 800 m : Décharger un camion — 5 000 FCFA »). Un cercle vide avance quand même.
Quand une place se libère (désistement ou mise à l'écart) sur un bara aux candidatures ouvertes, il
est aussitôt reproposé, sur son rayon courant, aux admissibles qui ne l'ont pas encore reçu (même
numéro de cercle ; ni le statut ni l'échéance ne changent).
Avancer d'un cercle verrouille la ligne du bara (`SELECT … FOR UPDATE`) : deux exécutions
simultanées ne notifient personne deux fois.

### Tâches périodiques (`backend/app/client/tasks.py`)

| Nom | Période | Fait |
|---|---|---|
| `diffusion_tick` | 30 s | avance d'un cercle chaque bara `broadcasting` dont `next_diffusion_at` est passée |
| `availability_tick` | 60 s | sessions `active` échues → `expired`, position effacée, notification `availability_expired` ; sessions qui expirent dans moins de `GOOMBO_AVAILABILITY_WARN_MINUTES` et `warned = false` → notification `availability_expiring`, `warned = true` |
| `job_expiry_tick` | 60 s | bara `broadcasting`/`open` dont `scheduled_at` est passée → `expired`, notification `job_expired` au donneur ; bara `in_progress` dont le créneau est fini depuis `GOOMBO_AUTOCOMPLETE_HOURS` → `completed` (+ `job_completed` à tous) ; bara `assigned` jamais démarré, même délai → `expired` |

### Temps réel (`realtime`, socle hérité : `backend/utils/realtime.py`)

Une seule connexion WebSocket par appareil : `GET /api/v1/ws` (déjà écrite, ne pas la refaire).
Elle ne sert qu'à **pousser** : toute écriture passe par les routes REST ci-dessous.
Protocole (JSON) : le client envoie `{"type":"auth","token":"<jeton d'accès>"}` dans les 10 s,
reçoit `{"type":"ready"}`, puis des `{"type":"event","event":"<nom>","data":{…}}`.
`{"type":"ping"}` → `{"type":"pong"}`. Jeton invalide ou expiré → fermeture avec le code 4401.
Le service appelle `await realtime.publish(user_id, event, data)` APRÈS la validation de la transaction.

| Événement | Destinataire | `data` |
|---|---|---|
| `notification_new` | le destinataire de toute notification (émis par `notification_service.notify`) | `{notification: Notification, unread_count}` |
| `message_new` | l'autre partie de la conversation (et les autres appareils de l'auteur) | `{conversation_id, message: Message}` |
| `conversation_read` | l'autre partie | `{conversation_id}` |

## 5. API client (`/api/v1`)

Tout exige une session (`DependsJwtAuth`), sauf `GET /categories` et `GET /communes` (publiques).
Listes paginées : paramètres `page` (1) et `size` (20, max 50), réponse héritée
`{items, total, page, size, total_pages}`. Limitation de débit sur toutes les écritures.

| Méthode | Chemin | Corps / paramètres | Réponse (`data`) | Règles |
|---|---|---|---|---|
| GET | `/categories` | | [Category] | actives, par `sort_order` puis nom |
| GET | `/job-types` | `category_id`?, `q`? | [JobType] | **publique** ; actifs, par catégorie puis `sort_order` ; `q` filtre sur le nom (sans casse ni accent) ; tout le catalogue en un appel (quelques centaines de lignes) |
| GET | `/skills` | | [Skill] | actives |
| GET | `/communes` | | [CommuneRef] | les 13, ordre alphabétique |
| GET | `/profile/me` | | MyProfile | crée le profil s'il manque |
| PUT | `/profile/me` | `full_name`, `commune`?, `quartier`?, `bio`?, `skill_ids` [int] | MyProfile | remplace la liste des compétences ; ≤ 8 ; compétence inconnue ou inactive → 400 |
| POST | `/profile/me/photo` | multipart `file` (jpeg, png, webp ; ≤ 5 Mo) | MyProfile | remplace la photo |
| GET | `/profiles/{user_id}` | | PublicProfile | tout membre connecté ; jamais de téléphone ; compte inactif → 404 |
| GET | `/availability/me` | | Availability | `status = off` s'il n'y a pas de session disponible |
| POST | `/availability/activate` | `latitude`, `longitude` (obligatoires) | Availability | crée ou renouvelle ; admin → 403 |
| POST | `/availability/deactivate` | | Availability | idempotent ; efface la position |
| GET | `/availability/nearby` | `lat`, `lng`, `radius_km` (1..50, défaut 5) | AvailabilityZones | goomboistes disponibles autour d'un point, par mailles ; l'appelant n'est pas compté |
| GET | `/jobs/nearby` | `lat`, `lng` (obligatoires), `radius_km` (1..50, défaut 5), `category_id`? | [JobSummary] | candidatures ouvertes, dans le rayon, par distance croissante, 100 au plus ; `distance_m` renseigné |
| GET | `/jobs` | `q`?, `category_id`?, `commune`?, `pay_min`?, `sort` JobSort (défaut `recent`), `lat`?, `lng`?, page | Paged[JobSummary] | candidatures ouvertes ; `q` cherche dans titre et description ; `distance_m` si `lat`/`lng` fournis |
| GET | `/jobs/mine` | `status`?, page | Paged[JobSummary] | les bara que j'ai publiés, tous statuts, récents d'abord |
| POST | `/jobs/photos` | multipart `file` (jpeg, png, webp ; ≤ 5 Mo) | `{key, url}` | la clé n'est utilisable que par celui qui l'a téléversée |
| POST | `/jobs` | champs de Job (§4) : `title`, `job_type_id`?, `category_id`, `description`, `pay_amount`, `pay_unit`, `duration_minutes`, `workers_needed`, `scheduled_at`, `commune`, `quartier`, `address`?, `latitude`, `longitude`, `required_skill_id`?, `photos`? | JobDetail | catégorie inactive → 400 ; lance le cercle 1 ; admin → 403 |
| GET | `/jobs/{id}` | `lat`?, `lng`? | JobDetail | bara masqué : visible du donneur et de ses candidats seulement, 404 pour les autres |
| PATCH | `/jobs/{id}` | champs de création, tous facultatifs | JobDetail | donneur seulement ; statut `broadcasting`/`open` sinon 400 « Ce bara ne peut plus être modifié. » ; si `accepted_count > 0`, modifier `pay_amount`, `pay_unit`, `scheduled_at`, `duration_minutes`, `latitude`, `longitude` → 400 « Des personnes ont déjà pris ce bara : annulez et republiez pour changer ces informations. » ; `workers_needed ≥ accepted_count` ; notifie `job_updated` aux goomboistes `accepted` |
| POST | `/jobs/{id}/cancel` | `reason` (5..300) | JobDetail | donneur seulement ; depuis `broadcasting`/`open`/`assigned`/`in_progress` ; déjà annulé → renvoie le bara (idempotent) ; notifie `job_cancelled` aux goomboistes `accepted` |
| POST | `/jobs/{id}/start` | | JobDetail | donneur seulement ; `open` ou `assigned` avec `accepted_count ≥ 1`, sinon 400 « Personne n'a encore pris ce bara. » ; déjà `in_progress` → idempotent ; pose `started_at` ; notifie `job_started` aux goomboistes `accepted` |
| POST | `/jobs/{id}/complete` | | JobDetail | donneur seulement ; `in_progress` sinon 400 ; déjà `completed` → idempotent ; pose `completed_at` ; notifie `job_completed` au goombosend et aux goomboistes `accepted` |
| POST | `/jobs/{id}/reviews` | `target_id`, `rating`, `issues`? , `comment`? | Review | règles de l'entité Review ; déjà noté → 400 « Vous avez déjà donné votre avis. » ; notifie `review_received` |
| GET | `/reviews/pending` | | [PendingReview] | les avis que je dois encore donner (bara terminés depuis moins de 30 jours) |
| GET | `/profiles/{user_id}/reviews` | page | Paged[Review] | avis reçus, récents d'abord |
| POST | `/jobs/{id}/apply` | `latitude`?, `longitude`? | Candidate | « J'accepte ce bara » : **pris immédiatement** (`accepted`) s'il reste une place. Refus (400, message français) : son propre bara, admin (403), candidatures fermées (dont bara déjà démarré), plus de place (« Trop tard, ce bara vient d'être pris. »), déjà `rejected` (« Le donneur ne vous a pas retenu pour ce bara. »), déjà `accepted` sur un bara qui chevauche (« Vous avez déjà un bara sur ce créneau. »). Déjà `accepted` → renvoie la ligne (idempotent). `withdrawn` → repasse `accepted`. `distance_m` : depuis la position de sa session active, sinon celle du corps, sinon null. Dernière place → bara `assigned` + notification `job_full` au donneur. Notifie `candidate_received` au donneur et `candidate_accepted` au goomboiste. Verrouille la ligne du bara (`SELECT … FOR UPDATE`) : deux acceptations simultanées ne dépassent jamais `workers_needed` |
| POST | `/jobs/{id}/withdraw` | | Candidate | « Me désister » : `accepted` → `withdrawn` (déjà désisté → idempotent) ; refusé une fois le bara `in_progress` ou fini (400 « Le bara a commencé : contactez le goombosend ou faites un signalement. ») ; `accepted_count - 1` ; bara `assigned` → `open` ; notifie `candidate_withdrawn` au donneur |
| GET | `/jobs/{id}/candidates` | | [CandidateCard] | l'équipe du bara. Donneur seulement (403 sinon, admin compris) ; `accepted` d'abord, puis `rejected` ; `withdrawn` exclues |
| POST | `/jobs/{id}/release` | `candidate_id` | CandidateCard | « Écarter » : donneur seulement ; `accepted` → `rejected` (déjà `rejected` → idempotent) ; `accepted_count - 1` ; bara `assigned` → `open` (seulement si `scheduled_at` est à venir) ; notifie `candidate_rejected` |
| GET | `/candidates/mine` | `status`?, page | Paged[MyCandidate] | les bara que j'ai acceptés (et ceux dont je me suis désisté ou écarté), récents d'abord |
| POST | `/reports` | `target_user_id`?, `job_id`?, `reason`, `details` | Report | règles de l'entité Report (§4) |
| POST | `/jobs/{id}/conversations` | `user_id`? | ConversationSummary | ouvre ou retrouve la conversation. Goomboiste : sans `user_id`, avec le donneur. Donneur : `user_id` du candidat obligatoire. Sans ligne `accepted` → 400 « Vous pourrez écrire une fois le bara accepté. » (conversation déjà existante → renvoyée quand même) |
| GET | `/conversations` | page | Paged[ConversationSummary] | les miennes (donneur ou goomboiste), dernier message d'abord ; celles sans message exclues |
| GET | `/conversations/unread-count` | | `{count}` | total de mes messages non lus |
| GET | `/conversations/{id}/messages` | `before_id`?, `size` (30, max 50) | [Message] | les deux parties seulement ; du plus récent au plus ancien |
| POST | `/conversations/{id}/messages` | `body` | Message | `can_write` sinon 400 « Cette conversation est terminée. » ; incrémente le compteur non lu de l'autre ; pousse `message_new` ; crée une notification `message_new` seulement quand le compteur de l'autre passe de 0 à 1 |
| POST | `/conversations/{id}/read` | | ConversationSummary | remet mon compteur à 0 ; pousse `conversation_read` ; idempotent |
| GET | `/notifications` | `unread_only`? bool, page | Paged[Notification] | les miennes, récentes d'abord |
| GET | `/notifications/unread-count` | | `{count}` | |
| POST | `/notifications/{id}/read` | | Notification | la mienne sinon 404 ; idempotent |
| POST | `/notifications/read-all` | | `{count}` | |

Déjà fournies par le génome : `/auth/whatsapp/request-otp`, `/auth/whatsapp/verify-otp`,
`/auth/refresh`, `/auth/me`, `PATCH /auth/me`, `/auth/logout`, `/media/...`.
Correspondance avec le cahier §14 : `/auth/register` + `/auth/verify-otp` → les deux routes
WhatsApp héritées ; `/users/me` → `/profile/me`.

### 5 bis. Formes de réponse

Le backend fait foi : s'il doit s'en écarter, il corrige cette section avant de finir.

- **Category** : `id`, `name`, `slug`. **Skill** : `id`, `name`.
- **CommuneRef** : `value`, `label`, `latitude`, `longitude`.
- **JobType** : `id`, `name`, `category_id`.
- **Review** : `id`, `job_id`, `job_title`, `author` (`id`, `full_name`, `photo_url`?), `target_id`, `rating`,
  `issues` [ReviewIssue], `comment`?, `created_time`.
- **PendingReview** : `job` (`id`, `title`, `completed_at`?), `target` (`id`, `full_name`, `photo_url`?),
  `target_is_owner` bool (choisit la famille d'`issues` à proposer).
- **MyProfile** : `id` (user), `full_name`, `phone`, `photo_url` str?, `commune`?, `quartier`?, `bio`?,
  `skills` [Skill], `member_since` (date d'inscription), `jobs_published` int,
  `candidatures_accepted` int, `rating_avg` nombre?, `rating_count` int, `jobs_done` int.
- **PublicProfile** : MyProfile sans `phone`, plus `is_available` bool.
- **Availability** : `status` (`active` ou `off`), `started_at`?, `expires_at`?,
  `remaining_seconds` int (0 si `off`), `duration_minutes` int (réglage, 120), `radius_km` int.
- **AvailabilityZones** : `count` int, `zones` [`{latitude, longitude, count}`] (centres de maille).
- **JobSummary** : `id`, `title`, `category` Category, `pay_amount`, `pay_unit`,
  `duration_minutes`, `workers_needed`, `places_left`, `scheduled_at`, `commune`, `quartier`,
  `approx_latitude`, `approx_longitude`, `distance_m` int?, `status`, `is_hidden`,
  `cover_url` str? (première photo), `candidates_count`, `created_time`, `is_mine` bool,
  `my_candidate_status` CandidateStatus?, `applications_open` bool.
- **JobDetail** = JobSummary + `description`, `photo_urls` [str], `required_skill` Skill?, `job_type` JobType?, `started_at`?, `completed_at`?, `can_start` bool, `can_complete` bool, `can_cancel` bool (pour le donneur, faux sinon), `pending_reviews` [PendingReview] (les miens sur ce bara),
  `owner` OwnerCard (`id`, `full_name`, `photo_url`?, `commune`?, `member_since`, `jobs_published`, `rating_avg`?, `rating_count`),
  `cancel_reason`?, `hidden_reason`?, `location` (`{address, latitude, longitude}` ou null, voir
  Confidentialité), `diffusion` (`{circle, radius_km, notified_count, next_at}` pour le donneur,
  null sinon).
- **Candidate** : `id`, `job_id`, `status`, `distance_m`?, `created_time`, `decided_at`?.
- **Report** : `id`, `reason`, `details`, `status`, `job_id`?, `target_user_id`?, `created_time`.
- **CandidateCard** = Candidate + `user` PublicProfile.
- **MyCandidate** = Candidate + `job` JobSummary.
- **Notification** : `id`, `kind`, `title`, `body`, `job_id`?, `conversation_id`? (pour `message_new`),
  `is_read`, `created_time`.
- **Message** : `id`, `conversation_id`, `sender_id`, `body`, `created_time`, `is_mine`.
- **ConversationSummary** : `id`, `job` (`id`, `title`, `status`), `other` (`id`, `full_name`,
  `photo_url`?), `i_am_owner` bool, `last_message` Message?, `unread_count` int, `can_write` bool.

### 5 ter. Précisions apportées par le backend

Écrites par le backend en fin de construction ; le mobile et le web s'y conforment.

- **URL de médias** : `photo_url`, `cover_url`, `photo_urls` et `url` (réponse de `/jobs/photos`) sont
  des **chemins** (`/api/v1/media/...`) à préfixer par l'origine de l'API.
- **Téléversements** : format refusé ou fichier de plus de 10 Mo → 403 (contrôle hérité du génome) ;
  entre 5 et 10 Mo → 400.
- **`Availability.radius_km`** : le rayon initial de diffusion (`DiffusionSetting.initial_radius_km`).
- **Renouvellement** : activer alors que la session est échue mais pas encore fermée par la tâche
  périodique réutilise la même ligne (pas de notification `availability_expired`).
- **Chevauchement** : seuls comptent les bara `broadcasting`, `open`, `assigned` ou `in_progress`
  (un bara annulé, expiré ou terminé ne bloque plus le créneau).
- **Désistement / mise à l'écart** : un bara `assigned` ne repasse `open` que si `scheduled_at` est
  à venir, dans les deux cas.
- **PATCH `/jobs/{id}`** : ramener `workers_needed` au nombre de places déjà prises (> 0) rend le
  bara `assigned`.
- **`hidden_reason`** dans JobDetail : servi au donneur seulement (null pour les autres).
- **Signalements** : on ne signale pas son propre bara (400). Signaler une personne exige `job_id`,
  et l'un des deux doit être le donneur de ce bara.
- **Messagerie** : lire une conversation (`POST …/read`) marque aussi comme lues ses notifications
  `message_new`. L'auteur reçoit aussi l'événement `message_new` (ses autres appareils).
- **Diffusion** : la tâche périodique ignore les bara masqués ; `diffuse-next` sur un bara masqué ou
  dont la date est passée → 400.
- **Back-office** : `users_total` compte les membres (administrateurs exclus) ; filtre `role` :
  `goomboiste` = au moins une ligne JobCandidate (quel que soit son statut), `jobs_accepted` = lignes
  `accepted`. `/backoffice/users/{id}` d'un administrateur → 404 ; le suspendre → 400.
- **Slug de catégorie** : minuscules sans accent, tout autre caractère supprimé ou remplacé par un
  tiret (« Garde d’enfants » → `garde-denfants`).
- **Jeu de démonstration** : les deux membres supplémentaires sont `2250700000011` Yao Kouadio
  (actif) et `2250700000012` Brice Tanoh (suspendu). Les bara `expired` ont par nature une date passée.

Cycle complet, catalogue et avis :

- **Démarrer** : possible aussi depuis `broadcasting` (pas seulement `open`/`assigned`) dès qu'une
  personne a pris le bara, sinon le goombosend devrait attendre la fin des cercles. Se fier à
  `can_start`. Démarrer arrête la diffusion.
- **Expiration** : un bara `broadcasting`/`open` dont la date est passée n'expire tout de suite que
  si personne ne l'a pris. Si quelqu'un l'a pris, il reste démarrable (même en retard) et n'expire
  que `GOOMBO_AUTOCOMPLETE_HOURS` après la fin du créneau, comme un bara `assigned`. Ses
  candidatures sont fermées dès que la date est passée (`applications_open` faux).
- **Écarter** (`/release`) : refusé une fois le bara `in_progress` ou `completed` (400), comme le
  désistement : l'équipe ne change plus, le désaccord passe par l'avis ou le signalement.
- **Messagerie** : `can_write` reste vrai pendant `in_progress` (on se parle pendant le bara).
- **Type de bara** : `job_type_id` doit être actif et appartenir à `category_id`, sinon 400 (à la
  création comme au PATCH). `GET /job-types` écarte aussi les types d'une catégorie inactive ; `q`
  retient les types dont le nom contient tous les mots saisis.
- **Avis** : auteur qui n'a pas participé au bara → 403 ; les autres refus → 400. Un bara annulé
  après démarrage garde `started_at` : les avis y sont possibles. `pending_reviews` de JobDetail
  n'a pas de limite de 30 jours (seul `/reviews/pending` en a une). `/profiles/{id}/reviews` d'un
  compte inactif → 404.
- **Confidentialité** : pour qui n'a pas droit au lieu exact, `distance_m` et le rayon de
  `/jobs/nearby` se mesurent depuis `approx_latitude`/`approx_longitude`. Le donneur et les
  goomboistes `accepted` gardent la distance exacte.
- **Stats** : `completion_rate_percent` est plafonné à 100. `fill_rate_percent` compte les bara
  `assigned`, `in_progress` et `completed` (un bara démarré avec des places vides y figure aussi).
- **Zones de disponibilité** : une maille est retenue si son CENTRE est dans le rayon ; la position
  exacte d'un goomboiste ne sert ni au filtre ni au compte.
- **Notification `job_nearby`** : la distance annoncée part du point flouté du bara, comme la fiche.
- **Place libérée** : désistement ou mise à l'écart sur un bara aux candidatures ouvertes → nouvelle
  diffusion immédiate sur le rayon courant, aux admissibles non encore notifiés.
- **Goombosend suspendu** : `apply` sur un de ses bara → 400 « Ce bara n'est plus disponible. » ;
  `unhide` de ses bara → 400 tant qu'il est suspendu. `hide` notifie aussi (`job_hidden`) les
  goomboistes `accepted`.
- **`/backoffice/job-types`** : `size` vaut 50 par défaut (maximum 50).
- **Suspension et temps réel** : le backend appelle `realtime.disconnect(user_id)` si le socle
  expose cette méthode ; sinon les sockets ouvertes ne tombent qu'à la reconnexion suivante.
- **Jeu de démonstration** : 36 bara (les 24 d'origine, 2 `in_progress`, 10 `completed`), catalogue
  de 204 types, 21 avis. Bara en cours : « Aider à un déménagement (2 pièces) » (Awa, Ibrahim) et
  « Monter des bâches pour une veillée » (Fatou, Moussa). Avis manquant d'Awa : Moussa Bamba, sur
  « Porter des meubles au 3e étage ». Réputations : Koffi 4,7 (3 avis), Mariam 4,3 (3), Serge 3,0 (2),
  Fatou 5,0 (2), Ibrahim 3,5 (2), Christelle 4,5 (2), Moussa 4,0 (1), Aya « Nouveau » ; Awa 4,8 (6).
  En vitrine, aucun bara ne reste `broadcasting`.

## 6. Back-office (`/api/v1/backoffice`, administrateur seulement)

| Méthode | Chemin | Corps | Réponse | Règles |
|---|---|---|---|---|
| GET | `/backoffice/stats` | | Stats | |
| GET | `/backoffice/users` | `q`? (nom ou téléphone), `suspended`? bool, `role`? (`goomboiste` = a accepté au moins un bara, `goombosend` = a publié au moins un bara), page | Paged[AdminUser] | membres seulement (pas les administrateurs) |
| GET | `/backoffice/users/{id}` | | AdminUserDetail | |
| POST | `/backoffice/users/{id}/suspend` | `reason` (5..300) | AdminUserDetail | effets du §4 ; notifie `account_suspended` ; un administrateur ne se suspend pas ; idempotent |
| POST | `/backoffice/users/{id}/reactivate` | | AdminUserDetail | idempotent |
| GET | `/backoffice/reports` | `status`? (défaut : tous, `open` d'abord), `reason`?, page | Paged[AdminReport] | |
| GET | `/backoffice/reports/{id}` | | AdminReport | |
| POST | `/backoffice/reports/{id}/resolve` | `status` (`resolved` ou `dismissed`), `admin_note` (5..1000) | AdminReport | signalement `open` seulement, sinon 400 |
| GET | `/backoffice/categories` | | [AdminCategory] | toutes, actives ou non |
| POST | `/backoffice/categories` | `name`, `sort_order`? | AdminCategory | nom déjà pris → 400 |
| PATCH | `/backoffice/categories/{id}` | `name`?, `sort_order`?, `is_active`? | AdminCategory | le `slug` ne change pas ; pas de suppression |
| GET | `/backoffice/job-types` | `category_id`?, `q`?, page (taille 50) | Paged[AdminJobType] | tous, actifs ou non |
| POST | `/backoffice/job-types` | `category_id`, `name`, `sort_order`? | AdminJobType | doublon dans la catégorie → 400 |
| PATCH | `/backoffice/job-types/{id}` | `name`?, `category_id`?, `sort_order`?, `is_active`? | AdminJobType | pas de suppression |
| GET | `/backoffice/skills` | | [AdminSkill] | |
| POST | `/backoffice/skills` | `name`, `sort_order`? | AdminSkill | |
| PATCH | `/backoffice/skills/{id}` | `name`?, `sort_order`?, `is_active`? | AdminSkill | |
| GET | `/backoffice/jobs` | `status`?, `hidden`? bool, `q`?, page | Paged[AdminJob] | tous les bara |
| GET | `/backoffice/jobs/{id}` | | AdminJobDetail | sans position exacte ni adresse |
| POST | `/backoffice/jobs/{id}/hide` | `reason` (5..300) | AdminJobDetail | `is_hidden = true` ; notifie `job_hidden` au donneur ; idempotent |
| POST | `/backoffice/jobs/{id}/unhide` | | AdminJobDetail | idempotent |
| POST | `/backoffice/jobs/{id}/diffuse-next` | | AdminJobDetail | force le cercle suivant maintenant ; bara non `broadcasting` → 400 |
| GET | `/backoffice/diffusion-settings` | | DiffusionSetting | |
| PUT | `/backoffice/diffusion-settings` | les quatre champs | DiffusionSetting | bornes du §4 ; s'applique aux prochains cercles |

- **AdminUser** : `id`, `full_name`, `phone`, `photo_url`?, `commune`?, `quartier`?, `is_active`, `rating_avg`?, `rating_count`, `jobs_done`,
  `suspended_reason`?, `is_available`, `jobs_published`, `jobs_accepted`, `reports_against`
  (signalements le visant), `member_since`, `last_login_time`.
- **AdminUserDetail** = AdminUser + `bio`?, `skills` [Skill], `recent_jobs` [AdminJob] (10 derniers
  publiés), `recent_accepted` [AdminJob] (10 derniers acceptés), `reports` [AdminReport] (le visant), `reviews` [Review] (les 20 derniers avis reçus).
  Jamais de position.
- **AdminReport** : `id`, `reason`, `details`, `status`, `reporter` (`id`, `full_name`),
  `target_user` (`id`, `full_name`, `is_active`)?, `job` (`id`, `title`, `status`, `is_hidden`)?,
  `admin_note`?, `resolved_at`?, `created_time`.
- **AdminJobType** : `id`, `name`, `category` Category, `is_active`, `sort_order`, `jobs_count`.
- **Stats** : `users_total`, `users_suspended`, `reports_open`, `available_now`, `jobs_total`, `jobs_open` (broadcasting + open),
  `jobs_in_progress`, `jobs_completed` (**l'indicateur principal du cahier**), `completion_rate_percent` int (terminés / bara non annulés dont la date est passée), `reviews_total`, `rating_avg_global` nombre?,
  `jobs_assigned`, `jobs_cancelled`, `jobs_expired`, `candidates_total`,
  `fill_rate_percent` int (bara pris, c'est-à-dire `assigned`, `in_progress` ou `completed` /
  bara non annulés), `avg_first_candidate_minutes` int? (délai moyen entre la publication et la première acceptation).
- **AdminCategory** / **AdminSkill** : `id`, `name`, `slug` (catégorie seulement), `is_active`,
  `sort_order`, `jobs_count` / `users_count`.
- **AdminJob** : `id`, `title`, `category` Category, `owner` (`id`, `full_name`), `commune`,
  `quartier`, `pay_amount`, `pay_unit`, `workers_needed`, `accepted_count`, `candidates_count`,
  `scheduled_at`, `status`, `is_hidden`, `diffusion_circle`, `created_time`.
- **AdminJobDetail** = AdminJob + `description`, `photo_urls`, `hidden_reason`?, `cancel_reason`?,
  `diffusion` (`{circle, radius_km, next_at, circles: [{circle, notified}]}`).

## 7. Écrans mobiles

Paquets ajoutés (le SDK ne sait pas le faire) : `flutter_map` + `latlong2` (carte OpenStreetMap,
sans clé), `geolocator` (position), `image_picker` (photos), `web_socket_channel` (temps réel). Rien d'autre. Permissions Android :
localisation approximative et précise (premier plan seulement, jamais en arrière-plan).

Position : un seul service `lib/core/location/location_service.dart` (abstrait, implémentation
`geolocator`, jumeau fictif fixé à Angré 5.3960, -3.9905 en mode démonstration). Demandée au
moment du geste, jamais bloquante : sans GPS, l'accueil propose « Voir les bara par commune »
(Explorer filtré) et la disponibilité ne peut pas être activée (message clair).

Temps réel : un seul service `lib/core/realtime/realtime_service.dart` (connexion après la
connexion du compte, message `auth`, reconnexion progressive 1 s → 30 s, flux d'événements ;
jumeau fictif en mode démonstration, qui simule une réponse dans une conversation). URL :
celle de l'API, `http` → `ws`, chemin `/ws`. À la reconnexion et au retour au premier plan,
recharger compteurs et conversation ouverte (le temps réel accélère, il ne remplace pas la lecture).

Esprit « application de VTC » : quand un événement `notification_new` de type `job_nearby` arrive
au premier plan, une carte s'ouvre par-dessus l'écran courant : « Nouveau bara à 800 m », titre,
montant, durée, quartier, **« J'accepte »** / « Voir le détail » / « Plus tard ». Si le bara est pris entre-temps :
« Trop tard, ce bara vient d'être pris. » Côté donneur, `candidate_received` : « Koffi arrive sur votre bara », avec « Lui écrire ».

Carte : tuiles `https://tile.openstreetmap.org/{z}/{x}/{y}.png`, attribution « © OpenStreetMap »
visible, `userAgentPackageName` = `ci.goombo.goombo`. Sans réseau (démonstration), les marqueurs
restent affichés sur fond neutre et la vue liste reste complète.

| Écran | Route | Données (appels) | Actions |
|---|---|---|---|
| M1 Accueil | `/home` | `/availability/me`, `/jobs/nearby`, `/availability/nearby` | carte de disponibilité : bouton « Je suis disponible » ; une fois active : compte à rebours, « Prolonger de 2 h », « Me rendre indisponible ». Bascule Carte / Liste des bara proches, rayon 5 / 10 / 20 km, option « Goomboistes disponibles » (zones sur la carte). Marqueur → fiche M3 |
| M2 Explorer | `/explore` | `/jobs` (paginé), `/categories`, `/communes` | recherche, filtres catégorie, commune, montant minimum, tri |
| M3 Détail d'un bara | `/jobs/:id` | `/jobs/{id}` | montant et unité, durée, date, places restantes, quartier, mini-carte floutée, photos, donneur (→ M10). Goomboiste : **« J'accepte ce bara »** (confirmation en un geste) ; une fois pris : adresse et position exactes, « Écrire au donneur », « Me désister ». « Signaler » (→ M15). Donneur : « Équipe (n / places) », **« Démarrer le bara »** (dès qu'une personne est prise), **« Terminer »** (en cours), « Annuler » possible jusqu'à la fin, comme une course ; après la fin : « Donner mon avis » pour chaque personne. Goomboiste, après la fin : « Noter le goombosend ». « Modifier », « Annuler » (motif), état de la diffusion |
| M4 Publier | `/publish` | `/categories`, `/job-types`, `/skills`, `/communes`, `/jobs/photos`, `POST /jobs` | un seul formulaire court. D'abord « Quel bara ? » : champ de recherche sur le catalogue (suggestions à la frappe, groupées par catégorie) ; choisir un type remplit titre et catégorie ; « Autre : écrire mon bara » laisse saisir un intitulé libre et choisir la catégorie. Puis les champs du §4 ; le lieu se choisit sur M5 ; succès → M3 |
| M5 Choisir le lieu | `/publish/location` | | carte centrée sur ma position, sinon sur le centre de la commune choisie ; toucher pour placer le point |
| M6 Modifier un bara | `/jobs/:id/edit` | `PATCH /jobs/{id}` | mêmes bornes que le serveur ; champs verrouillés si des personnes ont déjà pris le bara |
| M7 Équipe | `/jobs/:id/candidates` | `/jobs/{id}/candidates` | places « 1 / 3 pourvues », les goomboistes pris (distance approximative au moment de l'acceptation), « Écrire », « Écarter » (confirmation), carte → M10 |
| M8 Mes bara | `/my-jobs` | `/jobs/mine`, `/candidates/mine` | deux onglets « Publiés » et « Acceptés », paginés |
| M9 Notifications | `/notifications` | `/notifications`, `/notifications/unread-count` | liste paginée, « Tout marquer comme lu », toucher → lu + M3 si `job_id` |
| M10 Profil public | `/profiles/:id` | `/profiles/{user_id}` | photo, nom, commune et quartier, compétences, description, membre depuis, disponible ou non, note moyenne et nombre d'avis (ou « Nouveau »), bara réalisés, derniers avis (`/profiles/{id}/reviews`) ; « Signaler » (→ M15) |
| M11 Mon profil | `/profile` | `/profile/me` | accès à M8, à M12, à M13, déconnexion (héritée) |
| M15 Signaler | `/report` | `POST /reports` | motif (liste), précisions, envoi ; le bara et la personne concernés viennent de l'écran d'origine |
| M16 Donner mon avis | `/jobs/:id/review/:userId` | `POST /jobs/{id}/reviews` | étoiles (1 à 5), « Qu'est-ce qui n'a pas marché ? » (cases de la famille concernée, plus « Tout s'est bien passé »), commentaire facultatif. À l'ouverture de l'application, s'il reste des avis à donner (`/reviews/pending`), une carte le rappelle sur l'accueil |
| M13 Messages | `/conversations` | `/conversations`, `/conversations/unread-count` | liste paginée (bara, interlocuteur, dernier message, non lus), mise à jour en direct ; accès par l'icône de bulle de l'accueil (pastille) et par le profil |
| M14 Conversation | `/conversations/:id` | `/conversations/{id}/messages`, `POST …/messages`, `POST …/read` | bulles, envoi immédiat (message affiché tout de suite, « Réessayer » si l'envoi échoue), réception en direct, chargement des plus anciens en remontant, bandeau du bara (→ M3), saisie remplacée par « Conversation terminée » si `can_write` est faux |
| M12 Modifier mon profil | `/profile/edit` | `PUT /profile/me`, `/profile/me/photo`, `/skills`, `/communes` | |

Onglets de la barre de navigation : **Accueil, Explorer, Publier, Notifications** (pastille du
nombre non lu, mise à jour par `notification_new`, relue toutes les 60 s par sécurité), **Profil**.

Distances affichées : « à 800 m », « à 2,3 km », toujours précédées de « environ » sur M7.
Montants : « 5 000 FCFA pour la mission », « 1 500 FCFA par heure ».

## 8. Pages web

Le web est le tableau de bord d'administration ; le site public se limite à une page.

| Page | Chemin | Accès | Données (appels) | Actions |
|---|---|---|---|---|
| W1 Accueil | `/` | public | `/categories` | promesse, les trois piliers (publier, localiser, connecter), catégories, « 100 % gratuit », lien vers W2 |
| W2 Confidentialité | `/confidentialite` | public | | texte court : position collectée seulement pendant la disponibilité (2 h), jamais affichée précisément, effacée ensuite |
| W3 Tableau de bord | `/admin` | admin | `/backoffice/stats` | chiffres du §6 |
| W4 Bara | `/admin/jobs` | admin | `/backoffice/jobs` | filtres statut, masqués, recherche ; pagination |
| W5 Fiche d'un bara | `/admin/jobs/[id]` | admin | `/backoffice/jobs/{id}` | masquer (motif), réafficher, « Forcer le cercle suivant », tableau de la diffusion par cercle |
| W6 Catégories | `/admin/categories` | admin | `/backoffice/categories` | créer, renommer, ordonner, activer / désactiver |
| W7 Compétences | `/admin/skills` | admin | `/backoffice/skills` | idem |
| W12 Types de bara | `/admin/job-types` | admin | `/backoffice/job-types` | le catalogue : recherche, filtre par catégorie, créer, renommer, changer de catégorie, activer / désactiver |
| W8 Diffusion | `/admin/diffusion` | admin | `/backoffice/diffusion-settings` | modifier les quatre réglages, avec rappel de leur effet |
| W9 Membres | `/admin/users` | admin | `/backoffice/users` | recherche, filtres Goomboistes / Goombosends / Suspendus, pagination |
| W10 Fiche d'un membre | `/admin/users/[id]` | admin | `/backoffice/users/{id}` | profil, bara publiés, bara acceptés, signalements le visant ; suspendre (motif), réactiver |
| W11 Signalements | `/admin/reports` | admin | `/backoffice/reports` | à traiter d'abord, filtres statut et motif ; fiche : auteur, personne et bara visés (liens vers W10 et W5), « Marquer traité » / « Classer sans suite » avec note |

## 9. Jeu de démonstration

Comptes : `2250700000001` (administrateur), `2250700000002` Awa Koné (donneuse, Cocody, Angré),
`2250700000003` à `2250700000010` : huit goomboistes avec profil, commune, quartier et 1 à 3
compétences (Koffi Yao, Mariam Traoré, Serge Kouassi, Fatou Diabaté, Ibrahim Ouattara,
Christelle N'Guessan, Moussa Bamba, Aya Konan).

Données créées par `backend/seed.py` et reprises à l'identique dans `mock_store.dart` :
- 10 catégories (cahier §5.1) : Manutention et déménagement, Événementiel, Nettoyage et entretien,
  Commerce et vente, Distribution, Livraison et courses, Automobile, Restauration, Agriculture et
  travaux extérieurs, Autres petits travaux.
- **Catalogue des bara : exhaustif**, 150 types au moins, 12 à 25 par catégorie, intitulés courts à
  l'infinitif tels qu'on les dit à Abidjan (« Décharger un camion », « Laver une voiture », « Monter des
  bâches », « Faire la vaisselle après une fête », « Désherber une cour », « Distribuer des flyers »,
  « Porter des sacs de ciment », « Garder un stand »…). Couvrir toute la liste du cahier §1.3 et §5.1.
  Uniquement du travail physique, ponctuel et légal : ni emploi durable, ni prestation numérique.
- 12 compétences : Port de charges, Déménagement, Nettoyage, Vente, Service en salle, Cuisine,
  Lavage auto, Conduite moto, Jardinage, Peinture, Montage de meubles, Distribution de flyers.
- Disponibilités actives (au moment du seed) pour six goomboistes autour d'Angré, à des distances
  variées du point 5.3960, -3.9905 : environ 300 m, 700 m, 1,2 km, 2 km, 3,5 km et 4,5 km ; un
  septième à environ 8 km (Yopougon ou Abobo) ; le huitième indisponible.
- 24 bara réalistes répartis sur au moins 6 communes et toutes les catégories, dates dans les
  14 jours à venir, montants de 2 000 à 25 000 FCFA : 16 aux candidatures ouvertes (dont 6 autour
  d'Angré, publiés par Awa, avec 0 à 2 places déjà prises), 3 `assigned`, 3 `cancelled`, 2 `expired`, plus 2 `in_progress` et 10 `completed` avec leurs avis croisés (notes de 2 à 5, quelques `issues`, un avis manquant chez Awa pour montrer le rappel) : chaque goomboiste de démonstration a une réputation différente, un seul est « Nouveau ».
  Les bara d'Awa ont leur journal de diffusion et leurs notifications.
- 5 signalements variés (3 `open`, 1 `resolved`, 1 `dismissed`) et, en plus des dix numéros de
  démonstration, deux membres supplémentaires dont un compte suspendu.
- 3 conversations de 4 à 8 messages entre Awa et des candidats de ses bara, dont une avec des non lus.
- Photos réelles de petits travaux dans `backend/seed_photos/` avec `CREDITS.json`.
- `cli.py vitrine` : même catalogue en production, comptes fictifs désactivés, sans
  disponibilités actives.

## 10. Réglages métier

| Variable | Défaut | Sens |
|---|---|---|
| `GOOMBO_AVAILABILITY_MINUTES` | 120 | durée d'une session de disponibilité |
| `GOOMBO_AVAILABILITY_WARN_MINUTES` | 15 | préavis de la notification « bientôt terminée » |
| `GOOMBO_DIFFUSION_FIRST_CIRCLE` | 5 | défaut de `first_circle_size` |
| `GOOMBO_DIFFUSION_RADIUS_KM` | 5 | défaut de `initial_radius_km` |
| `GOOMBO_DIFFUSION_DELAY_SECONDS` | 300 | défaut de `circle_delay_seconds` |
| `GOOMBO_DIFFUSION_RADIUS_STEPS` | `10,20` | défaut de `radius_steps_km` |
| `GOOMBO_JOB_MAX_PHOTOS` | 4 | photos par bara |
| `GOOMBO_AUTOCOMPLETE_HOURS` | 24 | délai après la fin du créneau : un bara en cours est clos, un bara complet jamais démarré expire |

Les quatre réglages de diffusion ne servent qu'à créer la ligne `DiffusionSetting` ; ensuite
c'est le back-office qui fait foi.

## 11. Hypothèses

Décidé avec l'utilisateur (26 décembre 2026) :
- **Pas de PostGIS** : latitude / longitude + haversine. Suffisant pour un pilote sur Abidjan ;
  l'API ne changera pas le jour où PostGIS arrive.
- **Pas de push Firebase pour l'instant** : notifications dans l'application, pastille rafraîchie
  en direct par WebSocket quand l'application est ouverte ; application fermée, rien n'arrive
  tant que FCM n'est pas branché. `notification_service.notify` est le seul point d'entrée.
- **Messagerie en temps réel dès la passe 1**, par WebSocket natif (pas de Socket.IO).
- **Inscription : numéro WhatsApp + nom ou pseudo**, rien d'autre.
- **Carte OpenStreetMap** (`flutter_map`), sans clé.
- **Une seule version, cycle complet** (décidé avec l'utilisateur) : démarrage, fin, annulation à tout
  moment par le goombosend, avis croisés avec « ce qui n'a pas marché ».
- **Catalogue exhaustif des bara** : le goombosend choisit dans la liste ou écrit le sien.
- **Tout est gratuit.** Abonnement envisagé plus tard des deux côtés : rien dans le code.

Décidé pour avancer :
- Inscription par code **WhatsApp** (hérité du génome) et non par SMS : même garantie (numéro
  vérifié), aucun fournisseur SMS à payer.
- `WorkerLocation` est fondue dans `AvailabilitySession` : la position est prise à l'activation
  et au renouvellement, jamais entre les deux (pas de suivi) ; sa fraîcheur maximale est donc la
  durée de la session, et elle est effacée à la fin.
- `JobAssignment` n'existe pas encore : une candidature `accepted` en tient lieu jusqu'à la passe 2.
- Statuts `draft` et `published` non produits : publier en moins d'une minute, c'est publier
  directement ; le bara naît `broadcasting`.
- **Premier qui accepte, premier pris** (décidé avec l'utilisateur, à l'inverse du cahier §6.2) :
  plus de candidature en attente ni de sélection. `assigned` signifie « toutes les places pourvues ».
- **Signalements et gestion des membres** (liste, fiche, suspension) dès cette passe, dans le back-office.
- Modifier le montant ou l'horaire après une acceptation : refusé (annuler et republier), au lieu
  d'un circuit d'accord explicite.
- On s'écrit une fois le bara accepté. Le numéro de téléphone n'est jamais montré aux membres
  (l'administrateur le voit dans le back-office) ; les parties l'échangent si elles veulent.
- Messages : texte seul, ni photo ni vocal. L'administrateur ne lit pas les conversations (passe 2,
  avec les litiges).
- L'application exige d'être connecté pour voir les bara. Le site public ne montre aucun bara.
- Délai d'élargissement par défaut : 5 minutes entre deux cercles ; rayons 5 → 10 → 20 km.
- Communes : les 13 du Grand Abidjan ; le quartier est un texte libre.

- Démarrer et terminer sont des gestes du goombosend seul, sans code à quatre chiffres ni double
  confirmation (le cahier les donne comme possibles) : un désaccord passe par un avis ou un signalement.
- Les avis sont publics sur le profil, auteur compris ; on ne peut pas y répondre.