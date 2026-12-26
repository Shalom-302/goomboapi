"""Données de démonstration de GOOMBO (CONTRAT §9).

Le référentiel (catégories, catalogue des bara, compétences) vient de
``backend/referentiel.py`` : c'est une donnée de référence, chargée aussi en
production par ``cli.py referentiel``.

Appelé par ``python -m backend.cli seed-demo`` (développement) et par
``python -m backend.cli vitrine`` (même catalogue en production, comptes fictifs
désactivés, sans disponibilité active). IDEMPOTENT : relancer ne duplique rien.

Le journal de diffusion des bara d'Awa n'est pas inventé : il est produit par le
vrai moteur (``diffusion_service``) à partir des disponibilités semées.
"""
import json
import math

from datetime import timedelta
from pathlib import Path

from backend.app.client.service import geo_service, storage_service
from backend.app.client.service.diffusion_service import diffusion_service, total_circles
from backend.app.client.service.notification_service import notification_service
from backend.common.enums import CandidateStatus, JobStatus, NotificationKind, ReportStatus
from backend.common.enums import Role as RoleEnum
from backend.core.conf import settings
from backend.crud.crud_availability import availability_dao
from backend.crud.crud_candidate import candidate_dao
from backend.crud.crud_job import job_dao
from backend.crud.crud_profile import profile_dao
from backend.crud.crud_role import role_dao
from backend.crud.crud_skill import skill_dao
from backend.crud.crud_user import user_dao
from backend.database.db_postgres import async_db_session
from backend.models import Role, User
from backend.models.availability import AvailabilitySession
from backend.models.conversation import Conversation, Message
from backend.models.job import Job, JobCandidate
from backend.models.job_category import JobCategory
from backend.models.profile import UserProfile
from backend.models.report import Report
from backend.models.review import Review
from backend.models.skill import Skill
from backend.referentiel import CATEGORIES, load_referentiel
from backend.utils.timezone import timezone

# Indicatif + numéro : les comptes de démonstration se connectent avec ces
# numéros, le code est écrit dans le journal de l'API en dev.
DEMO_ADMIN_PHONE = '2250700000001'
DEMO_USER_PHONE = '2250700000002'  # Awa Koné, donneuse

# Point de référence de la démonstration : Angré (Cocody). Le mobile en mode
# démonstration est fixé au même endroit.
ANGRE = (5.3960, -3.9905)

# Les membres, dans l'ordre : huit goomboistes de démonstration (indices 0 à 7), puis deux
# membres supplémentaires (indices 8 et 9, hors des dix numéros de démonstration).
# (téléphone, nom, commune, quartier, description, compétences, disponibilité : (mètres, cap)
# depuis Angré ou None, motif de suspension ou None).
MEMBERS = [
    ('2250700000003', 'Koffi Yao', 'cocody', 'Angré 8e tranche',
     'Costaud et ponctuel. Déménagements, déchargements, montage de meubles.',
     ['Port de charges', 'Déménagement', 'Montage de meubles'], (300, 40), None),
    ('2250700000004', 'Mariam Traoré', 'cocody', 'Angré Château',
     'Ménage soigné, repassage et cuisine familiale.',
     ['Nettoyage', 'Cuisine'], (700, 130), None),
    ('2250700000005', 'Serge Kouassi', 'cocody', 'Angré Star 10',
     "J'ai ma moto. Livraisons, lavage auto, coups de main.",
     ['Port de charges', 'Lavage auto', 'Conduite moto'], (1200, 250), None),
    ('2250700000006', 'Fatou Diabaté', 'cocody', 'II Plateaux Vallon',
     'Vendeuse et serveuse, à l’aise avec la clientèle.',
     ['Vente', 'Service en salle'], (2000, 320), None),
    ('2250700000007', 'Ibrahim Ouattara', 'cocody', 'Riviera Palmeraie',
     'Jardinage, peinture et petits travaux extérieurs.',
     ['Jardinage', 'Peinture', 'Port de charges'], (3500, 200), None),
    ('2250700000008', "Christelle N'Guessan", 'cocody', 'Riviera Faya',
     'Hôtesse et serveuse pour vos événements, distribution de flyers.',
     ['Service en salle', 'Distribution de flyers'], (4500, 80), None),
    ('2250700000009', 'Moussa Bamba', 'abobo', 'Abobo Baoulé',
     'Déménageur, habitué des charges lourdes.',
     ['Déménagement', 'Port de charges'], (8000, 300), None),
    ('2250700000010', 'Aya Konan', 'yopougon', 'Niangon',
     'Ménage, cuisine et vente au marché.',
     ['Nettoyage', 'Vente', 'Cuisine'], None, None),
    ('2250700000011', 'Yao Kouadio', 'yopougon', 'Toits Rouges',
     'Étudiant, disponible les week-ends pour tous petits travaux.',
     ['Distribution de flyers', 'Vente'], None, None),
    ('2250700000012', 'Brice Tanoh', 'adjame', 'Williamsville',
     'Manutention et livraisons.',
     ['Port de charges'], None, "Plusieurs signalements pour absence : n'est pas venu sur deux bara acceptés."),
]

# Propriétaire : 'awa' ou l'indice du membre dans MEMBERS. `at` : (jours, heure) à partir
# d'aujourd'hui. `pos` : position exacte (lat, lng) ou, pour Awa, (mètres, cap) depuis Angré.
# `circles` : nombre de cercles de diffusion déjà passés (4 = diffusion terminée).
# `team` : (indice du membre, statut), dans l'ordre d'arrivée. Premier arrivé, premier pris :
# chaque ligne `accepted` occupe une place. Montants en FCFA.
JOBS = [
    # --- Les six bara d'Awa autour d'Angré, encore ouverts (0 à 2 places prises) ---
    dict(key='A1', owner='awa', title='Décharger un camion de cartons', category=0, skill='Port de charges',
         description="Un camion de 200 cartons de marchandises à décharger et à ranger dans un magasin au rez-de-chaussée. Gants fournis.",
         pay=5000, unit='forfait', minutes=120, workers=3, at=(1, 9), commune='cocody', quartier='Angré 7e tranche',
         address='Près de la pharmacie des Oscars, portail vert', pos=(200, 20), circles=4, status='open', age_hours=5,
         team=[(0, 'accepted'), (9, 'rejected'), (2, 'accepted')]),
    dict(key='A2', owner='awa', title='Nettoyer un appartement après travaux', category=2,
         description="Trois pièces à dépoussiérer et à laver après des travaux de peinture : sols, vitres et sanitaires. Produits sur place.",
         pay=8000, unit='forfait', minutes=240, workers=2, at=(2, 8), commune='cocody', quartier='Angré Château',
         address='Résidence Les Rosiers, bâtiment B, 2e étage', pos=(600, 110), circles=4, status='open', age_hours=9,
         team=[(1, 'accepted')]),
    dict(key='A3', owner='awa', title='Servir à un anniversaire (20 invités)', category=1,
         description="Accueil des invités, service des boissons et du repas, rangement en fin de soirée. Tenue correcte demandée.",
         pay=10000, unit='forfait', minutes=300, workers=2, at=(4, 17), commune='cocody', quartier='Angré Star 11',
         address='Villa 14, rue des Flamboyants', pos=(900, 230), circles=1, status='broadcasting', age_hours=0,
         team=[(5, 'accepted')]),
    dict(key='A4', owner='awa', title='Monter une armoire et un lit', category=9,
         description="Une armoire trois portes et un lit deux places livrés en kit. Venir avec une visseuse si possible.",
         pay=6000, unit='forfait', minutes=180, workers=1, at=(3, 10), commune='cocody', quartier='Angré Cocovico',
         address='Immeuble Akwaba, appartement 5', pos=(1100, 340), circles=4, status='open', age_hours=20,
         team=[]),
    dict(key='A5', owner='awa', title='Arroser et désherber un petit jardin', category=8,
         description="Jardin de 60 m² : désherbage des allées, taille légère de la haie et arrosage. Outils disponibles.",
         pay=4000, unit='forfait', minutes=120, workers=1, at=(5, 7), commune='cocody', quartier='Angré Djibi',
         address='Cité Djibi 2, villa 31', pos=(1500, 60), circles=1, status='broadcasting', age_hours=0,
         team=[]),
    dict(key='A6', owner='awa', title='Laver deux voitures à domicile', category=6,
         description="Lavage extérieur et aspirateur intérieur de deux berlines. Point d'eau et aspirateur sur place.",
         pay=3000, unit='forfait', minutes=90, workers=2, at=(2, 15), commune='cocody', quartier='Angré 8e tranche',
         address='Cité SIR, villa 8', pos=(400, 290), circles=4, status='open', age_hours=30,
         team=[(4, 'rejected'), (2, 'accepted')]),
    # --- Les autres bara d'Awa : complet, annulé, expiré ----------------------
    dict(key='A7', owner='awa', title='Distribuer 500 flyers à Angré', category=4,
         description="Distribution de flyers pour l'ouverture d'une boutique, aux carrefours et devant les commerces du quartier.",
         pay=5000, unit='forfait', minutes=180, workers=1, at=(1, 15), commune='cocody', quartier='Angré Petro Ivoire',
         address='Boutique Awa Mode, face à la station', pos=(800, 170), circles=2, status='assigned', age_hours=26,
         team=[(5, 'accepted')]),
    dict(key='A8', owner='awa', title='Peindre un portail et une clôture', category=9,
         description="Portail métallique et 15 mètres de clôture à poncer puis à peindre. Peinture et pinceaux fournis.",
         pay=12000, unit='forfait', minutes=360, workers=1, at=(6, 8), commune='cocody', quartier='Angré Château',
         address='Villa 22, rue du Château', pos=(650, 150), circles=2, status='cancelled', age_hours=40,
         cancel_reason='Le propriétaire a reporté les travaux au mois prochain.', team=[(4, 'accepted')]),
    dict(key='A9', owner='awa', title='Porter des sacs de ciment au 2e étage', category=0,
         description="Quarante sacs de ciment à monter par l'escalier jusqu'au deuxième étage d'un chantier.",
         pay=7000, unit='forfait', minutes=120, workers=2, at=(-1, 8), commune='cocody', quartier='Angré Djibi',
         address='Chantier en face de l’école Djibi', pos=(1700, 75), circles=4, status='expired', age_hours=70,
         team=[]),
    # --- Bara des autres membres, encore ouverts ------------------------------
    dict(key='O1', owner=7, title='Aider à tenir un stand au marché', category=3, skill='Vente',
         description="Vente de pagnes et d'accessoires sur un stand : accueil des clientes, encaissement, rangement le soir.",
         pay=5000, unit='jour', minutes=480, workers=1, at=(2, 8), commune='yopougon', quartier='Niangon Sud',
         address='Marché de Niangon, allée des pagnes', pos=(5.3255, -4.0945), circles=4, status='open', age_hours=12,
         team=[]),
    dict(key='O2', owner=3, title='Plonge et aide en cuisine pour une soirée', category=7,
         description="Maquis de 60 couverts : vaisselle, épluchage et aide au dressage des plats pendant le service du soir.",
         pay=7000, unit='forfait', minutes=360, workers=2, at=(3, 17), commune='marcory', quartier='Zone 4',
         address='Rue du Canal, à côté de la pâtisserie', pos=(5.2965, -3.9795), circles=4, status='open', age_hours=16,
         team=[(0, 'rejected'), (1, 'accepted')]),
    dict(key='O3', owner=5, title='Distribuer des flyers devant les bureaux', category=4, skill='Distribution de flyers',
         description="Distribution de flyers d'un nouveau restaurant à la sortie des bureaux, de 11 h à 14 h.",
         pay=4000, unit='forfait', minutes=180, workers=3, at=(1, 11), commune='plateau', quartier='Avenue Chardy',
         address='Devant l’immeuble Alpha 2000', pos=(5.3215, -4.0195), circles=2, status='broadcasting', age_hours=0,
         team=[]),
    dict(key='O4', owner=6, title='Charger un camion de déménagement', category=0, skill='Déménagement',
         description="Déménagement d'une villa de quatre pièces : démontage léger, portage et chargement du camion.",
         pay=15000, unit='forfait', minutes=300, workers=3, at=(4, 7), commune='abobo', quartier='Abobo Baoulé',
         address='Près de la mairie annexe', pos=(5.4310, -4.0210), circles=4, status='open', age_hours=22,
         team=[(0, 'accepted')]),
    dict(key='O5', owner=2, title='Livrer des colis à moto dans Treichville', category=5, skill='Conduite moto',
         description="Une quinzaine de petits colis à livrer dans le quartier pour une boutique en ligne. Carburant remboursé.",
         pay=2000, unit='heure', minutes=240, workers=1, at=(2, 9), commune='treichville', quartier='Avenue 16',
         address='Boutique Colis Express, avenue 16 rue 21', pos=(5.2985, -4.0065), circles=4, status='open', age_hours=8,
         team=[]),
    dict(key='O6', owner=4, title='Nettoyer une cour après une fête', category=2,
         description="Ramassage des déchets, balayage et lavage d'une grande cour, rangement des chaises et des bâches.",
         pay=6000, unit='forfait', minutes=180, workers=2, at=(1, 7), commune='koumassi', quartier='Remblais',
         address='Cité Remblais, cour 12', pos=(5.2990, -3.9520), circles=4, status='open', age_hours=10,
         team=[(0, 'withdrawn'), (7, 'accepted')]),
    dict(key='O7', owner=1, title='Décharger des ballots de friperie', category=0, skill='Port de charges',
         description="Trente ballots à décharger d'un camion et à porter jusqu'au magasin, à 50 mètres.",
         pay=3500, unit='forfait', minutes=120, workers=4, at=(3, 6), commune='adjame', quartier='Marché Gouro',
         address='Entrée nord du marché Gouro', pos=(5.3585, -4.0265), circles=2, status='broadcasting', age_hours=0,
         team=[]),
    dict(key='O8', owner=0, title='Installer chaises et bâches pour un mariage', category=1,
         description="Montage de quatre bâches et installation de 300 chaises le matin, démontage le soir.",
         pay=12000, unit='forfait', minutes=300, workers=4, at=(5, 6), commune='cocody', quartier='Riviera 2',
         address='Espace Les Palmiers', pos=(5.3540, -3.9760), circles=4, status='open', age_hours=28,
         team=[(6, 'accepted'), (2, 'accepted')]),
    dict(key='O9', owner=4, title='Récolter et trier des légumes', category=8,
         description="Récolte de tomates et d'aubergines sur une parcelle maraîchère, tri et mise en cagettes.",
         pay=6000, unit='jour', minutes=480, workers=3, at=(6, 7), commune='bingerville', quartier='Akandjé',
         address='Parcelle derrière le jardin botanique', pos=(5.3620, -3.8930), circles=4, status='open', age_hours=33,
         team=[]),
    dict(key='O10', owner=3, title='Faire des courses et les livrer', category=5,
         description="Liste de courses à faire au supermarché puis à livrer à domicile. Ticket de caisse à remettre.",
         pay=3000, unit='forfait', minutes=120, workers=1, at=(1, 16), commune='port_bouet', quartier='Vridi Cité',
         address='Cité Vridi, bâtiment C', pos=(5.2620, -3.9870), circles=4, status='open', age_hours=4,
         team=[]),
    # --- Complets -------------------------------------------------------------
    dict(key='O11', owner=7, title='Repeindre une chambre', category=9, skill='Peinture',
         description="Chambre de 12 m² : protection des sols, deux couches de peinture blanche sur les murs et le plafond.",
         pay=25000, unit='forfait', minutes=480, workers=1, at=(7, 8), commune='yopougon', quartier='Maroc',
         address='Cité Maroc, villa 45', pos=(5.3440, -4.0760), circles=4, status='assigned', age_hours=50,
         team=[(4, 'accepted')]),
    dict(key='O12', owner=2, title='Laver un minibus', category=6, skill='Lavage auto',
         description="Lavage complet d'un minibus de 18 places : carrosserie, vitres, sièges et sol.",
         pay=5000, unit='forfait', minutes=120, workers=1, at=(3, 14), commune='marcory', quartier='Biétry',
         address='Parking de la gare de Biétry', pos=(5.2890, -3.9780), circles=3, status='assigned', age_hours=36,
         team=[(6, 'accepted')]),
    # --- Annulés --------------------------------------------------------------
    dict(key='O13', owner=1, title='Service en salle pour un déjeuner', category=7,
         description="Service à table pour un déjeuner d'entreprise de 40 personnes.",
         pay=8000, unit='forfait', minutes=240, workers=2, at=(4, 11), commune='cocody', quartier='II Plateaux',
         address='Salle Les Jardins', pos=(5.3720, -3.9980), circles=2, status='cancelled', age_hours=45,
         cancel_reason="L'événement a été annulé par l'entreprise.", team=[]),
    dict(key='O14', owner=0, title="Tenir un stand lors d'un salon", category=3,
         description="Présentation de produits cosmétiques et encaissement sur un stand pendant un salon.",
         pay=10000, unit='jour', minutes=480, workers=2, at=(8, 9), commune='plateau', quartier='Cité administrative',
         address='Palais de la culture, hall B', pos=(5.3260, -4.0150), circles=1, status='cancelled', age_hours=60,
         cancel_reason='Le salon est reporté à une date ultérieure.', team=[]),
    # --- Expiré ---------------------------------------------------------------
    dict(key='O15', owner=6, title='Désherber une parcelle', category=8,
         description="Parcelle de 300 m² à désherber à la machette et à la daba avant les semis.",
         pay=5000, unit='forfait', minutes=240, workers=2, at=(-2, 7), commune='abobo', quartier='PK 18',
         address='Carrefour PK 18, derrière la station', pos=(5.4520, -4.0460), circles=4, status='expired', age_hours=90,
         team=[]),
]

# Type du catalogue choisi pour chaque bara (le goombosend a parfois réécrit le titre).
# Absent : intitulé libre (« Autre : écrire mon bara »).
JOB_TYPE_OF = {
    'A1': 'Décharger un camion', 'A2': 'Nettoyer après des travaux', 'A3': 'Servir à un anniversaire',
    'A4': 'Monter un meuble', 'A5': 'Arroser un jardin', 'A6': 'Laver une voiture',
    'A7': 'Distribuer des flyers', 'A8': 'Peindre un portail', 'A9': 'Porter des sacs de ciment',
    'O1': 'Tenir un stand au marché', 'O2': 'Faire la plonge dans un maquis', 'O3': 'Distribuer des flyers',
    'O4': 'Charger un camion', 'O5': 'Livrer des colis à moto', 'O6': 'Nettoyer une cour',
    'O7': 'Décharger des ballots de friperie', 'O8': 'Installer des chaises et des tables',
    'O9': 'Récolter des légumes', 'O10': 'Faire des courses au supermarché', 'O11': 'Peindre une chambre',
    'O12': 'Laver un minibus', 'O13': 'Servir en salle', 'O15': 'Désherber un champ',
    'P1': 'Aider à un déménagement', 'P2': 'Monter des bâches',
    'C1': 'Décharger un camion', 'C2': 'Nettoyer une maison', 'C3': 'Laver une voiture',
    'C4': 'Installer des chaises et des tables', 'C5': 'Porter des meubles', 'C6': 'Vendre lors d’une foire',
    'C7': 'Livrer des colis à moto', 'C8': 'Servir à un mariage', 'C9': 'Désherber une cour',
    'C10': 'Distribuer des flyers',
}

# Bara déjà démarrés ou terminés. `hours_ago` : début du créneau, en heures avant maintenant.
# `team` : indices des goomboistes pris. Les avis se trouvent dans REVIEWS.
HISTORY = [
    # --- En cours -------------------------------------------------------------
    dict(key='P1', owner='awa', title='Aider à un déménagement (2 pièces)', category=0,
         description="Déménagement d'un studio vers un deux-pièces dans le même quartier : cartons, lit, frigo. Camionnette sur place.",
         pay=8000, unit='forfait', minutes=240, workers=1, hours_ago=1, commune='cocody', quartier='Angré 7e tranche',
         address='Immeuble Les Perles, porte 3', pos=(350, 200), status='in_progress', team=[4]),
    dict(key='P2', owner=3, title='Monter des bâches pour une veillée', category=1,
         description="Trois bâches et 150 chaises à installer dans une cour avant 18 h. Démontage le lendemain, à part.",
         pay=6000, unit='forfait', minutes=180, workers=1, hours_ago=1, commune='abobo', quartier='Abobo Baoulé',
         address='Cour familiale, derrière la pharmacie', pos=(5.4295, -4.0185), status='in_progress', team=[6]),
    # --- Terminés, avec leurs avis croisés ---------------------------------------
    dict(key='C1', owner='awa', title='Décharger un camion de marchandises', category=0,
         description="Livraison pour la boutique : 120 cartons à décharger et à ranger dans la réserve.",
         pay=5000, unit='forfait', minutes=120, workers=1, hours_ago=30, commune='cocody', quartier='Angré 7e tranche',
         address='Boutique Awa Mode, face à la station', pos=(250, 60), status='completed', team=[0]),
    dict(key='C2', owner='awa', title='Nettoyer une maison avant une réception', category=2,
         description="Grand ménage de quatre pièces : sols, vitres, cuisine et sanitaires.",
         pay=9000, unit='forfait', minutes=300, workers=1, hours_ago=80, commune='cocody', quartier='Angré Château',
         address='Villa 22, rue du Château', pos=(620, 140), status='completed', team=[1]),
    dict(key='C3', owner='awa', title='Laver une voiture à domicile', category=6,
         description="Lavage extérieur complet et aspirateur intérieur d'une berline.",
         pay=2500, unit='forfait', minutes=60, workers=1, hours_ago=130, commune='cocody', quartier='Angré 8e tranche',
         address='Cité SIR, villa 8', pos=(420, 280), status='completed', team=[2]),
    dict(key='C4', owner='awa', title='Installer chaises et tables pour un baptême', category=1,
         description="Deux cents chaises et vingt tables à installer le matin, à ranger le soir.",
         pay=7000, unit='forfait', minutes=360, workers=2, hours_ago=180, commune='cocody', quartier='Angré Star 11',
         address='Espace Belle Vue', pos=(950, 240), status='completed', team=[5, 4]),
    dict(key='C5', owner='awa', title='Porter des meubles au 3e étage', category=0,
         description="Un canapé, une armoire démontée et six cartons à monter par l'escalier.",
         pay=6000, unit='forfait', minutes=90, workers=1, hours_ago=50, commune='cocody', quartier='Angré Djibi',
         address='Résidence Djibi, bâtiment A', pos=(1600, 70), status='completed', team=[6]),
    dict(key='C6', owner=0, title='Vendre des jus lors d’une foire', category=3,
         description="Tenue d'un stand de jus de fruits pendant une foire de quartier : vente et encaissement.",
         pay=6000, unit='jour', minutes=480, workers=1, hours_ago=100, commune='cocody', quartier='II Plateaux Vallon',
         address='Place du Vallon', pos=(5.3760, -3.9960), status='completed', team=[3]),
    dict(key='C7', owner=1, title='Livrer des colis à moto dans Cocody', category=5,
         description="Dix colis d'une boutique en ligne à livrer dans la journée.",
         pay=7000, unit='forfait', minutes=300, workers=1, hours_ago=150, commune='cocody', quartier='Riviera 3',
         address='Dépôt Riviera 3, portail bleu', pos=(5.3580, -3.9560), status='completed', team=[2]),
    dict(key='C8', owner=3, title='Servir à un mariage (150 invités)', category=1,
         description="Service à table et débarrassage pendant un mariage, de 12 h à 20 h.",
         pay=10000, unit='forfait', minutes=480, workers=1, hours_ago=200, commune='marcory', quartier='Zone 4',
         address='Salle Les Orchidées', pos=(5.2950, -3.9810), status='completed', team=[0]),
    dict(key='C9', owner=4, title='Désherber une cour et tailler la haie', category=8,
         description="Cour de 80 m² envahie par les herbes, haie à tailler à hauteur d'épaule.",
         pay=5000, unit='forfait', minutes=180, workers=1, hours_ago=250, commune='abobo', quartier='Abobo Baoulé',
         address='Villa en face de l’école primaire', pos=(5.4280, -4.0230), status='completed', team=[6]),
    dict(key='C10', owner=5, title='Distribuer des flyers pour un salon de coiffure', category=4,
         description="Mille flyers à distribuer aux carrefours et devant les commerces de la Riviera.",
         pay=4000, unit='forfait', minutes=240, workers=1, hours_ago=290, commune='cocody', quartier='Riviera Faya',
         address='Salon Élégance, carrefour Faya', pos=(5.3690, -3.9300), status='completed', team=[1]),
]

# Avis croisés : (bara, auteur, personne notée, note, points cochés, commentaire).
# Auteur et personne notée : 'awa' ou indice dans MEMBERS. Awa n'a pas encore noté Moussa
# sur C5 : l'accueil lui rappelle cet avis. Aya Konan (7) n'a aucun avis : « Nouveau ».
REVIEWS = [
    ('C1', 'awa', 0, 5, [], 'Ponctuel et très efficace, je recommande.'),
    ('C1', 0, 'awa', 5, [], 'Payé comme convenu, sur place.'),
    ('C2', 'awa', 1, 5, [], 'Travail très soigné.'),
    ('C2', 1, 'awa', 5, [], None),
    ('C3', 'awa', 2, 4, [], 'Bon lavage, arrivé avec un peu de retard.'),
    ('C3', 2, 'awa', 5, [], None),
    ('C4', 'awa', 5, 5, [], 'Souriante et rapide.'),
    ('C4', 'awa', 4, 3, ['late'], 'Arrivé une heure après le début.'),
    ('C4', 5, 'awa', 5, [], None),
    ('C4', 4, 'awa', 4, [], 'Bonne ambiance, journée un peu longue.'),
    ('C5', 6, 'awa', 5, [], 'Donneuse sérieuse.'),
    ('C6', 0, 3, 5, [], 'Excellente vendeuse, le stand a tout vendu.'),
    ('C6', 3, 0, 4, [], None),
    ('C7', 1, 2, 2, ['poor_work', 'left_early'], 'Trois colis non livrés, il est parti avant la fin.'),
    ('C7', 2, 1, 3, ['paid_less'], 'Le montant a été réduit à la fin.'),
    ('C8', 3, 0, 5, [], 'Très professionnel avec les invités.'),
    ('C8', 0, 3, 5, [], 'Bien organisé et payé le soir même.'),
    ('C9', 4, 6, 4, [], 'Bon travail.'),
    ('C9', 6, 4, 4, [], None),
    ('C10', 5, 1, 5, [], 'Tous les flyers distribués, merci.'),
    ('C10', 1, 5, 4, [], None),
]

# Trois conversations entre Awa et des goomboistes qui ont pris ses bara : (bara, indice du
# goomboiste, messages (auteur 'o' = donneuse / 'w' = goomboiste, texte), non lus de la donneuse).
CONVERSATIONS = [
    ('A1', 0, [
        ('w', "Bonjour Madame, j'ai accepté votre bara. Je serai là demain matin."),
        ('o', 'Bonjour Koffi, merci. Vous avez déjà déchargé ce genre de cartons ?'),
        ('w', 'Oui, je fais des déménagements chaque semaine. Je viens avec mes gants.'),
        ('o', 'Parfait. Rendez-vous à 9 h devant le portail vert.'),
        ('w', 'Entendu, je serai là à 8 h 45.'),
        ('o', 'Très bien, à demain.'),
    ], 0),
    ('A2', 1, [
        ('w', "Bonjour, l'appartement fait combien de pièces exactement ?"),
        ('o', 'Bonjour Mariam, trois pièces plus la cuisine et une salle de bain.'),
        ('o', 'Les produits et les seaux sont sur place.'),
        ('w', "D'accord. Je peux venir à 8 h et finir avant midi."),
        ('w', 'Est-ce qu’il y a de l’eau courante dans l’immeuble en ce moment ?'),
    ], 2),
    ('A7', 5, [
        ('o', "Bonjour Christelle, merci d'avoir pris le bara. Les flyers sont à la boutique."),
        ('w', 'Bonjour ! Je passe les prendre à 14 h 45.'),
        ('o', 'Très bien. Commencez par le carrefour Petro Ivoire.'),
        ('w', 'Entendu, à demain.'),
    ], 0),
]

# Cinq signalements : (auteur, personne visée, bara, motif, détails, statut, note de l'équipe).
# Auteur et personne visée : 'awa' ou indice dans MEMBERS.
REPORTS = [
    (0, None, 'O7', 'fake_job',
     "L'annonce parle de 30 ballots mais au téléphone on m'a parlé de 80, pour le même montant.", 'open', None),
    (7, 4, 'O6', 'inappropriate',
     "Le donneur m'a parlé de façon agressive dans la messagerie quand j'ai demandé l'heure de fin.", 'open', None),
    (8, None, 'O3', 'unsafe',
     'On nous demande de distribuer les flyers au milieu de la chaussée, entre les voitures.', 'open', None),
    ('awa', 9, 'A1', 'no_show',
     "Il avait accepté le bara, n'a plus répondu aux messages et ne s'est pas présenté au premier rendez-vous.",
     'resolved', 'Deuxième absence signalée : compte suspendu après vérification.'),
    (4, 'awa', 'A6', 'other',
     "J'avais accepté le bara et la donneuse m'a écarté sans explication.",
     'dismissed', 'Le donneur est libre d’écarter un goomboiste avant le bara. Classé sans suite.'),
]

# Photos de démonstration : backend/seed_photos/<slug de la catégorie>.jpg (crédits dans CREDITS.json).
_PHOTO_DIR = Path(__file__).resolve().parent / 'seed_photos'
_storage_ok = True


def _offset(origin: tuple[float, float], meters: float, bearing_deg: float) -> tuple[float, float]:
    """Point situé à `meters` de `origin` dans la direction `bearing_deg` (0 = nord)."""
    lat, lng = origin
    bearing = math.radians(bearing_deg)
    d_lat = meters * math.cos(bearing) / 111_320
    d_lng = meters * math.sin(bearing) / (111_320 * math.cos(math.radians(lat)))
    return round(lat + d_lat, 6), round(lng + d_lng, 6)


async def _photo(owner_id: int, slug: str) -> list[str]:
    """Dépose la photo de démonstration de la catégorie dans le stockage public."""
    global _storage_ok
    path = _PHOTO_DIR / f'{slug}.jpg'
    if not _storage_ok or not path.exists():
        return []
    try:
        return [await storage_service.store_public('job', owner_id, path.read_bytes(), 'jpg')]
    except Exception as exc:  # noqa: BLE001 - stockage absent : la démonstration reste utilisable
        _storage_ok = False
        print(f'[warn] Public storage unavailable, demo photos not uploaded: {exc}')
        return []


async def _role(db, name: str) -> Role:
    role = await role_dao.get_by_name(db, name)
    if role is None:
        role = Role(name=name)
        db.add(role)
        await db.flush()
    return role


async def _account(db, phone: str, full_name: str, role: Role) -> User:
    user = await user_dao.get_by_phone(db, phone)
    if user is None:
        user = User(phone=phone, full_name=full_name)
        user.roles.append(role)
        db.add(user)
        await db.flush()
    return user


async def _profile(db, user: User, *, commune: str, quartier: str, bio: str, skills: list[Skill]) -> UserProfile:
    profile = await profile_dao.get(db, user.id)
    if profile is None:
        profile = UserProfile(user_id=user.id, commune=commune, quartier=quartier, bio=bio)
        db.add(profile)
        await skill_dao.replace_for_user(db, user.id, [s.id for s in skills])
    return profile


def _type_id(job_types: dict, spec: dict) -> int | None:
    """Identifiant du type de catalogue du bara (None : intitulé libre)."""
    name = JOB_TYPE_OF.get(spec['key'])
    job_type = job_types.get((CATEGORIES[spec['category']][1], name)) if name else None
    return job_type.id if job_type is not None else None


async def _seed_jobs(db, *, awa: User, members: list[User], categories: list[JobCategory],
                     skills: dict[str, Skill], job_types: dict, showcase: bool) -> dict[str, Job]:
    now = timezone.now()
    setting = await diffusion_service.get_setting(db)
    last_circle = total_circles(setting)
    jobs: dict[str, Job] = {}
    for spec in JOBS:
        by_awa = spec['owner'] == 'awa'
        owner = awa if by_awa else members[spec['owner']]
        category = categories[spec['category']]
        days, hour = spec['at']
        scheduled_at = (now + timedelta(days=days)).replace(hour=hour, minute=0, second=0, microsecond=0)
        lat, lng = _offset(ANGRE, *spec['pos']) if by_awa else spec['pos']
        created = now - timedelta(hours=spec['age_hours'], minutes=7)
        job = Job(
            owner_id=owner.id, category_id=category.id, job_type_id=_type_id(job_types, spec),
            title=spec['title'], description=spec['description'],
            pay_amount=spec['pay'], pay_unit=spec['unit'], duration_minutes=spec['minutes'],
            workers_needed=spec['workers'], scheduled_at=scheduled_at, commune=spec['commune'],
            quartier=spec['quartier'], latitude=lat, longitude=lng,
            required_skill_id=skills[spec['skill']].id if spec.get('skill') else None,
            address=spec['address'], photos=await _photo(owner.id, category.slug),
            status=JobStatus.BROADCASTING.value,
        )
        job.created_time = created
        db.add(job)
        await db.flush()
        await db.refresh(job)

        # Diffusion. Vitrine : terminée d'office, pour qu'aucun vrai membre ne reçoive
        # l'annonce d'un bara fictif.
        circles = last_circle if showcase else min(spec['circles'], last_circle)
        if by_awa:
            # Le vrai moteur, sur les disponibilités semées : journal et notifications réels.
            for _ in range(circles):
                if job.status != JobStatus.BROADCASTING.value:
                    break
                await diffusion_service.run_next_circle(db, job, now)
        else:
            job.diffusion_circle = circles
            job.diffusion_radius_km = (
                setting.initial_radius_km if circles <= 2 else int(setting.radius_steps_km[circles - 3])
            )
            if circles >= last_circle:
                job.status = JobStatus.OPEN.value
            else:
                job.next_diffusion_at = now + timedelta(seconds=setting.circle_delay_seconds)

        # Places prises, dans l'ordre d'arrivée (premier arrivé, premier pris).
        for rank, (index, status) in enumerate(spec['team'], start=1):
            worker = members[index]
            candidate = JobCandidate(job_id=job.id, user_id=worker.id, status=status)
            session = await availability_dao.get_active(db, worker.id)
            if session is not None and session.latitude is not None:
                candidate.distance_m = int(round(
                    geo_service.haversine_m(session.latitude, session.longitude, job.latitude, job.longitude)
                ))
            accepted_at = min(now, created + timedelta(minutes=9 * rank))
            candidate.created_time = accepted_at
            candidate.decided_at = (
                accepted_at if status == CandidateStatus.ACCEPTED.value
                else min(now, accepted_at + timedelta(minutes=40))
            )
            db.add(candidate)
            await db.flush()
            if by_awa:
                await notification_service.notify(
                    db, user_id=awa.id, kind=NotificationKind.CANDIDATE_RECEIVED, job_id=job.id,
                    title='Un goomboiste a accepté votre bara',
                    body=f'{worker.full_name} a accepté « {job.title} ». Vous pouvez lui écrire.',
                )
                await notification_service.notify(
                    db, user_id=worker.id, kind=NotificationKind.CANDIDATE_ACCEPTED, job_id=job.id,
                    title='Ce bara est pour vous',
                    body=f"« {job.title} » est pour vous. L'adresse exacte est sur la fiche et vous pouvez écrire au donneur.",
                )
                if status == CandidateStatus.REJECTED.value:
                    await notification_service.notify(
                        db, user_id=worker.id, kind=NotificationKind.CANDIDATE_REJECTED, job_id=job.id,
                        title='Le donneur vous a écarté',
                        body=f'Le donneur de « {job.title} » ne vous a pas retenu pour ce bara.',
                    )
        job.accepted_count = await candidate_dao.accepted_count(db, job.id)
        job.candidates_count = job.accepted_count

        # Statut final. Vitrine : aucun bara ne reste en diffusion (personne de réel n'est notifié).
        final_status = spec['status']
        if showcase and final_status == JobStatus.BROADCASTING.value:
            final_status = JobStatus.OPEN.value
        job.status = final_status
        if final_status != JobStatus.BROADCASTING.value:
            job.next_diffusion_at = None
        if spec['status'] == JobStatus.ASSIGNED.value and by_awa:
            await notification_service.notify(
                db, user_id=awa.id, kind=NotificationKind.JOB_FULL, job_id=job.id,
                title='Votre bara est complet', body=f'Toutes les places de « {job.title} » sont prises.',
            )
        if spec['status'] == JobStatus.CANCELLED.value:
            job.cancel_reason = spec['cancel_reason']
            job.cancelled_at = min(now, created + timedelta(hours=3))
            if by_awa:
                for index, status in spec['team']:
                    if status == CandidateStatus.ACCEPTED.value:
                        await notification_service.notify(
                            db, user_id=members[index].id, kind=NotificationKind.JOB_CANCELLED, job_id=job.id,
                            title='Bara annulé',
                            body=f"« {job.title} » a été annulé par le donneur. Motif : {spec['cancel_reason']}",
                        )
        if spec['status'] == JobStatus.EXPIRED.value and by_awa:
            await notification_service.notify(
                db, user_id=awa.id, kind=NotificationKind.JOB_EXPIRED, job_id=job.id, title='Bara expiré',
                body=f'« {job.title} » a expiré : sa date est passée sans que toutes les places soient pourvues.',
            )
        await db.flush()
        jobs[spec['key']] = job
    return jobs


async def _seed_history(db, *, awa: User, members: list[User], categories: list[JobCategory],
                        job_types: dict) -> dict[str, Job]:
    """Bara déjà démarrés ou terminés : ils font la réputation des comptes de démonstration.
    Créés après les autres, sans passer par le moteur de diffusion (leur date est passée)."""
    now = timezone.now()
    setting = await diffusion_service.get_setting(db)
    jobs: dict[str, Job] = {}
    for spec in HISTORY:
        by_awa = spec['owner'] == 'awa'
        owner = awa if by_awa else members[spec['owner']]
        category = categories[spec['category']]
        scheduled_at = (now - timedelta(hours=spec['hours_ago'])).replace(second=0, microsecond=0)
        lat, lng = _offset(ANGRE, *spec['pos']) if by_awa else spec['pos']
        done = spec['status'] == JobStatus.COMPLETED.value
        job = Job(
            owner_id=owner.id, category_id=category.id, job_type_id=_type_id(job_types, spec),
            title=spec['title'], description=spec['description'], pay_amount=spec['pay'], pay_unit=spec['unit'],
            duration_minutes=spec['minutes'], workers_needed=spec['workers'], scheduled_at=scheduled_at,
            commune=spec['commune'], quartier=spec['quartier'], latitude=lat, longitude=lng,
            address=spec['address'], photos=await _photo(owner.id, category.slug), status=spec['status'],
        )
        job.created_time = scheduled_at - timedelta(hours=20)
        job.diffusion_circle = 1
        job.diffusion_radius_km = setting.initial_radius_km
        job.started_at = scheduled_at + timedelta(minutes=5)
        job.completed_at = scheduled_at + timedelta(minutes=spec['minutes']) if done else None
        job.accepted_count = job.candidates_count = len(spec['team'])
        db.add(job)
        await db.flush()
        for rank, index in enumerate(spec['team'], start=1):
            candidate = JobCandidate(job_id=job.id, user_id=members[index].id, status=CandidateStatus.ACCEPTED.value)
            candidate.created_time = job.created_time + timedelta(minutes=6 * rank)
            candidate.decided_at = candidate.created_time
            candidate.distance_m = 400 * rank + 150
            db.add(candidate)
        await db.flush()
        if by_awa and not done:
            await notification_service.notify(
                db, user_id=members[spec['team'][0]].id, kind=NotificationKind.JOB_STARTED, job_id=job.id,
                title='Le bara commence', body=f'« {job.title} » a commencé. Bon bara !',
            )
        if by_awa and done and job.completed_at > now - timedelta(days=3):
            await notification_service.notify(
                db, user_id=awa.id, kind=NotificationKind.JOB_COMPLETED, job_id=job.id,
                title='Bara terminé : donnez votre avis', body=f'« {job.title} » est terminé. Donnez votre avis.',
            )
        jobs[spec['key']] = job
    return jobs


async def _seed_reviews(db, *, awa: User, members: list[User], jobs: dict[str, Job]) -> None:
    def who(ref) -> User:
        return awa if ref == 'awa' else members[ref]

    for key, author, target, rating, issues, comment in REVIEWS:
        job = jobs[key]
        review = Review(
            job_id=job.id, author_id=who(author).id, target_id=who(target).id, rating=rating,
            issues=list(issues), comment=comment,
        )
        review.created_time = job.completed_at + timedelta(hours=2)
        db.add(review)
        if target == 'awa':
            await notification_service.notify(
                db, user_id=awa.id, kind=NotificationKind.REVIEW_RECEIVED, job_id=job.id,
                title='Vous avez reçu un avis',
                body=f'{who(author).full_name} vous a donné {rating}/5 pour « {job.title} ».',
            )
    await db.flush()


async def _seed_conversations(db, *, awa: User, members: list[User], jobs: dict[str, Job]) -> None:
    now = timezone.now()
    for key, index, lines, owner_unread in CONVERSATIONS:
        job, worker = jobs[key], members[index]
        conversation = Conversation(job_id=job.id, worker_id=worker.id, owner_unread=owner_unread)
        db.add(conversation)
        await db.flush()
        start = now - timedelta(minutes=6 * len(lines) + 20)
        sent_at = start
        for position, (author, body) in enumerate(lines):
            sent_at = start + timedelta(minutes=6 * position)
            message = Message(
                conversation_id=conversation.id, sender_id=awa.id if author == 'o' else worker.id, body=body
            )
            message.created_time = sent_at
            db.add(message)
            await db.flush()  # un message à la fois : les identifiants suivent l'ordre d'envoi
        conversation.last_message_at = sent_at
        if owner_unread:
            await notification_service.notify(
                db, user_id=awa.id, kind=NotificationKind.MESSAGE_NEW, job_id=job.id,
                conversation_id=conversation.id, title='Nouveau message',
                body=f'{worker.full_name} : {lines[-owner_unread][1]}',
            )
    await db.flush()


async def _seed_reports(db, *, admin: User, awa: User, members: list[User], jobs: dict[str, Job]) -> None:
    now = timezone.now()

    def who(ref) -> User | None:
        return None if ref is None else awa if ref == 'awa' else members[ref]

    for rank, (author, target, key, reason, details, status, note) in enumerate(REPORTS, start=1):
        target_user = who(target)
        report = Report(
            reporter_id=who(author).id, reason=reason, details=details,
            target_user_id=target_user.id if target_user else None, job_id=jobs[key].id, status=status,
        )
        report.created_time = now - timedelta(hours=7 * rank)
        if status != ReportStatus.OPEN.value:
            report.admin_note = note
            report.resolved_at = now - timedelta(hours=7 * rank - 3)
            report.resolved_by = admin.id
        db.add(report)
    await db.flush()


async def seed_demo(if_empty: bool = False, showcase: bool = False) -> int:
    """`showcase` : vitrine chargée en production. Le compte « admin » fictif n'y reçoit pas le
    rôle administrateur (ce numéro n'appartient à personne de l'équipe), tous les comptes
    fictifs sont désactivés et aucune disponibilité n'est créée."""
    async with async_db_session() as db:
        if if_empty and await user_dao.get_by_phone(db, DEMO_ADMIN_PHONE) is not None:
            print('[skip] Demo data already exists.')
            return 0

        roles = {r.value: await _role(db, r.value) for r in RoleEnum}
        user_role = roles[RoleEnum.USER.value]
        admin = await _account(
            db, DEMO_ADMIN_PHONE, 'Admin GOOMBO', user_role if showcase else roles[RoleEnum.ADMIN.value]
        )
        awa = await _account(db, DEMO_USER_PHONE, 'Awa Koné', user_role)
        members = [await _account(db, phone, name, user_role) for phone, name, *_ in MEMBERS]

        # --- Données du domaine ---
        now = timezone.now()
        categories, skills, job_types = await load_referentiel(db)
        await diffusion_service.get_setting(db)
        await _profile(
            db, awa, commune='cocody', quartier='Angré 7e tranche',
            bio='Commerçante à Angré. Je publie souvent des petits bara pour ma boutique et la maison.', skills=[],
        )
        for user, (_, _, commune, quartier, bio, skill_names, _, suspended_reason) in zip(members, MEMBERS):
            profile = await _profile(
                db, user, commune=commune, quartier=quartier, bio=bio, skills=[skills[n] for n in skill_names]
            )
            if suspended_reason and profile.suspended_at is None and user.status:
                # Compte suspendu de démonstration : connexion refusée, motif visible au back-office.
                user.status = False
                profile.suspended_reason = suspended_reason
                profile.suspended_at = now - timedelta(hours=25)

        if showcase:
            # Ces numéros sont fictifs : personne ne doit pouvoir ouvrir ces comptes en production.
            for account in (admin, awa, *members):
                account.status = False
        await db.flush()

        if (await job_dao.published_count_map(db, [awa.id])).get(awa.id, 0):
            print('[skip] Demo bara already exist.')
        else:
            if not showcase:
                for user, (*_, position, suspended_reason) in zip(members, MEMBERS):
                    if position is None or suspended_reason:
                        continue
                    lat, lng = _offset(ANGRE, *position)
                    db.add(AvailabilitySession(
                        user_id=user.id, started_at=now, expires_at=now + timedelta(minutes=settings.GOOMBO_AVAILABILITY_MINUTES),
                        latitude=lat, longitude=lng, position_at=now,
                    ))
                await db.flush()
            jobs = await _seed_jobs(
                db, awa=awa, members=members, categories=categories, skills=skills, job_types=job_types,
                showcase=showcase,
            )
            jobs.update(await _seed_history(
                db, awa=awa, members=members, categories=categories, job_types=job_types
            ))
            await _seed_reviews(db, awa=awa, members=members, jobs=jobs)
            await _seed_conversations(db, awa=awa, members=members, jobs=jobs)
            await _seed_reports(db, admin=admin, awa=awa, members=members, jobs=jobs)

        await db.commit()

    print('[ok] Demo data created. Demo numbers: 0700000001 (admin), 0700000002 (Awa Koné, donneuse),')
    print('     0700000003 to 0700000010 (goomboistes : Koffi Yao, Mariam Traoré, Serge Kouassi, ...).')
    print('     The login code is written to the API log in dev.')
    return 0


def credits() -> dict:
    """Crédits des photos de démonstration (backend/seed_photos/CREDITS.json)."""
    path = _PHOTO_DIR / 'CREDITS.json'
    return json.loads(path.read_text(encoding='utf-8')) if path.exists() else {}
