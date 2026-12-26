import '../../core/utils/formatters.dart';
import '../../core/utils/geo.dart';
import '../../features/catalog/domain/entities/catalog.dart';
import '../../features/jobs/domain/entities/job.dart';
import '../../features/notifications/domain/entities/app_notification.dart';
import '../../features/reports/domain/entities/report.dart';
import '../../features/reviews/domain/entities/review.dart';
import 'mock_catalog.dart';
import 'mock_records.dart';
import 'mock_store.dart';

/// Jeu de démonstration (CONTRAT §9 et 5 ter), repris de `backend/seed.py` :
/// mêmes comptes, mêmes 36 bara (24 d'origine, 2 en cours, 10 terminés),
/// mêmes 21 avis, mêmes conversations et signalements.
///
/// Identifiants des comptes : 1 administrateur, 2 Awa Koné, 3 à 12 les
/// membres dans l'ordre de [_members] (le numéro `22507000000NN` ouvre le
/// compte d'identifiant NN).

const int _awa = 2;

/// (nom, commune, quartier, description, compétences, disponibilité :
/// (mètres, cap) depuis Angré ou null, actif).
const _members =
    <(String, Commune, String, String, List<String>, (double, double)?, bool)>[
  (
    'Koffi Yao', Commune.cocody, 'Angré 8e tranche',
    'Costaud et ponctuel. Déménagements, déchargements, montage de meubles.',
    ['Port de charges', 'Déménagement', 'Montage de meubles'], (300, 40), true,
  ),
  (
    'Mariam Traoré', Commune.cocody, 'Angré Château',
    'Ménage soigné, repassage et cuisine familiale.',
    ['Nettoyage', 'Cuisine'], (700, 130), true,
  ),
  (
    'Serge Kouassi', Commune.cocody, 'Angré Star 10',
    'J\'ai ma moto. Livraisons, lavage auto, coups de main.',
    ['Port de charges', 'Lavage auto', 'Conduite moto'], (1200, 250), true,
  ),
  (
    'Fatou Diabaté', Commune.cocody, 'II Plateaux Vallon',
    'Vendeuse et serveuse, à l’aise avec la clientèle.',
    ['Vente', 'Service en salle'], (2000, 320), true,
  ),
  (
    'Ibrahim Ouattara', Commune.cocody, 'Riviera Palmeraie',
    'Jardinage, peinture et petits travaux extérieurs.',
    ['Jardinage', 'Peinture', 'Port de charges'], (3500, 200), true,
  ),
  (
    'Christelle N\'Guessan', Commune.cocody, 'Riviera Faya',
    'Hôtesse et serveuse pour vos événements, distribution de flyers.',
    ['Service en salle', 'Distribution de flyers'], (4500, 80), true,
  ),
  (
    'Moussa Bamba', Commune.abobo, 'Abobo Baoulé',
    'Déménageur, habitué des charges lourdes.',
    ['Déménagement', 'Port de charges'], (8000, 300), true,
  ),
  (
    'Aya Konan', Commune.yopougon, 'Niangon',
    'Ménage, cuisine et vente au marché.',
    ['Nettoyage', 'Vente', 'Cuisine'], null, true,
  ),
  (
    'Yao Kouadio', Commune.yopougon, 'Toits Rouges',
    'Étudiant, disponible les week-ends pour tous petits travaux.',
    ['Distribution de flyers', 'Vente'], null, true,
  ),
  (
    'Brice Tanoh', Commune.adjame, 'Williamsville',
    'Manutention et livraisons.',
    ['Port de charges'], null, false,
  ),
];

/// Minutes de disponibilité restantes des sept goomboistes disponibles.
const _remainingMinutes = [95, 70, 110, 45, 80, 60, 100];

class _JobSpec {
  const _JobSpec(
    this.key, {
    required this.owner,
    required this.title,
    required this.category,
    this.type,
    this.skill,
    required this.description,
    required this.pay,
    this.unit = PayUnit.forfait,
    required this.minutes,
    required this.workers,
    this.at,
    this.hoursAgo,
    required this.commune,
    required this.quartier,
    required this.address,
    this.fromAngre,
    this.pos,
    this.circles = 4,
    required this.status,
    this.ageHours = 0,
    this.cancelReason,
    this.team = const [],
  });

  final String key;

  /// `null` = Awa, sinon l'indice du membre dans [_members].
  final int? owner;
  final String title;

  /// Rang de la catégorie (1 à 10).
  final int category;

  /// Nom du type du catalogue (`null` : intitulé libre).
  final String? type;
  final String? skill;
  final String description;
  final int pay;
  final PayUnit unit;
  final int minutes;
  final int workers;

  /// (jours, heure) à partir d'aujourd'hui.
  final (int, int)? at;

  /// Ou, pour un bara déjà démarré : prévu il y a tant d'heures.
  final int? hoursAgo;
  final Commune commune;
  final String quartier;
  final String address;

  /// Lieu : (mètres, cap) depuis Angré, ou position exacte.
  final (double, double)? fromAngre;
  final (double, double)? pos;
  final int circles;
  final JobStatus status;
  final int ageHours;
  final String? cancelReason;

  /// (indice du membre, statut), dans l'ordre d'arrivée.
  final List<(int, CandidateStatus)> team;
}

const _acc = CandidateStatus.accepted;
const _rej = CandidateStatus.rejected;
const _wit = CandidateStatus.withdrawn;

const _jobs = <_JobSpec>[
  _JobSpec(
    'A1',
    owner: null,
    title: 'Décharger un camion de cartons',
    category: 1,
    type: 'Décharger un camion',
    skill: 'Port de charges',
    description:
        'Un camion de 200 cartons de marchandises à décharger et à ranger dans un magasin au rez-de-chaussée. Gants fournis.',
    pay: 5000,
    minutes: 120,
    workers: 3,
    at: (1, 9),
    commune: Commune.cocody,
    quartier: 'Angré 7e tranche',
    address: 'Près de la pharmacie des Oscars, portail vert',
    fromAngre: (200, 20),
    status: JobStatus.open,
    ageHours: 5,
    team: [(0, _acc), (9, _rej), (2, _acc)],
  ),
  _JobSpec(
    'A2',
    owner: null,
    title: 'Nettoyer un appartement après travaux',
    category: 3,
    type: 'Nettoyer après des travaux',
    description:
        'Trois pièces à dépoussiérer et à laver après des travaux de peinture : sols, vitres et sanitaires. Produits sur place.',
    pay: 8000,
    minutes: 240,
    workers: 2,
    at: (2, 8),
    commune: Commune.cocody,
    quartier: 'Angré Château',
    address: 'Résidence Les Rosiers, bâtiment B, 2e étage',
    fromAngre: (600, 110),
    status: JobStatus.open,
    ageHours: 9,
    team: [(1, _acc)],
  ),
  _JobSpec(
    'A3',
    owner: null,
    title: 'Servir à un anniversaire (20 invités)',
    category: 2,
    type: 'Servir à un anniversaire',
    description:
        'Accueil des invités, service des boissons et du repas, rangement en fin de soirée. Tenue correcte demandée.',
    pay: 10000,
    minutes: 300,
    workers: 2,
    at: (4, 17),
    commune: Commune.cocody,
    quartier: 'Angré Star 11',
    address: 'Villa 14, rue des Flamboyants',
    fromAngre: (900, 230),
    circles: 1,
    status: JobStatus.broadcasting,
    team: [(5, _acc)],
  ),
  _JobSpec(
    'A4',
    owner: null,
    title: 'Monter une armoire et un lit',
    category: 10,
    type: 'Monter un meuble',
    description:
        'Une armoire trois portes et un lit deux places livrés en kit. Venir avec une visseuse si possible.',
    pay: 6000,
    minutes: 180,
    workers: 1,
    at: (3, 10),
    commune: Commune.cocody,
    quartier: 'Angré Cocovico',
    address: 'Immeuble Akwaba, appartement 5',
    fromAngre: (1100, 340),
    status: JobStatus.open,
    ageHours: 20,
  ),
  _JobSpec(
    'A5',
    owner: null,
    title: 'Arroser et désherber un petit jardin',
    category: 9,
    type: 'Arroser un jardin',
    description:
        'Jardin de 60 m² : désherbage des allées, taille légère de la haie et arrosage. Outils disponibles.',
    pay: 4000,
    minutes: 120,
    workers: 1,
    at: (5, 7),
    commune: Commune.cocody,
    quartier: 'Angré Djibi',
    address: 'Cité Djibi 2, villa 31',
    fromAngre: (1500, 60),
    circles: 1,
    status: JobStatus.broadcasting,
  ),
  _JobSpec(
    'A6',
    owner: null,
    title: 'Laver deux voitures à domicile',
    category: 7,
    type: 'Laver une voiture',
    description:
        'Lavage extérieur et aspirateur intérieur de deux berlines. Point d\'eau et aspirateur sur place.',
    pay: 3000,
    minutes: 90,
    workers: 2,
    at: (2, 15),
    commune: Commune.cocody,
    quartier: 'Angré 8e tranche',
    address: 'Cité SIR, villa 8',
    fromAngre: (400, 290),
    status: JobStatus.open,
    ageHours: 30,
    team: [(4, _rej), (2, _acc)],
  ),
  _JobSpec(
    'A7',
    owner: null,
    title: 'Distribuer 500 flyers à Angré',
    category: 5,
    type: 'Distribuer des flyers',
    description:
        'Distribution de flyers pour l\'ouverture d\'une boutique, aux carrefours et devant les commerces du quartier.',
    pay: 5000,
    minutes: 180,
    workers: 1,
    at: (1, 15),
    commune: Commune.cocody,
    quartier: 'Angré Petro Ivoire',
    address: 'Boutique Awa Mode, face à la station',
    fromAngre: (800, 170),
    circles: 2,
    status: JobStatus.assigned,
    ageHours: 26,
    team: [(5, _acc)],
  ),
  _JobSpec(
    'A8',
    owner: null,
    title: 'Peindre un portail et une clôture',
    category: 10,
    type: 'Peindre un portail',
    description:
        'Portail métallique et 15 mètres de clôture à poncer puis à peindre. Peinture et pinceaux fournis.',
    pay: 12000,
    minutes: 360,
    workers: 1,
    at: (6, 8),
    commune: Commune.cocody,
    quartier: 'Angré Château',
    address: 'Villa 22, rue du Château',
    fromAngre: (650, 150),
    circles: 2,
    status: JobStatus.cancelled,
    ageHours: 40,
    cancelReason:
        'Le propriétaire a reporté les travaux au mois prochain.',
    team: [(4, _acc)],
  ),
  _JobSpec(
    'A9',
    owner: null,
    title: 'Porter des sacs de ciment au 2e étage',
    category: 1,
    type: 'Porter des sacs de ciment',
    description:
        'Quarante sacs de ciment à monter par l\'escalier jusqu\'au deuxième étage d\'un chantier.',
    pay: 7000,
    minutes: 120,
    workers: 2,
    at: (-1, 8),
    commune: Commune.cocody,
    quartier: 'Angré Djibi',
    address: 'Chantier en face de l’école Djibi',
    fromAngre: (1700, 75),
    status: JobStatus.expired,
    ageHours: 70,
  ),
  _JobSpec(
    'O1',
    owner: 7,
    title: 'Aider à tenir un stand au marché',
    category: 4,
    type: 'Tenir un stand au marché',
    skill: 'Vente',
    description:
        'Vente de pagnes et d\'accessoires sur un stand : accueil des clientes, encaissement, rangement le soir.',
    pay: 5000,
    unit: PayUnit.jour,
    minutes: 480,
    workers: 1,
    at: (2, 8),
    commune: Commune.yopougon,
    quartier: 'Niangon Sud',
    address: 'Marché de Niangon, allée des pagnes',
    pos: (5.3255, -4.0945),
    status: JobStatus.open,
    ageHours: 12,
  ),
  _JobSpec(
    'O2',
    owner: 3,
    title: 'Plonge et aide en cuisine pour une soirée',
    category: 8,
    type: 'Faire la plonge dans un maquis',
    description:
        'Maquis de 60 couverts : vaisselle, épluchage et aide au dressage des plats pendant le service du soir.',
    pay: 7000,
    minutes: 360,
    workers: 2,
    at: (3, 17),
    commune: Commune.marcory,
    quartier: 'Zone 4',
    address: 'Rue du Canal, à côté de la pâtisserie',
    pos: (5.2965, -3.9795),
    status: JobStatus.open,
    ageHours: 16,
    team: [(0, _rej), (1, _acc)],
  ),
  _JobSpec(
    'O3',
    owner: 5,
    title: 'Distribuer des flyers devant les bureaux',
    category: 5,
    type: 'Distribuer des flyers',
    skill: 'Distribution de flyers',
    description:
        'Distribution de flyers d\'un nouveau restaurant à la sortie des bureaux, de 11 h à 14 h.',
    pay: 4000,
    minutes: 180,
    workers: 3,
    at: (1, 11),
    commune: Commune.plateau,
    quartier: 'Avenue Chardy',
    address: 'Devant l’immeuble Alpha 2000',
    pos: (5.3215, -4.0195),
    circles: 2,
    status: JobStatus.broadcasting,
  ),
  _JobSpec(
    'O4',
    owner: 6,
    title: 'Charger un camion de déménagement',
    category: 1,
    type: 'Charger un camion',
    skill: 'Déménagement',
    description:
        'Déménagement d\'une villa de quatre pièces : démontage léger, portage et chargement du camion.',
    pay: 15000,
    minutes: 300,
    workers: 3,
    at: (4, 7),
    commune: Commune.abobo,
    quartier: 'Abobo Baoulé',
    address: 'Près de la mairie annexe',
    pos: (5.431, -4.021),
    status: JobStatus.open,
    ageHours: 22,
    team: [(0, _acc)],
  ),
  _JobSpec(
    'O5',
    owner: 2,
    title: 'Livrer des colis à moto dans Treichville',
    category: 6,
    type: 'Livrer des colis à moto',
    skill: 'Conduite moto',
    description:
        'Une quinzaine de petits colis à livrer dans le quartier pour une boutique en ligne. Carburant remboursé.',
    pay: 2000,
    unit: PayUnit.heure,
    minutes: 240,
    workers: 1,
    at: (2, 9),
    commune: Commune.treichville,
    quartier: 'Avenue 16',
    address: 'Boutique Colis Express, avenue 16 rue 21',
    pos: (5.2985, -4.0065),
    status: JobStatus.open,
    ageHours: 8,
  ),
  _JobSpec(
    'O6',
    owner: 4,
    title: 'Nettoyer une cour après une fête',
    category: 3,
    type: 'Nettoyer une cour',
    description:
        'Ramassage des déchets, balayage et lavage d\'une grande cour, rangement des chaises et des bâches.',
    pay: 6000,
    minutes: 180,
    workers: 2,
    at: (1, 7),
    commune: Commune.koumassi,
    quartier: 'Remblais',
    address: 'Cité Remblais, cour 12',
    pos: (5.299, -3.952),
    status: JobStatus.open,
    ageHours: 10,
    team: [(0, _wit), (7, _acc)],
  ),
  _JobSpec(
    'O7',
    owner: 1,
    title: 'Décharger des ballots de friperie',
    category: 1,
    type: 'Décharger des ballots de friperie',
    skill: 'Port de charges',
    description:
        'Trente ballots à décharger d\'un camion et à porter jusqu\'au magasin, à 50 mètres.',
    pay: 3500,
    minutes: 120,
    workers: 4,
    at: (3, 6),
    commune: Commune.adjame,
    quartier: 'Marché Gouro',
    address: 'Entrée nord du marché Gouro',
    pos: (5.3585, -4.0265),
    circles: 2,
    status: JobStatus.broadcasting,
  ),
  _JobSpec(
    'O8',
    owner: 0,
    title: 'Installer chaises et bâches pour un mariage',
    category: 2,
    type: 'Installer des chaises et des tables',
    description:
        'Montage de quatre bâches et installation de 300 chaises le matin, démontage le soir.',
    pay: 12000,
    minutes: 300,
    workers: 4,
    at: (5, 6),
    commune: Commune.cocody,
    quartier: 'Riviera 2',
    address: 'Espace Les Palmiers',
    pos: (5.354, -3.976),
    status: JobStatus.open,
    ageHours: 28,
    team: [(6, _acc), (2, _acc)],
  ),
  _JobSpec(
    'O9',
    owner: 4,
    title: 'Récolter et trier des légumes',
    category: 9,
    type: 'Récolter des légumes',
    description:
        'Récolte de tomates et d\'aubergines sur une parcelle maraîchère, tri et mise en cagettes.',
    pay: 6000,
    unit: PayUnit.jour,
    minutes: 480,
    workers: 3,
    at: (6, 7),
    commune: Commune.bingerville,
    quartier: 'Akandjé',
    address: 'Parcelle derrière le jardin botanique',
    pos: (5.362, -3.893),
    status: JobStatus.open,
    ageHours: 33,
  ),
  _JobSpec(
    'O10',
    owner: 3,
    title: 'Faire des courses et les livrer',
    category: 6,
    type: 'Faire des courses au supermarché',
    description:
        'Liste de courses à faire au supermarché puis à livrer à domicile. Ticket de caisse à remettre.',
    pay: 3000,
    minutes: 120,
    workers: 1,
    at: (1, 16),
    commune: Commune.portBouet,
    quartier: 'Vridi Cité',
    address: 'Cité Vridi, bâtiment C',
    pos: (5.262, -3.987),
    status: JobStatus.open,
    ageHours: 4,
  ),
  _JobSpec(
    'O11',
    owner: 7,
    title: 'Repeindre une chambre',
    category: 10,
    type: 'Peindre une chambre',
    skill: 'Peinture',
    description:
        'Chambre de 12 m² : protection des sols, deux couches de peinture blanche sur les murs et le plafond.',
    pay: 25000,
    minutes: 480,
    workers: 1,
    at: (7, 8),
    commune: Commune.yopougon,
    quartier: 'Maroc',
    address: 'Cité Maroc, villa 45',
    pos: (5.344, -4.076),
    status: JobStatus.assigned,
    ageHours: 50,
    team: [(4, _acc)],
  ),
  _JobSpec(
    'O12',
    owner: 2,
    title: 'Laver un minibus',
    category: 7,
    type: 'Laver un minibus',
    skill: 'Lavage auto',
    description:
        'Lavage complet d\'un minibus de 18 places : carrosserie, vitres, sièges et sol.',
    pay: 5000,
    minutes: 120,
    workers: 1,
    at: (3, 14),
    commune: Commune.marcory,
    quartier: 'Biétry',
    address: 'Parking de la gare de Biétry',
    pos: (5.289, -3.978),
    circles: 3,
    status: JobStatus.assigned,
    ageHours: 36,
    team: [(6, _acc)],
  ),
  _JobSpec(
    'O13',
    owner: 1,
    title: 'Service en salle pour un déjeuner',
    category: 8,
    type: 'Servir en salle',
    description:
        'Service à table pour un déjeuner d\'entreprise de 40 personnes.',
    pay: 8000,
    minutes: 240,
    workers: 2,
    at: (4, 11),
    commune: Commune.cocody,
    quartier: 'II Plateaux',
    address: 'Salle Les Jardins',
    pos: (5.372, -3.998),
    circles: 2,
    status: JobStatus.cancelled,
    ageHours: 45,
    cancelReason:
        'L\'événement a été annulé par l\'entreprise.',
  ),
  _JobSpec(
    'O14',
    owner: 0,
    title: 'Tenir un stand lors d\'un salon',
    category: 4,
    description:
        'Présentation de produits cosmétiques et encaissement sur un stand pendant un salon.',
    pay: 10000,
    unit: PayUnit.jour,
    minutes: 480,
    workers: 2,
    at: (8, 9),
    commune: Commune.plateau,
    quartier: 'Cité administrative',
    address: 'Palais de la culture, hall B',
    pos: (5.326, -4.015),
    circles: 1,
    status: JobStatus.cancelled,
    ageHours: 60,
    cancelReason:
        'Le salon est reporté à une date ultérieure.',
  ),
  _JobSpec(
    'O15',
    owner: 6,
    title: 'Désherber une parcelle',
    category: 9,
    type: 'Désherber un champ',
    description:
        'Parcelle de 300 m² à désherber à la machette et à la daba avant les semis.',
    pay: 5000,
    minutes: 240,
    workers: 2,
    at: (-2, 7),
    commune: Commune.abobo,
    quartier: 'PK 18',
    address: 'Carrefour PK 18, derrière la station',
    pos: (5.452, -4.046),
    status: JobStatus.expired,
    ageHours: 90,
  ),
  _JobSpec(
    'P1',
    owner: null,
    title: 'Aider à un déménagement (2 pièces)',
    category: 1,
    type: 'Aider à un déménagement',
    description:
        'Déménagement d\'un studio vers un deux-pièces dans le même quartier : cartons, lit, frigo. Camionnette sur place.',
    pay: 8000,
    minutes: 240,
    workers: 1,
    hoursAgo: 1,
    commune: Commune.cocody,
    quartier: 'Angré 7e tranche',
    address: 'Immeuble Les Perles, porte 3',
    fromAngre: (350, 200),
    circles: 1,
    status: JobStatus.inProgress,
    team: [(4, _acc)],
  ),
  _JobSpec(
    'P2',
    owner: 3,
    title: 'Monter des bâches pour une veillée',
    category: 2,
    type: 'Monter des bâches',
    description:
        'Trois bâches et 150 chaises à installer dans une cour avant 18 h. Démontage le lendemain, à part.',
    pay: 6000,
    minutes: 180,
    workers: 1,
    hoursAgo: 1,
    commune: Commune.abobo,
    quartier: 'Abobo Baoulé',
    address: 'Cour familiale, derrière la pharmacie',
    pos: (5.4295, -4.0185),
    circles: 1,
    status: JobStatus.inProgress,
    team: [(6, _acc)],
  ),
  _JobSpec(
    'C1',
    owner: null,
    title: 'Décharger un camion de marchandises',
    category: 1,
    type: 'Décharger un camion',
    description:
        'Livraison pour la boutique : 120 cartons à décharger et à ranger dans la réserve.',
    pay: 5000,
    minutes: 120,
    workers: 1,
    hoursAgo: 30,
    commune: Commune.cocody,
    quartier: 'Angré 7e tranche',
    address: 'Boutique Awa Mode, face à la station',
    fromAngre: (250, 60),
    circles: 1,
    status: JobStatus.completed,
    team: [(0, _acc)],
  ),
  _JobSpec(
    'C2',
    owner: null,
    title: 'Nettoyer une maison avant une réception',
    category: 3,
    type: 'Nettoyer une maison',
    description:
        'Grand ménage de quatre pièces : sols, vitres, cuisine et sanitaires.',
    pay: 9000,
    minutes: 300,
    workers: 1,
    hoursAgo: 80,
    commune: Commune.cocody,
    quartier: 'Angré Château',
    address: 'Villa 22, rue du Château',
    fromAngre: (620, 140),
    circles: 1,
    status: JobStatus.completed,
    team: [(1, _acc)],
  ),
  _JobSpec(
    'C3',
    owner: null,
    title: 'Laver une voiture à domicile',
    category: 7,
    type: 'Laver une voiture',
    description:
        'Lavage extérieur complet et aspirateur intérieur d\'une berline.',
    pay: 2500,
    minutes: 60,
    workers: 1,
    hoursAgo: 130,
    commune: Commune.cocody,
    quartier: 'Angré 8e tranche',
    address: 'Cité SIR, villa 8',
    fromAngre: (420, 280),
    circles: 1,
    status: JobStatus.completed,
    team: [(2, _acc)],
  ),
  _JobSpec(
    'C4',
    owner: null,
    title: 'Installer chaises et tables pour un baptême',
    category: 2,
    type: 'Installer des chaises et des tables',
    description:
        'Deux cents chaises et vingt tables à installer le matin, à ranger le soir.',
    pay: 7000,
    minutes: 360,
    workers: 2,
    hoursAgo: 180,
    commune: Commune.cocody,
    quartier: 'Angré Star 11',
    address: 'Espace Belle Vue',
    fromAngre: (950, 240),
    circles: 1,
    status: JobStatus.completed,
    team: [(5, _acc), (4, _acc)],
  ),
  _JobSpec(
    'C5',
    owner: null,
    title: 'Porter des meubles au 3e étage',
    category: 1,
    type: 'Porter des meubles',
    description:
        'Un canapé, une armoire démontée et six cartons à monter par l\'escalier.',
    pay: 6000,
    minutes: 90,
    workers: 1,
    hoursAgo: 50,
    commune: Commune.cocody,
    quartier: 'Angré Djibi',
    address: 'Résidence Djibi, bâtiment A',
    fromAngre: (1600, 70),
    circles: 1,
    status: JobStatus.completed,
    team: [(6, _acc)],
  ),
  _JobSpec(
    'C6',
    owner: 0,
    title: 'Vendre des jus lors d’une foire',
    category: 4,
    type: 'Vendre lors d’une foire',
    description:
        'Tenue d\'un stand de jus de fruits pendant une foire de quartier : vente et encaissement.',
    pay: 6000,
    unit: PayUnit.jour,
    minutes: 480,
    workers: 1,
    hoursAgo: 100,
    commune: Commune.cocody,
    quartier: 'II Plateaux Vallon',
    address: 'Place du Vallon',
    pos: (5.376, -3.996),
    circles: 1,
    status: JobStatus.completed,
    team: [(3, _acc)],
  ),
  _JobSpec(
    'C7',
    owner: 1,
    title: 'Livrer des colis à moto dans Cocody',
    category: 6,
    type: 'Livrer des colis à moto',
    description:
        'Dix colis d\'une boutique en ligne à livrer dans la journée.',
    pay: 7000,
    minutes: 300,
    workers: 1,
    hoursAgo: 150,
    commune: Commune.cocody,
    quartier: 'Riviera 3',
    address: 'Dépôt Riviera 3, portail bleu',
    pos: (5.358, -3.956),
    circles: 1,
    status: JobStatus.completed,
    team: [(2, _acc)],
  ),
  _JobSpec(
    'C8',
    owner: 3,
    title: 'Servir à un mariage (150 invités)',
    category: 2,
    type: 'Servir à un mariage',
    description:
        'Service à table et débarrassage pendant un mariage, de 12 h à 20 h.',
    pay: 10000,
    minutes: 480,
    workers: 1,
    hoursAgo: 200,
    commune: Commune.marcory,
    quartier: 'Zone 4',
    address: 'Salle Les Orchidées',
    pos: (5.295, -3.981),
    circles: 1,
    status: JobStatus.completed,
    team: [(0, _acc)],
  ),
  _JobSpec(
    'C9',
    owner: 4,
    title: 'Désherber une cour et tailler la haie',
    category: 9,
    type: 'Désherber une cour',
    description:
        'Cour de 80 m² envahie par les herbes, haie à tailler à hauteur d\'épaule.',
    pay: 5000,
    minutes: 180,
    workers: 1,
    hoursAgo: 250,
    commune: Commune.abobo,
    quartier: 'Abobo Baoulé',
    address: 'Villa en face de l’école primaire',
    pos: (5.428, -4.023),
    circles: 1,
    status: JobStatus.completed,
    team: [(6, _acc)],
  ),
  _JobSpec(
    'C10',
    owner: 5,
    title: 'Distribuer des flyers pour un salon de coiffure',
    category: 5,
    type: 'Distribuer des flyers',
    description:
        'Mille flyers à distribuer aux carrefours et devant les commerces de la Riviera.',
    pay: 4000,
    minutes: 240,
    workers: 1,
    hoursAgo: 290,
    commune: Commune.cocody,
    quartier: 'Riviera Faya',
    address: 'Salon Élégance, carrefour Faya',
    pos: (5.369, -3.93),
    circles: 1,
    status: JobStatus.completed,
    team: [(1, _acc)],
  ),
];

/// (bara, goomboiste, messages (true = donneuse), non lus de la donneuse).
const _conversations = <(String, int, List<(bool, String)>, int)>[
  ('A1', 0, [
    (false, 'Bonjour Madame, j\'ai accepté votre bara. Je serai là demain matin.'),
    (true, 'Bonjour Koffi, merci. Vous avez déjà déchargé ce genre de cartons ?'),
    (false, 'Oui, je fais des déménagements chaque semaine. Je viens avec mes gants.'),
    (true, 'Parfait. Rendez-vous à 9 h devant le portail vert.'),
    (false, 'Entendu, je serai là à 8 h 45.'),
    (true, 'Très bien, à demain.'),
  ], 0),
  ('A2', 1, [
    (false, 'Bonjour, l\'appartement fait combien de pièces exactement ?'),
    (true, 'Bonjour Mariam, trois pièces plus la cuisine et une salle de bain.'),
    (true, 'Les produits et les seaux sont sur place.'),
    (false, 'D\'accord. Je peux venir à 8 h et finir avant midi.'),
    (false, 'Est-ce qu’il y a de l’eau courante dans l’immeuble en ce moment ?'),
  ], 2),
  ('A7', 5, [
    (true, 'Bonjour Christelle, merci d\'avoir pris le bara. Les flyers sont à la boutique.'),
    (false, 'Bonjour ! Je passe les prendre à 14 h 45.'),
    (true, 'Très bien. Commencez par le carrefour Petro Ivoire.'),
    (false, 'Entendu, à demain.'),
  ], 0),
];

const _late = ReviewIssue.late;

/// Avis croisés : (bara, auteur, personne notée, note, points cochés,
/// commentaire). Auteur et cible : `null` = Awa, sinon indice du membre.
/// Awa n'a pas encore noté Moussa sur C5 : l'accueil lui rappelle cet avis.
/// Aya Konan n'a aucun avis : « Nouveau ».
const _reviews = <(String, int?, int?, int, List<ReviewIssue>, String?)>[
  ('C1', null, 0, 5, [], 'Ponctuel et très efficace, je recommande.'),
  ('C1', 0, null, 5, [], 'Payé comme convenu, sur place.'),
  ('C2', null, 1, 5, [], 'Travail très soigné.'),
  ('C2', 1, null, 5, [], null),
  ('C3', null, 2, 4, [], 'Bon lavage, arrivé avec un peu de retard.'),
  ('C3', 2, null, 5, [], null),
  ('C4', null, 5, 5, [], 'Souriante et rapide.'),
  ('C4', null, 4, 3, [_late], 'Arrivé une heure après le début.'),
  ('C4', 5, null, 5, [], null),
  ('C4', 4, null, 4, [], 'Bonne ambiance, journée un peu longue.'),
  ('C5', 6, null, 5, [], 'Donneuse sérieuse.'),
  ('C6', 0, 3, 5, [], 'Excellente vendeuse, le stand a tout vendu.'),
  ('C6', 3, 0, 4, [], null),
  (
    'C7', 1, 2, 2, [ReviewIssue.poorWork, ReviewIssue.leftEarly],
    'Trois colis non livrés, il est parti avant la fin.',
  ),
  ('C7', 2, 1, 3, [ReviewIssue.paidLess], 'Le montant a été réduit à la fin.'),
  ('C8', 3, 0, 5, [], 'Très professionnel avec les invités.'),
  ('C8', 0, 3, 5, [], 'Bien organisé et payé le soir même.'),
  ('C9', 4, 6, 4, [], 'Bon travail.'),
  ('C9', 6, 4, 4, [], null),
  ('C10', 5, 1, 5, [], 'Tous les flyers distribués, merci.'),
  ('C10', 1, 5, 4, [], null),
];

/// (auteur, personne visée ou -1, bara, motif, détails, statut, note de
/// l'équipe). Auteur et cible : `null` = Awa, sinon indice du membre.
const _reports = <(int?, int?, String, ReportReason, String, ReportStatus, String?)>[
  (
    0, -1, 'O7', ReportReason.fakeJob,
    'L\'annonce parle de 30 ballots mais au téléphone on m\'a parlé de 80, pour le même montant.',
    ReportStatus.open, null,
  ),
  (
    7, 4, 'O6', ReportReason.inappropriate,
    'Le donneur m\'a parlé de façon agressive dans la messagerie quand j\'ai demandé l\'heure de fin.',
    ReportStatus.open, null,
  ),
  (
    8, -1, 'O3', ReportReason.unsafe,
    'On nous demande de distribuer les flyers au milieu de la chaussée, entre les voitures.',
    ReportStatus.open, null,
  ),
  (
    null, 9, 'A1', ReportReason.noShow,
    'Il avait accepté le bara, n\'a plus répondu aux messages et ne s\'est pas présenté au premier rendez-vous.',
    ReportStatus.resolved, 'Deuxième absence signalée : compte suspendu après vérification.',
  ),
  (
    4, null, 'A6', ReportReason.other,
    'J\'avais accepté le bara et la donneuse m\'a écarté sans explication.',
    ReportStatus.dismissed,
    'Le donneur est libre d’écarter un goomboiste avant le bara. Classé sans suite.',
  ),
];

int _uid(int? index) => index == null ? _awa : index + 3;

void seedDemo(MockStore s) {
  final now = s.now;
  var nextId = 1;
  final skillIds = {
    for (var i = 0; i < mockSkills.length; i++) mockSkills[i]: i + 1,
  };

  // --- Comptes ---
  s.members.add(
    MockMember(
      id: 1,
      phone: '2250700000001',
      fullName: 'Équipe GOOMBO',
      isAdmin: true,
      memberSince: now.subtract(const Duration(days: 400)),
    ),
  );
  s.members.add(
    MockMember(
      id: _awa,
      phone: '2250700000002',
      fullName: 'Awa Koné',
      commune: Commune.cocody,
      quartier: 'Angré 7e tranche',
      bio: 'Commerçante à Angré. Je fais souvent appel à des bras pour la '
          'boutique et la maison.',
      memberSince: now.subtract(const Duration(days: 210)),
    ),
  );
  for (var i = 0; i < _members.length; i++) {
    final (name, commune, quartier, bio, skills, availability, active) =
        _members[i];
    final member = MockMember(
      id: i + 3,
      phone: '22507000000${(i + 3).toString().padLeft(2, '0')}',
      fullName: name,
      isActive: active,
      commune: commune,
      quartier: quartier,
      bio: bio,
      skillIds: [for (final skill in skills) skillIds[skill]!],
      memberSince: now.subtract(Duration(days: 40 + i * 23)),
    );
    if (availability != null) {
      final until = now.add(Duration(minutes: _remainingMinutes[i]));
      member
        ..position = Geo.offset(Geo.angre, availability.$1, availability.$2)
        ..availableUntil = until
        ..availableSince = until
            .subtract(const Duration(minutes: MockStore.availabilityMinutes));
    }
    s.members.add(member);
  }

  void note(
    int userId,
    NotificationKind kind,
    String title,
    String body, {
    int? jobId,
    int? conversationId,
    required DateTime at,
    bool? isRead,
  }) {
    final when = at.isAfter(now) ? now : at;
    s.notify(
      userId,
      kind,
      title,
      body,
      jobId: jobId,
      conversationId: conversationId,
      at: when,
      isRead: isRead ?? now.difference(when).inHours >= 20,
      silent: true,
    );
  }

  // --- Bara ---
  final byKey = <String, MockJob>{};
  for (final spec in _jobs) {
    final history = spec.hoursAgo != null;
    final ownerId = _uid(spec.owner);
    final category = s.categories[spec.category - 1];
    final DateTime scheduledAt;
    final DateTime created;
    if (history) {
      scheduledAt = now.subtract(Duration(hours: spec.hoursAgo!));
      created = scheduledAt.subtract(const Duration(hours: 20));
    } else {
      final (days, hour) = spec.at!;
      scheduledAt = DateTime(now.year, now.month, now.day, hour)
          .add(Duration(days: days));
      created = now.subtract(Duration(hours: spec.ageHours, minutes: 7));
    }
    final type = s.jobTypes
        .where((t) => t.categoryId == category.id && t.name == spec.type)
        .firstOrNull;
    final job = MockJob(
      id: nextId++,
      ownerId: ownerId,
      categoryId: category.id,
      jobTypeId: type?.id,
      requiredSkillId: spec.skill == null ? null : skillIds[spec.skill],
      title: spec.title,
      description: spec.description,
      payAmount: spec.pay,
      payUnit: spec.unit,
      durationMinutes: spec.minutes,
      workersNeeded: spec.workers,
      scheduledAt: scheduledAt,
      commune: spec.commune,
      quartier: spec.quartier,
      address: spec.address,
      point: spec.fromAngre != null
          ? Geo.offset(Geo.angre, spec.fromAngre!.$1, spec.fromAngre!.$2)
          : GeoPoint(spec.pos!.$1, spec.pos!.$2),
      status: spec.status,
      cancelReason: spec.cancelReason,
      diffusionCircle: spec.circles,
      diffusionRadiusKm: spec.circles <= 2
          ? MockStore.initialRadiusKm
          : MockStore.radiusStepsKm[spec.circles - 3],
      nextDiffusionAt: spec.status == JobStatus.broadcasting
          ? now.add(const Duration(seconds: MockStore.circleDelaySeconds))
          : null,
      createdTime: created,
    );
    if (history) {
      job.startedAt = scheduledAt.add(const Duration(minutes: 5));
      if (spec.status == JobStatus.completed) {
        job.completedAt = scheduledAt.add(Duration(minutes: spec.minutes));
      }
    }
    s.jobs.add(job);
    byKey[spec.key] = job;

    // Journal de diffusion des bara d'Awa : qui a été notifié, cercle par
    // cercle, parmi les goomboistes disponibles.
    if (spec.owner == null && !history && scheduledAt.isAfter(now)) {
      final reach = <(MockMember, int)>[];
      for (final m in s.members) {
        if (m.position == null || m.id == ownerId) continue;
        if (job.requiredSkillId != null &&
            !m.skillIds.contains(job.requiredSkillId)) {
          continue;
        }
        final d = Geo.haversineM(m.position!, job.point).round();
        if (d <= job.diffusionRadiusKm * 1000) reach.add((m, d));
      }
      reach.sort((a, b) => a.$2.compareTo(b.$2));
      final notified = spec.circles == 1
          ? reach.take(MockStore.firstCircleSize)
          : reach;
      for (final (m, _) in notified) {
        job.broadcastTo.add(m.id);
        note(
          m.id,
          NotificationKind.jobNearby,
          'Nouveau bara près de vous',
          'Nouveau bara '
              '${Formatters.distance(s.announcedDistance(job, m.position!))} : '
              '${job.title} — ${Formatters.fcfa(job.payAmount)}',
          jobId: job.id,
          at: created.add(const Duration(minutes: 1)),
        );
      }
    }

    // Places prises, dans l'ordre d'arrivée (premier arrivé, premier pris).
    var rank = 0;
    for (final (index, status) in spec.team) {
      rank++;
      final worker = s.member(index + 3);
      var acceptedAt = created.add(Duration(minutes: (history ? 6 : 9) * rank));
      if (acceptedAt.isAfter(now)) acceptedAt = now;
      var decidedAt = acceptedAt;
      if (status != CandidateStatus.accepted) {
        decidedAt = acceptedAt.add(const Duration(minutes: 40));
        if (decidedAt.isAfter(now)) decidedAt = now;
      }
      job.broadcastTo.add(worker.id);
      s.candidates.add(
        MockCandidate(
          id: nextId++,
          jobId: job.id,
          userId: worker.id,
          status: status,
          distanceM: history
              ? 400 * rank + 150
              : worker.position == null
                  ? null
                  : Geo.haversineM(worker.position!, job.point).round(),
          createdTime: acceptedAt,
          decidedAt: decidedAt,
        ),
      );
      note(
        ownerId,
        NotificationKind.candidateReceived,
        'Un goomboiste a accepté votre bara',
        '${worker.fullName} a accepté « ${job.title} ». Vous pouvez lui écrire.',
        jobId: job.id,
        at: acceptedAt,
      );
      note(
        worker.id,
        NotificationKind.candidateAccepted,
        'Ce bara est pour vous',
        '« ${job.title} » est pour vous. L\'adresse exacte est sur la fiche et '
            'vous pouvez écrire au donneur.',
        jobId: job.id,
        at: acceptedAt,
      );
      if (status == CandidateStatus.rejected) {
        note(
          worker.id,
          NotificationKind.candidateRejected,
          'Le donneur vous a écarté',
          'Le donneur de « ${job.title} » ne vous a pas retenu pour ce bara.',
          jobId: job.id,
          at: decidedAt,
        );
      }
    }
    final accepted = [
      for (final (index, status) in spec.team)
        if (status == CandidateStatus.accepted) index + 3,
    ];
    if (spec.status == JobStatus.assigned) {
      note(
        ownerId,
        NotificationKind.jobFull,
        'Votre bara est complet',
        'Toutes les places de « ${job.title} » sont prises.',
        jobId: job.id,
        at: created.add(const Duration(minutes: 30)),
      );
    }
    if (spec.status == JobStatus.cancelled) {
      for (final id in accepted) {
        note(
          id,
          NotificationKind.jobCancelled,
          'Bara annulé',
          '« ${job.title} » a été annulé par le donneur. Motif : '
              '${spec.cancelReason}',
          jobId: job.id,
          at: created.add(const Duration(hours: 3)),
        );
      }
    }
    if (spec.status == JobStatus.expired) {
      note(
        ownerId,
        NotificationKind.jobExpired,
        'Bara expiré',
        '« ${job.title} » a expiré : sa date est passée sans que toutes les '
            'places soient pourvues.',
        jobId: job.id,
        at: scheduledAt,
      );
    }
    if (job.startedAt != null) {
      for (final id in accepted) {
        note(
          id,
          NotificationKind.jobStarted,
          'Le bara commence',
          '« ${job.title} » a commencé. Bon bara !',
          jobId: job.id,
          at: job.startedAt!,
        );
      }
    }
    if (job.completedAt != null) {
      note(
        ownerId,
        NotificationKind.jobCompleted,
        'Bara terminé : donnez votre avis',
        '« ${job.title} » est terminé. Donnez votre avis.',
        jobId: job.id,
        at: job.completedAt!,
      );
      for (final id in accepted) {
        note(
          id,
          NotificationKind.jobCompleted,
          'Bara terminé : donnez votre avis',
          '« ${job.title} » est terminé. Notez le goombosend.',
          jobId: job.id,
          at: job.completedAt!,
        );
      }
    }
  }

  // --- Avis croisés ---
  for (final (key, author, target, rating, issues, comment) in _reviews) {
    final job = byKey[key]!;
    final authorId = _uid(author);
    final targetId = _uid(target);
    final at = job.completedAt!.add(const Duration(hours: 2));
    s.reviews.add(
      MockReview(
        id: nextId++,
        jobId: job.id,
        authorId: authorId,
        targetId: targetId,
        rating: rating,
        issues: List.of(issues),
        comment: comment,
        createdTime: at,
      ),
    );
    note(
      targetId,
      NotificationKind.reviewReceived,
      'Vous avez reçu un avis',
      '${s.member(authorId).fullName} vous a donné $rating '
          'étoile${rating > 1 ? 's' : ''} pour « ${job.title} ».',
      jobId: job.id,
      at: at,
    );
  }

  // --- Conversations entre Awa et des goomboistes de ses bara ---
  for (final (key, index, lines, ownerUnread) in _conversations) {
    final job = byKey[key]!;
    final workerId = index + 3;
    final conversation = MockConversation(
      id: nextId++,
      jobId: job.id,
      workerId: workerId,
      ownerUnread: ownerUnread,
    );
    final start = now.subtract(Duration(minutes: 50 + 14 * lines.length));
    for (var i = 0; i < lines.length; i++) {
      final (fromOwner, body) = lines[i];
      conversation.messages.add(
        MockMessage(
          id: nextId++,
          conversationId: conversation.id,
          senderId: fromOwner ? _awa : workerId,
          body: body,
          createdTime: start.add(Duration(minutes: 14 * i)),
        ),
      );
    }
    s.conversations.add(conversation);
    if (ownerUnread > 0) {
      final first = conversation.messages[lines.length - ownerUnread];
      note(
        _awa,
        NotificationKind.messageNew,
        'Nouveau message',
        '${s.member(workerId).fullName} : ${first.body}',
        jobId: job.id,
        conversationId: conversation.id,
        at: first.createdTime,
        isRead: false,
      );
    }
  }

  // --- Signalements ---
  var reportRank = 0;
  for (final (reporter, target, key, reason, details, status, adminNote)
      in _reports) {
    s.reports.add(
      MockReport(
        id: nextId++,
        reporterId: _uid(reporter),
        targetUserId: target == -1 ? null : _uid(target),
        jobId: byKey[key]!.id,
        reason: reason,
        details: details,
        status: status,
        adminNote: adminNote,
        createdTime: now.subtract(Duration(hours: 6 + 19 * reportRank++)),
      ),
    );
  }
}
