# GOMBO : cahier des charges MVP v1.0 (texte extrait du document Word d'origine)

Le produit a depuis été renommé GOOMBO ; les décisions qui s'écartent de ce cahier sont au §11 de CONTRAT.md.


GOMBO
LES PETITS BARA SONT ICI.
CAHIER DES CHARGESFONCTIONNEL & TECHNIQUE
MVP — Version 1.0
Produit : GOMBO MobileÉditeur : KORTEX DIGITALMarché initial : Abidjan, Côte d’IvoirePlateforme : Android en prioritéModèle de lancement : 100 % gratuitDate : 26 décembre 2026

Fiche d'identité du produit
Élément
 | Décision retenue
 | Nom
 | GOMBO
 | Signature
 | Les petits bara sont ici.
 | Nature
 | Application mobile de découverte et de mise en relation autour des petits travaux ponctuels.
 | Éditeur
 | KORTEX DIGITAL
 | Marché initial
 | Abidjan, avec lancement pilote sur une zone limitée.
 | Utilisateurs
 | Particuliers : donneurs de bara et gomboistes.
 | Périmètre
 | Missions physiques, ponctuelles et rémunérées uniquement.
 | Modèle économique au lancement
 | Gratuit : aucun abonnement, frais de publication, frais de candidature ou commission.
 | Plateforme
 | Android en priorité ; architecture compatible avec iOS.
 | Version du document
 | MVP 1.0 — 26 décembre 2026
 | 
PRINCIPE DIRECTEURGOMBO n'est pas une plateforme d'emploi classique. C'est l'application des petits bara et djossi : des missions physiques, courtes et rémunérées, accessibles aux personnes qui cherchent une opportunité de gagner de l'argent.
 | 
Sommaire
1. Présentation générale et objectifs
2. Utilisateurs et périmètre fonctionnel
3. Structure de l'application et navigation
4. GOMBO MAP : disponibilité et géolocalisation
5. Publication et gestion des bara
6. Candidatures, sélection et affectation
7. Messagerie et notifications
8. Cycle de vie des missions
9. Profil et réputation
10. Administration et modération
11. Modèle économique
12. Architecture technique
13. Modèle de données
14. API principales
15. Sécurité et confidentialité
16. Fonctionnalités exclues du MVP
17. Critères d'acceptation
18. Plan de développement
19. Indicateurs de réussite et lancement
1. Présentation générale et objectifs
1.1 Contexte
En Côte d’Ivoire, de nombreuses personnes recherchent des opportunités ponctuelles pour gagner de l’argent : quelques heures de travail, une journée de manutention, une aide lors d’un événement, une distribution de flyers, du nettoyage ou d’autres petits travaux. Ces opportunités circulent principalement par le bouche-à-oreille, les groupes WhatsApp et les réseaux personnels.
GOMBO vise à centraliser ces opportunités dans une application mobile simple, géolocalisée et accessible.
1.2 Objectif principal
Permettre à toute personne de publier rapidement un petit travail rémunéré, de trouver des personnes disponibles à proximité, de découvrir des bara autour de sa position, de se positionner sur une mission et d'être sélectionnée pour effectuer le travail.
1.3 Positionnement produit
GOMBO cible exclusivement les missions physiques, ponctuelles et rémunérées. Le produit ne doit pas dériver vers les offres d'emploi traditionnelles, les recrutements CDI, les carrières professionnelles ou les prestations numériques.
Type de bara
 | Exemples
 | Manutention
 | Décharger un camion, porter des cartons, déplacer du mobilier.
 | Événementiel
 | Installer des chaises, aider à la mise en place, rangement après événement.
 | Commerce
 | Ranger des marchandises, aider dans une boutique, tenir un stand ponctuellement.
 | Distribution
 | Distribuer des flyers ou des échantillons.
 | Nettoyage
 | Nettoyer une cour, une terrasse ou un local.
 | Automobile
 | Laver des véhicules, nettoyer des intérieurs.
 | Courses
 | Faire des achats ou récupérer et déposer un colis.
 | Restauration
 | Aider pendant un service ponctuel.
 | Agriculture
 | Aider à une récolte ou à un travail extérieur ponctuel.
 | Autres
 | Autres petits travaux physiques acceptés par la modération.
 | 
2. Utilisateurs et périmètre fonctionnel
2.1 Compte unique et double usage
GOMBO utilise un compte utilisateur unique. Une même personne peut être donneur de bara et gomboiste, selon son besoin du moment.
2.2 Donneur de bara
Publie un petit travail et précise les conditions.
Consulte les personnes intéressées et leurs profils.
Sélectionne le ou les gomboistes nécessaires.
Suit la mission, confirme sa réalisation et peut évaluer.
2.3 Gomboiste
Crée un profil simple, sans CV obligatoire.
Active manuellement sa disponibilité.
Consulte les bara proches en carte ou en liste.
Se positionne sur une mission.
Effectue le travail et peut être évalué.
2.4 Inscription
L'inscription repose sur un numéro de téléphone vérifié par OTP. Aucun diplôme, CV ou lettre de motivation n'est requis. Les compétences et expériences peuvent être renseignées facultativement.
3. Structure de l'application et navigation
Espace
 | Fonction principale
 | Accueil
 | Carte et missions à proximité ; accès à la disponibilité.
 | Explorer
 | Liste, recherche et filtres des bara.
 | Publier
 | Création d'une nouvelle mission.
 | Notifications
 | Nouvelles missions, candidatures, sélections et messages.
 | Profil
 | Informations personnelles, compétences, réputation et historique.
 | 
La navigation doit rester courte et compréhensible. Les actions principales — trouver un bara, publier un bara et activer sa disponibilité — doivent être accessibles sans parcours complexe.
4. GOMBO MAP : disponibilité et géolocalisation
FONCTIONNALITÉ CENTRALEGOMBO MAP rapproche les missions des gomboistes disponibles à proximité. La géolocalisation sert à proposer des opportunités pertinentes ; elle ne doit pas devenir un outil de surveillance.
 | 
4.1 Paramètres officiels
Paramètre
 | Valeur retenue
 | Activation de disponibilité
 | Manuelle par le gomboiste.
 | Rayon initial
 | 5 km.
 | Durée de disponibilité
 | 2 heures.
 | Expiration
 | Automatique à la fin des 2 heures.
 | Renouvellement
 | Manuel.
 | Position affichée au donneur
 | Distance approximative.
 | Suivi GPS permanent
 | Non.
 | Vues
 | Carte et liste.
 | 
4.2 Activation de disponibilité
Le gomboiste appuie sur « Je suis disponible ». 
L'application demande l'autorisation de localisation si elle n'est pas déjà accordée.
La position est transmise au serveur et une session de disponibilité de deux heures est créée.
Le gomboiste peut recevoir des propositions compatibles avec sa zone et ses compétences.
Il peut désactiver sa disponibilité à tout moment.
À expiration, le statut passe automatiquement hors ligne ; un renouvellement manuel est possible.
4.3 Recherche géographique
Le moteur recherche les utilisateurs dont la session de disponibilité est active, non expirée, dont la position est suffisamment récente et qui se trouvent dans le rayon de recherche. Lorsque la mission exige une compétence particulière, le moteur peut filtrer sur les compétences déclarées.
4.4 Distribution progressive
Premier cercle : notifier les cinq gomboistes disponibles les plus proches.
Deuxième cercle : si les places ne sont pas remplies après un délai configurable, notifier les autres personnes admissibles dans le rayon initial de 5 km.
Troisième cercle : si nécessaire, élargir progressivement le rayon, par exemple à 10 km puis 20 km.
Arrêt : interrompre la distribution lorsque les places sont attribuées, que la mission est annulée ou qu'elle expire.
Le système doit empêcher les notifications en double et tenir compte des réponses déjà reçues. Les délais d'élargissement doivent être configurables côté administration.
4.5 Carte et liste
Vue carte : visualisation des missions ou des zones de disponibilité avec des marqueurs non identifiants.
Vue liste : cartes de mission affichant le titre, le montant, la durée, le quartier ou la distance approximative et le nombre de places.
Le donneur voit les profils des personnes intéressées et leur distance approximative, pas leurs coordonnées GPS exactes.
La position exacte du lieu de travail est communiquée aux personnes sélectionnées lorsque nécessaire.
4.6 Confidentialité et qualité de localisation
Ne pas collecter la position lorsque l'utilisateur n'a pas activé sa disponibilité, sauf action explicite nécessaire à une fonction demandée.
Ne pas exposer publiquement les coordonnées GPS précises.
Définir une durée de fraîcheur maximale pour une position ; une position trop ancienne ne doit pas être considérée comme actuelle.
Supprimer ou anonymiser les anciennes positions selon une politique de conservation définie.
Prévoir une expérience dégradée si le GPS est désactivé ou indisponible : l'utilisateur peut consulter les missions par quartier, sans apparaître comme disponible sur la carte.
5. Publication et gestion des bara
La publication doit pouvoir être effectuée en moins d'une minute dans un parcours optimisé. Les champs obligatoires sont les suivants :
Champ
 | Description
 | Obligatoire
 | Titre
 | Nom court du travail à effectuer.
 | Oui
 | Catégorie
 | Type de mission.
 | Oui
 | Description
 | Tâches et conditions de réalisation.
 | Oui
 | Rémunération
 | Montant en FCFA et unité de paiement clairement indiquée.
 | Oui
 | Durée estimée
 | Temps prévu pour effectuer le travail.
 | Oui
 | Nombre de personnes
 | Effectif recherché.
 | Oui
 | Date et heure
 | Moment de réalisation.
 | Oui
 | Localisation
 | Position ou adresse du lieu de travail.
 | Oui
 | Photos
 | Illustrations du travail.
 | Non
 | 
5.1 Catégories initiales
Manutention et déménagement ; événementiel ; nettoyage et entretien ; commerce et vente ; distribution ; livraison et courses ; automobile ; restauration ; agriculture et travaux extérieurs ; autres petits travaux physiques.
5.2 Actions du donneur
Consulter ses missions.
Modifier une mission tant qu'elle n'est pas confirmée, sous réserve de notifier les candidats.
Consulter les candidatures.
Sélectionner les personnes nécessaires.
Annuler une mission avec motif.
Confirmer la réalisation.
Toute modification du montant après sélection doit être soumise à l'accord explicite des personnes concernées. Une modification substantielle peut nécessiter l'annulation et la republication de la mission.
6. Candidatures, sélection et affectation
6.1 Candidature
Le gomboiste dispose d'un bouton « Je suis intéressé ». La candidature enregistre l'utilisateur, la mission, la date et le statut.
Statut
 | Signification
 | pending
 | Candidature en attente de décision.
 | accepted
 | Candidature acceptée / personne sélectionnée.
 | rejected
 | Candidature refusée.
 | withdrawn
 | Candidature retirée par le gomboiste.
 | 
6.2 Sélection
Le donneur consulte les candidats et peut les comparer selon la distance approximative, les évaluations disponibles, l'historique, les compétences pertinentes et la disponibilité. La sélection reste une décision humaine ; le classement automatique ne doit pas imposer le choix.
6.3 Contrôle des places et disponibilité
Le nombre de personnes sélectionnées ne peut pas dépasser le nombre de places.
Lorsque la mission est complète, les nouvelles candidatures sont désactivées.
Un gomboiste ne doit pas être affecté à deux missions qui se chevauchent.
Après acceptation définitive d'une mission, le gomboiste passe en statut « En mission » ou est exclu des nouvelles propositions incompatibles.
Si une affectation est annulée, sa disponibilité peut être réactivée après confirmation de l'utilisateur.
7. Messagerie et notifications
7.1 Messagerie
Messages texte entre donneur et gomboiste dans le contexte d'une mission.
Notification de nouveau message.
Accès à la conversation limité aux parties concernées et aux administrateurs autorisés en cas de modération ou de litige.
Les coordonnées personnelles ne sont pas exposées automatiquement.
7.2 Notifications
Nouvelle mission compatible à proximité.
Candidature reçue.
Candidature acceptée ou refusée.
Mission sélectionnée ou modifiée.
Nouveau message.
Rappel et expiration de disponibilité.
Annulation, démarrage ou fin de mission.
Firebase Cloud Messaging est proposé pour les notifications push. Les préférences de notification devront être configurables et les notifications critiques clairement distinguées des notifications promotionnelles.
8. Cycle de vie des missions
Statut
 | Signification
 | draft
 | Mission enregistrée mais non publiée.
 | published
 | Mission publiée.
 | broadcasting
 | Distribution des notifications en cours.
 | open
 | Candidatures ouvertes.
 | assigned
 | Personnes sélectionnées.
 | in_progress
 | Travail en cours.
 | completed
 | Travail terminé et confirmé.
 | cancelled
 | Mission annulée.
 | expired
 | Mission arrivée à échéance sans réalisation.
 | disputed
 | Mission faisant l'objet d'un litige.
 | 
8.1 Démarrage et fin de mission
Un code de confirmation à quatre chiffres peut être utilisé au démarrage afin de confirmer la présence des parties.
Le démarrage fait passer la mission au statut « En cours ».
À la fin, les deux parties confirment la réalisation.
Si une partie conteste, la mission peut être signalée et passer en litige.
La mission ne doit pas être considérée comme terminée automatiquement lorsqu'une seule partie la conteste.
Le code de fin de mission et les règles de confirmation devront être précisés pendant les tests terrain, notamment pour les missions impliquant plusieurs gomboistes.
9. Profil et réputation
Information
 | Règle
 | Photo
 | Facultative ou encouragée.
 | Nom d'affichage
 | Obligatoire.
 | Téléphone
 | Vérifié par OTP.
 | Commune et quartier
 | Renseignés par l'utilisateur.
 | Compétences
 | Facultatives, sélectionnées dans une liste.
 | Description
 | Facultative.
 | Missions réalisées
 | Calculées à partir des missions terminées.
 | Note moyenne
 | Calculée à partir des évaluations valides.
 | Date d'inscription
 | Affichée sur le profil.
 | 
Les profils débutants doivent pouvoir obtenir leurs premières opportunités. Le classement ne doit pas pénaliser excessivement les nouveaux utilisateurs qui n'ont pas encore d'évaluation. Les évaluations ne peuvent être déposées que par des participants à une mission réelle.
10. Administration et modération
Un tableau de bord web réalisé avec Next.js permettra à KORTEX DIGITAL d'administrer la plateforme.
Consulter et gérer les utilisateurs.
Suspendre ou réactiver un compte.
Créer, modifier, activer ou désactiver les catégories.
Consulter, masquer ou modérer les missions.
Traiter les signalements et litiges.
Consulter les statistiques d'utilisation.
Consulter un journal des actions administratives.
L'accès aux données doit être limité selon les rôles. Les administrateurs ne doivent pas disposer d'un accès général aux coordonnées GPS précises ; toute consultation exceptionnelle doit être justifiée et journalisée.
11. Modèle économique
POLITIQUE DE LANCEMENT — 100 % GRATUITAucun abonnement, aucune commission, aucun frais de publication, aucun frais de candidature et aucun paiement pour activer la disponibilité. Les paiements liés aux petits travaux se font directement entre les parties, en espèces ou par Mobile Money.
 | 
Le MVP ne gère pas de portefeuille électronique et ne conserve pas les fonds des utilisateurs. Les options premium pourront être étudiées après validation de l'usage, de la rétention et de la valeur créée. Les fonctions de base devront rester accessibles gratuitement.
12. Architecture technique
Couche
 | Technologie proposée
 | Application mobile
 | Flutter / Dart
 | Backend
 | Python / FastAPI
 | ORM
 | SQLAlchemy
 | Base de données
 | PostgreSQL
 | Géospatial
 | PostGIS
 | Cache et tâches
 | Redis
 | Notifications
 | Firebase Cloud Messaging
 | Stockage médias
 | S3 compatible / MinIO
 | Temps réel
 | WebSocket
 | Administration
 | Next.js
 | Conteneurisation
 | Docker
 | Reverse proxy
 | Traefik
 | 
12.1 Modules backend
app/├── auth/├── users/├── profiles/├── skills/├── locations/├── availability/├── jobs/├── candidates/├── assignments/├── messaging/├── notifications/├── reviews/├── reports/└── admin/
12.2 Architecture logique
Flutter Mobile et Next.js Admin communiquent avec FastAPI. Le backend orchestre l'authentification, les profils, les missions, le moteur GOMBO MAP, les candidatures, les affectations, la messagerie et les notifications. PostgreSQL/PostGIS conserve les données et effectue les requêtes géographiques ; Redis soutient le cache et les tâches asynchrones ; Firebase FCM distribue les notifications push ; S3/MinIO conserve les médias.
12.3 Principes techniques
API REST documentée avec OpenAPI.
Validation des entrées et contrôle d'accès côté serveur.
Requêtes géographiques indexées avec GiST et fonctions PostGIS adaptées.
Tâches de distribution et notifications exécutées de manière asynchrone.
Idempotence des opérations sensibles, notamment candidature, sélection et changement de statut.
Journalisation structurée et suivi des erreurs.
Environnements séparés : développement, staging et production.
13. Modèle de données
Entité
 | Responsabilité
 | User
 | Compte et authentification.
 | UserProfile
 | Informations publiques du profil.
 | Skill
 | Référentiel des compétences.
 | UserSkill
 | Association utilisateur-compétence.
 | AvailabilitySession
 | Activation, expiration et statut de disponibilité.
 | WorkerLocation
 | Position temporaire du gomboiste.
 | Job
 | Mission publiée.
 | JobCategory
 | Catégorie de mission.
 | JobCandidate
 | Candidature à une mission.
 | JobAssignment
 | Affectation d'une personne sélectionnée.
 | Conversation
 | Conversation liée à une mission.
 | Message
 | Message échangé.
 | Notification
 | Notification à remettre ou déjà remise.
 | Review
 | Évaluation après mission.
 | Report
 | Signalement ou litige.
 | AdminAction
 | Journal des actions administratives.
 | 
Les positions géographiques doivent être stockées avec un type spatial approprié (par exemple geography(Point, 4326)) et un index GiST. La session de disponibilité doit contenir au minimum son début, son expiration, son statut et la référence de la dernière position connue.
14. API principales
Méthode
 | Endpoint
 | Fonction
 | POST
 | /auth/register
 | Inscription.
 | POST
 | /auth/verify-otp
 | Vérification du téléphone.
 | GET
 | /users/me
 | Consulter le profil courant.
 | PUT
 | /users/me
 | Modifier le profil.
 | POST
 | /availability/activate
 | Activer la disponibilité.
 | POST
 | /availability/deactivate
 | Désactiver la disponibilité.
 | GET
 | /jobs/nearby
 | Consulter les bara proches.
 | POST
 | /jobs
 | Publier un bara.
 | GET
 | /jobs/{id}
 | Consulter les détails d'une mission.
 | POST
 | /jobs/{id}/apply
 | Se positionner sur une mission.
 | POST
 | /jobs/{id}/select
 | Sélectionner un candidat.
 | POST
 | /jobs/{id}/start
 | Démarrer la mission.
 | POST
 | /jobs/{id}/complete
 | Confirmer la fin de mission.
 | POST
 | /jobs/{id}/cancel
 | Annuler la mission.
 | GET
 | /notifications
 | Consulter les notifications.
 | POST
 | /reviews
 | Déposer une évaluation.
 | POST
 | /reports
 | Signaler un incident.
 | 
Cette liste constitue une base de conception. Les schémas de requête, réponses, codes d'erreur, règles d'autorisation, pagination et contrats d'idempotence devront être documentés dans OpenAPI avant le développement de chaque module.
15. Sécurité et confidentialité
Consentement explicite et révocable pour la localisation.
Collecte limitée aux données nécessaires au service.
Aucune position GPS exacte publiquement visible.
Expiration des sessions de disponibilité après deux heures.
Chiffrement des communications par HTTPS.
Authentification et autorisations vérifiées côté serveur.
Limitation de débit et protection contre les abus automatisés.
Journalisation des opérations sensibles.
Mécanisme de signalement, suspension et recours.
Possibilité de demander la suppression de son compte et traitement des données associées.
Politique de conservation et suppression des positions anciennes.
Le produit devra être examiné au regard des obligations applicables en Côte d’Ivoire en matière de protection des données personnelles, notamment celles relevant de l'ARTCI. Une validation juridique et conformité est requise avant lancement public.
16. Fonctionnalités exclues du MVP
Portefeuille GOMBO et conservation de fonds.
Paiement intégré ou séquestre de paiement.
Abonnements premium et commissions.
Tracking GPS permanent.
Appels audio et vidéo.
Offres d'emploi CDI et recrutement traditionnel.
Prestations numériques.
Matching par intelligence artificielle.
Programme de fidélité et gamification avancée.
Extension nationale immédiate.
Ces exclusions visent à concentrer le développement sur le parcours central : publier, localiser, notifier, candidater et sélectionner.
17. Critères d'acceptation du MVP
Test
 | Résultat attendu
 | Création de compte
 | L'utilisateur peut s'inscrire et vérifier son téléphone.
 | Disponibilité
 | Le gomboiste active et désactive son statut.
 | Expiration
 | La disponibilité expire après deux heures sans renouvellement.
 | Géolocalisation
 | Le serveur trouve les personnes admissibles dans un rayon de 5 km.
 | Publication
 | Un donneur peut publier une mission avec les champs requis.
 | Distribution
 | Les cinq plus proches sont sollicités en premier.
 | Élargissement
 | La diffusion s'étend si les places restent disponibles.
 | Candidature
 | Un gomboiste peut se positionner sur une mission ouverte.
 | Sélection
 | Le donneur sélectionne sans dépasser le nombre de places.
 | Messagerie
 | Les parties peuvent échanger dans le contexte de la mission.
 | Cycle de mission
 | Les transitions de statut respectent les règles définies.
 | Évaluation
 | Les participants peuvent évaluer une mission terminée.
 | Administration
 | Les annonces, comptes et signalements peuvent être modérés.
 | 
18. Plan de développement
Lot
 | Contenu
 | Livrable attendu
 | 1
 | UX/UI, design system, inscription et authentification.
 | Prototype validé et parcours d'accès fonctionnel.
 | 2
 | Profils, compétences et disponibilité.
 | Comptes et sessions de disponibilité opérationnels.
 | 3
 | GOMBO MAP et recherche géographique.
 | Recherche à proximité et statut sur la carte.
 | 4
 | Publication, distribution et candidatures.
 | Parcours complet de mise en relation.
 | 5
 | Messagerie, missions et évaluations.
 | Exécution et suivi d'une mission.
 | 6
 | Administration, tests et déploiement.
 | Version pilote prête pour les tests terrain.
 | 
Le planning détaillé et les charges seront établis après validation des maquettes, des contrats API et des contraintes de géolocalisation sur les appareils cibles.
19. Indicateurs de réussite et lancement
Les indicateurs prioritaires sont :
Nombre d'utilisateurs inscrits.
Nombre de gomboistes actifs et de donneurs actifs.
Nombre de missions publiées.
Nombre moyen de candidatures par mission.
Délai moyen avant la première candidature.
Taux de missions pourvues.
Taux de missions effectivement terminées.
Taux d'annulation et de non-présentation.
Part des utilisateurs qui reviennent publier ou réaliser un bara.
INDICATEUR PRINCIPALLe nombre de missions effectivement réalisées est l'indicateur de réussite prioritaire. Le nombre de téléchargements ou d'inscriptions ne suffit pas à démontrer que GOMBO crée de la valeur.
 | 
19.1 Lancement pilote
Le lancement commence dans une zone limitée d'Abidjan. KORTEX doit recruter suffisamment de donneurs de bara et de gomboistes dans la même zone afin de tester la liquidité locale du marché. L'ouverture à d'autres communes intervient lorsque les missions sont régulièrement pourvues et réalisées.
19.2 Scénario de validation terrain
Un donneur publie un bara à Angré.
Le moteur identifie les cinq gomboistes disponibles les plus proches dans le rayon de 5 km.
Les cinq personnes reçoivent une notification.
Un gomboiste se positionne.
Le donneur consulte le profil et sélectionne le gomboiste.
Les deux parties échangent les informations pratiques.
Le travail est effectué et confirmé.
Les deux parties peuvent s'évaluer.
SCÉNARIO FONDATEUR DU MVPCe parcours doit fonctionner de bout en bout de manière fiable avant d'ajouter des fonctionnalités secondaires.
 | 
Décision produit finale
GOMBO est une application mobile gratuite qui permet aux particuliers de publier des petits travaux physiques ponctuels et de trouver des personnes disponibles à proximité grâce à la géolocalisation.
Le produit repose sur trois piliers :
Publier un petit bara simplement.
Localiser les gomboistes disponibles.
Connecter rapidement les deux parties.
La première version doit démontrer un scénario central : un utilisateur publie un bara, les cinq gomboistes disponibles les plus proches sont notifiés, l'un d'eux se positionne et le donneur peut le sélectionner.
Une fois ce scénario validé sur le terrain, les autres fonctionnalités pourront être développées progressivement.
