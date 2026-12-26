"""Référentiel de GOOMBO : catégories, catalogue des petits bara, compétences.

Donnée de référence, pas de démonstration : chargée par ``seed.py``, par
``cli.py vitrine`` et par ``cli.py referentiel`` (production). IDEMPOTENT : une
ligne déjà présente (même nom, sans tenir compte de la casse) n'est ni dupliquée
ni modifiée, pour ne pas écraser ce que le back-office a renommé ou désactivé.

Le catalogue ne contient que du travail physique, ponctuel et légal, dit comme on
le dit à Abidjan : un verbe à l'infinitif, un intitulé court. Ni emploi durable,
ni prestation numérique.
"""
from backend.crud.crud_job_category import job_category_dao
from backend.crud.crud_job_type import job_type_dao
from backend.crud.crud_skill import skill_dao
from backend.models.job_category import JobCategory
from backend.models.job_type import JobType
from backend.models.skill import Skill

# (nom, slug) dans l'ordre d'affichage (cahier §5.1).
CATEGORIES: list[tuple[str, str]] = [
    ('Manutention et déménagement', 'manutention-et-demenagement'),
    ('Événementiel', 'evenementiel'),
    ('Nettoyage et entretien', 'nettoyage-et-entretien'),
    ('Commerce et vente', 'commerce-et-vente'),
    ('Distribution', 'distribution'),
    ('Livraison et courses', 'livraison-et-courses'),
    ('Automobile', 'automobile'),
    ('Restauration', 'restauration'),
    ('Agriculture et travaux extérieurs', 'agriculture-et-travaux-exterieurs'),
    ('Autres petits travaux', 'autres-petits-travaux'),
]

SKILLS: list[str] = [
    'Port de charges', 'Déménagement', 'Nettoyage', 'Vente', 'Service en salle', 'Cuisine',
    'Lavage auto', 'Conduite moto', 'Jardinage', 'Peinture', 'Montage de meubles', 'Distribution de flyers',
]

# Le catalogue : slug de la catégorie -> intitulés, dans l'ordre d'affichage
# (les plus demandés d'abord). 12 à 25 par catégorie.
JOB_TYPES: dict[str, list[str]] = {
    'manutention-et-demenagement': [
        'Décharger un camion',
        'Charger un camion',
        'Décharger un conteneur',
        'Aider à un déménagement',
        'Porter des cartons',
        'Porter des sacs de ciment',
        'Porter des sacs de riz',
        'Porter des meubles',
        'Monter des meubles à l’étage',
        'Descendre des meubles d’un étage',
        'Déplacer un réfrigérateur',
        'Déplacer un congélateur',
        'Déplacer une machine à laver',
        'Décharger des ballots de friperie',
        'Décharger des casiers de boissons',
        'Décharger des briques',
        'Décharger du sable ou du gravier',
        'Porter des bagages',
        'Ranger un magasin',
        'Ranger un entrepôt',
        'Vider une maison',
        'Vider une cave ou un débarras',
        'Emballer des cartons de déménagement',
        'Pousser une charrette de marchandises',
    ],
    'evenementiel': [
        'Monter des bâches',
        'Démonter des bâches',
        'Installer des chaises et des tables',
        'Ranger des chaises et des tables',
        'Décorer une salle',
        'Décorer une cour pour une cérémonie',
        'Accueillir les invités',
        'Servir à un mariage',
        'Servir à un anniversaire',
        'Servir à un baptême',
        'Servir à des funérailles',
        'Servir les boissons à une fête',
        'Installer la sonorisation',
        'Porter le matériel de sonorisation',
        'Gonfler et accrocher des ballons',
        'Tenir le vestiaire',
        'Garder le parking pendant une cérémonie',
        'Placer les invités',
        'Faire la vaisselle après une fête',
        'Nettoyer la salle après une fête',
        'Monter un podium',
        'Monter un stand',
    ],
    'nettoyage-et-entretien': [
        'Nettoyer une maison',
        'Nettoyer un appartement',
        'Nettoyer après des travaux',
        'Nettoyer un bureau',
        'Nettoyer un magasin',
        'Nettoyer une cour',
        'Balayer une cour',
        'Laver les vitres',
        'Laver les sols',
        'Laver des tapis',
        'Laver des rideaux',
        'Laver le linge à la main',
        'Repasser le linge',
        'Nettoyer une cuisine',
        'Nettoyer des toilettes et une douche',
        'Nettoyer un escalier d’immeuble',
        'Nettoyer une terrasse',
        'Nettoyer un fauteuil ou un canapé',
        'Nettoyer un matelas',
        'Nettoyer une citerne d’eau',
        'Curer un caniveau',
        'Sortir et évacuer des ordures',
        'Désinfecter une maison',
        'Dépoussiérer un magasin',
    ],
    'commerce-et-vente': [
        'Garder un stand',
        'Tenir un stand au marché',
        'Tenir une boutique pour la journée',
        'Vendre sur un étal',
        'Vendre lors d’une foire',
        'Vendre des boissons fraîches',
        'Faire goûter un produit aux clients',
        'Présenter un produit en magasin',
        'Aider à la caisse',
        'Faire l’inventaire d’une boutique',
        'Mettre des produits en rayon',
        'Étiqueter des produits',
        'Emballer des commandes',
        'Trier de la friperie',
        'Installer un étal le matin',
        'Ranger un étal le soir',
        'Vendre à la criée',
        'Tenir un point de vente pendant un événement',
    ],
    'distribution': [
        'Distribuer des flyers',
        'Distribuer des prospectus dans les boîtes',
        'Distribuer des échantillons',
        'Distribuer des journaux',
        'Distribuer des invitations',
        'Distribuer des catalogues',
        'Distribuer des calendriers',
        'Distribuer des affichettes aux commerçants',
        'Coller des affiches',
        'Poser des banderoles',
        'Porter un panneau publicitaire',
        'Faire du porte-à-porte pour une annonce',
        'Annoncer un événement au mégaphone',
        'Distribuer des tee-shirts lors d’un événement',
        'Distribuer des bouteilles d’eau lors d’un événement',
        'Mettre des courriers sous enveloppe',
        'Poser des autocollants publicitaires',
    ],
    'livraison-et-courses': [
        'Livrer un colis',
        'Livrer des colis à moto',
        'Livrer un repas',
        'Livrer des médicaments',
        'Livrer une bouteille de gaz',
        'Livrer des packs d’eau',
        'Livrer des fleurs ou un cadeau',
        'Livrer du pain',
        'Faire des courses au marché',
        'Faire des courses au supermarché',
        'Récupérer un colis en gare routière',
        'Déposer un colis en gare routière',
        'Déposer un courrier',
        'Récupérer un document',
        'Faire la queue à ma place',
        'Transporter des bagages à la gare',
        'Livrer des commandes d’une boutique',
        'Aller chercher une commande chez un fournisseur',
        'Livrer du charbon',
    ],
    'automobile': [
        'Laver une voiture',
        'Laver une moto',
        'Laver un minibus',
        'Laver un camion',
        'Nettoyer l’intérieur d’une voiture',
        'Laver les sièges d’une voiture',
        'Lustrer une voiture',
        'Changer une roue',
        'Gonfler les pneus',
        'Pousser une voiture en panne',
        'Aider à démarrer une voiture',
        'Garder une voiture',
        'Aider à charger un véhicule',
        'Vider et nettoyer un coffre',
        'Nettoyer les jantes',
        'Laver des tapis de voiture',
    ],
    'restauration': [
        'Faire la vaisselle',
        'Faire la plonge dans un maquis',
        'Servir en salle',
        'Servir dans un maquis',
        'Aider en cuisine',
        'Éplucher des légumes',
        'Piler le foutou',
        'Braiser du poisson ou du poulet',
        'Préparer l’attiéké pour une cérémonie',
        'Préparer un repas pour un groupe',
        'Cuisiner pour une fête',
        'Écailler et vider du poisson',
        'Plumer et découper des poulets',
        'Dresser les tables',
        'Débarrasser les tables',
        'Nettoyer une cuisine de restaurant',
        'Emballer des plats à emporter',
        'Servir un buffet',
        'Tenir un bar pour une soirée',
        'Piler du piment ou des condiments',
    ],
    'agriculture-et-travaux-exterieurs': [
        'Désherber une cour',
        'Désherber un champ',
        'Défricher un terrain',
        'Nettoyer un terrain',
        'Tondre une pelouse',
        'Tailler une haie',
        'Élaguer un arbre',
        'Abattre un petit arbre',
        'Arroser un jardin',
        'Planter des fleurs ou des arbustes',
        'Planter des boutures de manioc',
        'Semer un champ',
        'Récolter des légumes',
        'Récolter du manioc',
        'Cueillir des fruits',
        'Ramasser des noix de coco',
        'Creuser des trous de plantation',
        'Creuser une tranchée',
        'Épandre du fumier ou de l’engrais',
        'Ramasser des feuilles mortes',
        'Nettoyer un poulailler',
        'Fendre et ranger du bois',
    ],
    'autres-petits-travaux': [
        'Monter un meuble',
        'Démonter un meuble',
        'Monter un lit',
        'Peindre un mur',
        'Peindre une chambre',
        'Peindre un portail',
        'Poncer un mur',
        'Reboucher des trous dans un mur',
        'Fixer une étagère',
        'Accrocher des tableaux',
        'Poser des rideaux',
        'Poser une moustiquaire',
        'Déboucher un évier',
        'Remplir une citerne ou des bassines d’eau',
        'Aider un maçon',
        'Mélanger du ciment',
        'Fabriquer des briques',
        'Casser un mur',
        'Évacuer des gravats',
        'Garder une maison pendant une journée',
        'Promener un chien',
        'Aider à installer un climatiseur',
    ],
}


async def load_referentiel(db) -> tuple[list[JobCategory], dict[str, Skill], dict[tuple[str, str], JobType]]:
    """Charge catégories, types de bara et compétences qui manquent. Renvoie les catégories
    (dans l'ordre de ``CATEGORIES``), les compétences par nom et les types par
    (slug de catégorie, nom)."""
    categories: list[JobCategory] = []
    for order, (name, slug) in enumerate(CATEGORIES, start=1):
        category = await job_category_dao.get_by_slug(db, slug) or await job_category_dao.get_by_name(db, name)
        if category is None:
            category = JobCategory(name=name, slug=slug, sort_order=order)
            db.add(category)
            await db.flush()
        categories.append(category)

    types: dict[tuple[str, str], JobType] = {}
    for category, (_, slug) in zip(categories, CATEGORIES):
        existing = {t.name.lower(): t for t in await job_type_dao.of_category(db, category.id)}
        for order, name in enumerate(JOB_TYPES[slug], start=1):
            job_type = existing.get(name.lower())
            if job_type is None:
                job_type = JobType(category_id=category.id, name=name, sort_order=order)
                db.add(job_type)
                existing[name.lower()] = job_type
            types[(slug, name)] = job_type
    await db.flush()

    skills: dict[str, Skill] = {}
    for order, name in enumerate(SKILLS, start=1):
        skill = await skill_dao.get_by_name(db, name)
        if skill is None:
            skill = Skill(name=name, sort_order=order)
            db.add(skill)
            await db.flush()
        skills[name] = skill
    return categories, skills, types
