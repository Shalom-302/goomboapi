# Conventions backend (héritées d'EstoraCI)

Dossier : `<slug>backend/backend/`. FastAPI, SQLAlchemy 2 asynchrone, PostgreSQL, Redis, MinIO, Alembic, uv.
Exemples complets à lire avant d'écrire : `D:/agentsys/references/estora-backend/` et `references/foody-backend/`.

## Une ressource = cinq fichiers, toujours dans cet ordre

| Couche | Fichier | Rôle |
|---|---|---|
| Modèle | `backend/models/<nom>.py` | Table. Hérite de `Base`, clé `id: Mapped[id_key]`, `created_time` / `updated_time` fournis. Importé automatiquement. |
| Accès | `backend/crud/crud_<nom>.py` | Requêtes SQL uniquement. Classe + singleton `<nom>_dao`. Reçoit la session en argument. |
| Schémas | `backend/app/client/schema/<nom>.py` | `SchemaBase`. `Create<Nom>Param`, `Update<Nom>Param`, `Get<Nom>Detail`. |
| Service | `backend/app/client/service/<nom>_service.py` | Règles métier, droits, transactions (`async_db_session`). Lève `errors.*`. |
| Routes | `backend/app/client/api/v1/<nom>.py` | `router = APIRouter()`. Découvert automatiquement. Aucune logique : appelle le service. |

Le back-office métier suit les parents : un routeur dans `backend/app/client/api/v1/backoffice.py`, `APIRouter(prefix='/backoffice', dependencies=[DependsAdmin])`, donc servi sous `/api/v1/backoffice/...`. L'application `admin` (`/admin/api/v1`) reste réservée à la gestion technique héritée (utilisateurs, rôles, journaux).

## Règles

- Réponse : toujours `response_base.success(request=request, data=...)` → enveloppe `{code, msg, data}`.
- Erreurs : `errors.NotFoundError(msg=...)`, `ForbiddenError`, `AuthorizationError`, `RequestError`. Messages en français, lisibles par l'utilisateur final.
- Authentification : `DependsJwtAuth` ; l'utilisateur est `request.user`. Rôles : `require_roles(Role.X)` dans `common/security/permissions.py`.
- Énumérations : `StrEnum` dans `backend/common/enums.py`, bloc « Domaine ». Les valeurs sont le contrat avec le mobile et le web.
- Réglages métier : bloc « Domaine » de `backend/core/conf.py`, repris dans `.env.template`, `compose.image.yml` et `.env.prod.template`.
- Fichiers : `storage_service.store_public(folder, owner_id, content, ext)` ; URL servie par `/api/v1/media/...`.
- Les noms des fonctions de route sont uniques dans toute l'API (le démarrage échoue sinon) : préfixe-les par la ressource (`collaborator_dashboard`, pas `dashboard`).
- Limitation de débit (`RateLimiter`) sur toute route publique qui écrit.
- Données de démonstration : `backend/seed.py`, idempotent. Il doit rendre l'application utilisable dès le premier lancement.
- Argent : entiers (FCFA), jamais de flottants. Dates : `timezone.now()`.
- Un modèle nouveau ou modifié = une migration : `agentsys migrate <slug> "message"`. Ne jamais écrire une migration à la main, ne jamais modifier une migration déjà livrée.
- Nouvelle dépendance : `pyproject.toml` puis `agentsys lock <slug> --part backend`.
- Données de référence dont l'application a besoin pour fonctionner (catégories, catalogues) : commande `cli.py referentiel`, idempotente, distincte du jeu de démonstration. L'entrypoint la lance à chaque démarrage, production comprise.
- Temps réel : `await realtime.publish(user_id, 'evenement', data)` (`backend/utils/realtime.py`), après la validation de la transaction. Le WebSocket `/api/v1/ws` est hérité et ne fait que pousser : aucune écriture n'y passe, et tout ce qu'il annonce se relit par une route REST.
- Tout ce qui arrive avec le temps (expiration, relance, diffusion par étapes) : une méthode de service idempotente, déclarée dans `backend/app/client/tasks.py` (`PERIODIC_TASKS`). La règle de délai reste juste sans la tâche : le service compare les dates à la lecture ; la tâche ne fait que les effets de bord (notifications, changements de statut).

## Interdits

- Logique métier dans une route ou dans un DAO.
- Renvoyer un modèle SQLAlchemy brut : passer par un schéma `Get...Detail`.
- Secret avec une valeur par défaut utilisable en production.
- Toucher à `core/`, `middleware/`, `common/` (hors blocs « Domaine »), à l'authentification WhatsApp.

## Leçons des enfants déjà livrés

- Droits : l'administrateur lit et arbitre, il n'agit jamais à la place d'un rôle métier (modifier la fiche d'un vendeur, signer pour un prestataire). `require_roles` laisse passer l'admin : là où il faut « le titulaire », compare l'identifiant, pas le rôle.
- Un rôle métier ne s'attribue pas à un compte administrateur.
- Une donnée dénormalisée (score, badge, total) est remise à zéro quand ce qu'elle certifie change.
- L'accès d'un tiers à des fichiers privés est borné aux statuts où il en a besoin.
- Jeu de démonstration (`seed.py`) : assez de lignes pour remplir un écran (20 et plus pour un catalogue), des photos réelles dans `backend/seed_photos/` avec `CREDITS.json`, et une commande `cli.py vitrine` qui le charge aussi en production : comptes fictifs désactivés, aucun rôle administrateur donné à un numéro fictif.
- Deux tables dont l'une a pour nom le préfixe de l'autre (`job` et `job_category`) : `job.category_id` indexé produit `ix_job_category_id`, déjà pris par la clé de `job_category`. Nommer l'index explicitement.
- Dans une classe DAO ou service, ne jamais nommer une méthode `list`, `dict`, `set` ou `type` : elle masque le type natif dans les annotations qui suivent (`list[...]`) et casse l'import.
- Une position floutée ne protège rien si la distance servie est calculée depuis le point exact : plusieurs lectures suffisent à le retrouver. Pour qui n'a pas droit au lieu exact, distance ET filtre de rayon partent du point flouté.
