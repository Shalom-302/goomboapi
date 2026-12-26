"""Profils : le mien, et la fiche publique des autres membres.

Le téléphone n'est jamais servi à un autre utilisateur : ``public_cards`` ne le
lit même pas.
"""
from backend.app.client.schema.profile import (
    GetMyProfileDetail,
    GetOwnerCardDetail,
    GetPublicProfileDetail,
    UpdateMyProfileParam,
)
from backend.app.client.service import storage_service
from backend.app.client.service.catalog_service import skill_detail
from backend.app.client.service.tx import transaction
from backend.common.exception import errors
from backend.core.conf import settings
from backend.crud.crud_availability import availability_dao
from backend.crud.crud_candidate import candidate_dao
from backend.crud.crud_job import job_dao
from backend.crud.crud_profile import profile_dao
from backend.crud.crud_review import review_dao
from backend.crud.crud_skill import skill_dao
from backend.database.db_postgres import async_db_session
from backend.database.db_redis import redis_client
from backend.models.profile import UserProfile
from backend.utils.timezone import timezone

PHOTO_MAX_BYTES = 5 * 1024 * 1024
_DEFAULT_NAME = 'Membre GOOMBO'


def display_name(full_name: str | None) -> str:
    return (full_name or '').strip() or _DEFAULT_NAME


def photo_url(key: str | None) -> str | None:
    return storage_service.media_path(key) if key else None


async def read_photo(file) -> tuple[bytes, str]:
    """Photo envoyée par un membre : jpeg, png ou webp, 5 Mo au plus (signature réelle contrôlée)."""
    content, ext = await storage_service.read_upload(file, storage_service.PHOTO_TYPES, 'une photo JPEG, PNG ou WebP')
    if len(content) > PHOTO_MAX_BYTES:
        raise errors.RequestError(msg='Photo trop volumineuse (5 Mo maximum).')
    return content, ext


async def reputation_map(db, user_ids: list[int]) -> dict[int, dict]:
    """Réputation de chaque membre, calculée à la lecture : ``rating_avg`` (une décimale,
    null sans avis : « Nouveau », jamais « 0 »), ``rating_count``, ``jobs_done``."""
    stats = await review_dao.stats_map(db, user_ids)
    done = await candidate_dao.jobs_done_map(db, user_ids)
    result = {}
    for user_id in set(user_ids):
        avg, count = stats.get(user_id, (None, 0))
        result[user_id] = {
            'rating_avg': round(avg, 1) if avg is not None else None,
            'rating_count': count,
            'jobs_done': done.get(user_id, 0),
        }
    return result


async def _ensure_profile(db, user_id: int) -> UserProfile:
    profile = await profile_dao.get(db, user_id)
    if profile is None:
        # Verrou sur le compte : deux premières lectures simultanées ne créent qu'un profil.
        await profile_dao.lock_user(db, user_id)
        profile = await profile_dao.get(db, user_id)
        if profile is None:
            profile = UserProfile(user_id=user_id)
            db.add(profile)
            await db.flush()
    return profile


async def _my_detail(db, user_id: int) -> GetMyProfileDetail:
    profile = await _ensure_profile(db, user_id)
    row = (await profile_dao.users_map(db, [user_id]))[user_id]
    skills = (await skill_dao.for_users(db, [user_id]))[user_id]
    return GetMyProfileDetail(
        id=user_id, full_name=display_name(row.full_name), phone=row.phone,
        photo_url=photo_url(profile.photo_key), commune=profile.commune, quartier=profile.quartier,
        bio=profile.bio, skills=[skill_detail(s) for s in skills], member_since=row.join_time,
        jobs_published=(await job_dao.published_count_map(db, [user_id])).get(user_id, 0),
        candidatures_accepted=(await candidate_dao.accepted_count_map(db, [user_id])).get(user_id, 0),
        **(await reputation_map(db, [user_id]))[user_id],
    )


async def public_cards(db, user_ids: list[int]) -> dict[int, GetPublicProfileDetail]:
    """Fiches publiques de plusieurs membres en un nombre fixe de requêtes. Jamais de téléphone."""
    ids = list(dict.fromkeys(user_ids))
    if not ids:
        return {}
    users = await profile_dao.users_map(db, ids)
    profiles = await profile_dao.get_map(db, ids)
    skills = await skill_dao.for_users(db, ids)
    published = await job_dao.published_count_map(db, ids)
    accepted = await candidate_dao.accepted_count_map(db, ids)
    available = await availability_dao.available_user_ids(db, ids, timezone.now())
    reputation = await reputation_map(db, ids)
    cards: dict[int, GetPublicProfileDetail] = {}
    for user_id in ids:
        row = users.get(user_id)
        if row is None:
            continue
        profile = profiles.get(user_id)
        cards[user_id] = GetPublicProfileDetail(
            id=user_id, full_name=display_name(row.full_name),
            photo_url=photo_url(profile.photo_key) if profile else None,
            commune=profile.commune if profile else None,
            quartier=profile.quartier if profile else None,
            bio=profile.bio if profile else None,
            skills=[skill_detail(s) for s in skills.get(user_id, [])],
            member_since=row.join_time,
            jobs_published=published.get(user_id, 0),
            candidatures_accepted=accepted.get(user_id, 0),
            is_available=user_id in available,
            **reputation[user_id],
        )
    return cards


async def owner_card(db, owner_id: int) -> GetOwnerCardDetail:
    row = (await profile_dao.users_map(db, [owner_id])).get(owner_id)
    profile = await profile_dao.get(db, owner_id)
    reputation = (await reputation_map(db, [owner_id]))[owner_id]
    return GetOwnerCardDetail(
        id=owner_id, full_name=display_name(row.full_name if row else None),
        photo_url=photo_url(profile.photo_key) if profile else None,
        commune=profile.commune if profile else None,
        member_since=row.join_time if row else timezone.now(),
        jobs_published=(await job_dao.published_count_map(db, [owner_id])).get(owner_id, 0),
        rating_avg=reputation['rating_avg'], rating_count=reputation['rating_count'],
    )


async def party_cards(db, user_ids: list[int]) -> dict[int, dict]:
    """Nom et photo de plusieurs membres (auteur d'un avis, personne à noter)."""
    users = await profile_dao.users_map(db, user_ids)
    profiles = await profile_dao.get_map(db, user_ids)
    return {
        user_id: {
            'id': user_id,
            'full_name': display_name(users[user_id].full_name if user_id in users else None),
            'photo_url': photo_url(profiles[user_id].photo_key) if user_id in profiles else None,
        }
        for user_id in set(user_ids)
    }


class ProfileService:
    @staticmethod
    async def get_me(*, user) -> GetMyProfileDetail:
        async with transaction() as db:
            return await _my_detail(db, user.id)

    @staticmethod
    async def update_me(*, user, obj: UpdateMyProfileParam) -> GetMyProfileDetail:
        async with transaction() as db:
            await profile_dao.lock_user(db, user.id)
            profile = await _ensure_profile(db, user.id)
            if obj.skill_ids:
                known = {s.id for s in await skill_dao.get_many(db, obj.skill_ids) if s.is_active}
                if set(obj.skill_ids) - known:
                    raise errors.RequestError(msg="Une des compétences choisies n'existe pas ou n'est plus proposée.")
            await skill_dao.replace_for_user(db, user.id, obj.skill_ids)
            profile.commune = obj.commune
            profile.quartier = obj.quartier
            profile.bio = obj.bio
            await profile_dao.set_full_name(db, user.id, obj.full_name)
            detail = await _my_detail(db, user.id)
        # Le middleware d'authentification garde l'utilisateur (et son nom) en cache.
        await redis_client.delete(f'{settings.JWT_USER_REDIS_PREFIX}:{user.x_id}')
        return detail

    @staticmethod
    async def set_photo(*, user, file) -> GetMyProfileDetail:
        content, ext = await read_photo(file)
        key = await storage_service.store_public('profile', user.id, content, ext)
        async with transaction() as db:
            profile = await _ensure_profile(db, user.id)
            previous = profile.photo_key
            profile.photo_key = key
            detail = await _my_detail(db, user.id)
        if previous and previous != key:
            await storage_service.delete_public(previous)
        return detail

    @staticmethod
    async def get_public(*, user_id: int) -> GetPublicProfileDetail:
        async with async_db_session() as db:
            row = (await profile_dao.users_map(db, [user_id])).get(user_id)
            # Compte inconnu ou désactivé : même réponse, on ne révèle pas lequel.
            if row is None or not row.status:
                raise errors.NotFoundError(msg='Profil introuvable.')
            return (await public_cards(db, [user_id]))[user_id]


profile_service: ProfileService = ProfileService()
