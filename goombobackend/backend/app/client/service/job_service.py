"""Les bara : publication, lecture, modification, démarrage, fin, annulation, expiration.

Règles tenues ici (et pas seulement par l'interface) :
- le lieu exact (adresse, latitude, longitude) ne sort que vers le donneur et les
  goomboistes qui ont pris le bara ; pour tous les autres, la position est floutée
  et la distance COMME le filtre de rayon partent de ce point flouté, jamais du
  point exact : plusieurs lectures ne permettent pas de retrouver le lieu ;
- le cycle : ``broadcasting``/``open``/``assigned`` → ``in_progress`` (le goombosend
  démarre) → ``completed`` (il termine, ou clôture automatique) ; annulation
  possible jusqu'à la fin ;
- « candidatures ouvertes » est calculé à la lecture (statut, date, masquage) ;
- un bara masqué n'est visible que de son donneur et de ceux qui l'ont accepté ;
- « le donneur » est ``owner_id`` : on compare l'identifiant, jamais un rôle.
"""
import re

from datetime import timedelta

from backend.app.client.schema.common import Paged
from backend.app.client.schema.job import (
    CancelJobParam,
    CreateJobParam,
    GetJobDetail,
    GetJobDiffusionDetail,
    GetJobLocationDetail,
    GetJobPhotoDetail,
    GetJobSummaryDetail,
    UpdateJobParam,
)
from backend.app.client.service import geo_service, storage_service
from backend.app.client.service.catalog_service import category_detail, job_type_detail, skill_detail
from backend.app.client.service.diffusion_service import diffusion_service
from backend.app.client.service.notification_service import notification_service
from backend.app.client.service.tx import transaction
from backend.app.client.service.profile_service import owner_card, read_photo
from backend.app.client.service.review_service import pending_for_jobs
from backend.common.enums import CandidateStatus, JobStatus, NotificationKind
from backend.common.exception import errors
from backend.common.log import log
from backend.common.security.permissions import is_admin
from backend.core.conf import settings
from backend.crud.crud_candidate import candidate_dao
from backend.crud.crud_diffusion import diffusion_dao
from backend.crud.crud_job import job_dao
from backend.crud.crud_job_category import job_category_dao
from backend.crud.crud_job_type import job_type_dao
from backend.crud.crud_skill import skill_dao
from backend.crud.paging import fetch_page
from backend.database.db_postgres import async_db_session
from backend.models.job import Job
from backend.utils.timezone import timezone

ADMIN_REFUSAL = "Les comptes administrateurs n'utilisent pas cette fonction."
NOT_FOUND = 'Bara introuvable.'
MAX_SCHEDULE_DAYS = 60
NEARBY_LIMIT = 100
_OPEN_STATUSES = (JobStatus.BROADCASTING.value, JobStatus.OPEN.value)
# Annulable jusqu'à la fin, comme une course.
_CANCELLABLE = (
    JobStatus.BROADCASTING.value, JobStatus.OPEN.value, JobStatus.ASSIGNED.value, JobStatus.IN_PROGRESS.value,
)
_STARTABLE = (JobStatus.BROADCASTING.value, JobStatus.OPEN.value, JobStatus.ASSIGNED.value)
# Marge de la boîte englobante : le point flouté est à moins de 400 m du point exact.
_BLUR_MARGIN_KM = 1
# Champs qui engagent les personnes qui ont pris le bara : figés dès la première acceptation.
_LOCKED_AFTER_SELECTION = ('pay_amount', 'pay_unit', 'scheduled_at', 'duration_minutes', 'latitude', 'longitude')
_NULLABLE = ('address', 'required_skill_id', 'job_type_id')
_PHOTO_FOLDER = 'job'


def applications_open(job: Job, now) -> bool:
    """« Candidatures ouvertes » (CONTRAT §3)."""
    return job.status in _OPEN_STATUSES and job.scheduled_at > now and not job.is_hidden


def places_left(job: Job) -> int:
    return max(0, job.workers_needed - job.accepted_count)


def can_start(job: Job) -> bool:
    return job.status in _STARTABLE and job.accepted_count >= 1


def slot_end(job: Job):
    return job.scheduled_at + timedelta(minutes=job.duration_minutes)


def viewer_distance(job: Job, point: tuple[float, float], *, exact: bool) -> float:
    """Distance (mètres) entre un point et le bara, tel que le lecteur a le droit de le voir :
    depuis le lieu exact pour le donneur et ceux qui ont pris le bara, depuis le point
    flouté pour tous les autres."""
    lat, lng = (job.latitude, job.longitude) if exact else geo_service.blur(job.latitude, job.longitude)
    return geo_service.haversine_m(point[0], point[1], lat, lng)


def _sees_exact(job: Job, viewer_id: int, my_status: str | None) -> bool:
    return job.owner_id == viewer_id or my_status == CandidateStatus.ACCEPTED.value


def photo_urls(job: Job) -> list[str]:
    return [storage_service.media_path(key) for key in (job.photos or [])]


def _own_photo_key(user_id: int):
    """Une clé de photo n'est utilisable que par celui qui l'a téléversée : son identifiant
    fait partie de la clé générée par le serveur."""
    return re.compile(rf'^{_PHOTO_FOLDER}/{int(user_id)}/[0-9a-f]{{32}}\.(jpg|png|webp)$')


def _check_photos(user_id: int, keys: list[str]) -> list[str]:
    unique = list(dict.fromkeys(keys))
    if len(unique) > settings.GOOMBO_JOB_MAX_PHOTOS:
        raise errors.RequestError(msg=f'{settings.GOOMBO_JOB_MAX_PHOTOS} photos au plus par bara.')
    pattern = _own_photo_key(user_id)
    if any(not isinstance(key, str) or not pattern.match(key) for key in unique):
        raise errors.RequestError(msg="Une des photos n'a pas été envoyée depuis votre compte.")
    return unique


def _check_schedule(scheduled_at, now) -> None:
    if scheduled_at <= now:
        raise errors.RequestError(msg='La date du bara doit être dans le futur.')
    if scheduled_at > now + timedelta(days=MAX_SCHEDULE_DAYS):
        raise errors.RequestError(msg=f'La date du bara ne peut pas dépasser {MAX_SCHEDULE_DAYS} jours.')


async def _check_category(db, category_id: int) -> None:
    category = await job_category_dao.get(db, category_id)
    if category is None or not category.is_active:
        raise errors.RequestError(msg="Cette catégorie n'est pas disponible.")


async def _check_job_type(db, job_type_id: int | None, category_id: int) -> None:
    if job_type_id is None:
        return
    job_type = await job_type_dao.get(db, job_type_id)
    if job_type is None or not job_type.is_active:
        raise errors.RequestError(msg="Ce type de bara n'est plus proposé.")
    if job_type.category_id != category_id:
        raise errors.RequestError(msg="Ce type de bara n'appartient pas à cette catégorie.")


async def _check_skill(db, skill_id: int | None) -> None:
    if skill_id is None:
        return
    skill = await skill_dao.get(db, skill_id)
    if skill is None or not skill.is_active:
        raise errors.RequestError(msg="Cette compétence n'est pas disponible.")


async def summaries(
    db, jobs: list[Job], viewer, *, point: tuple[float, float] | None = None, now=None
) -> list[GetJobSummaryDetail]:
    """Résumés d'une liste de bara pour un lecteur donné, en un nombre fixe de requêtes."""
    now = now or timezone.now()
    categories = await job_category_dao.get_map(db, [j.category_id for j in jobs])
    mine = await candidate_dao.status_map(db, viewer.id, [j.id for j in jobs])
    result = []
    for job in jobs:
        approx_lat, approx_lng = geo_service.blur(job.latitude, job.longitude)
        distance = None
        if point is not None:
            distance = geo_service.served_distance(
                viewer_distance(job, point, exact=_sees_exact(job, viewer.id, mine.get(job.id)))
            )
        result.append(GetJobSummaryDetail(
            id=job.id, title=job.title, category=category_detail(categories[job.category_id]),
            pay_amount=job.pay_amount, pay_unit=job.pay_unit, duration_minutes=job.duration_minutes,
            workers_needed=job.workers_needed, places_left=places_left(job), scheduled_at=job.scheduled_at,
            commune=job.commune, quartier=job.quartier, approx_latitude=approx_lat, approx_longitude=approx_lng,
            distance_m=distance, status=job.status, is_hidden=job.is_hidden,
            cover_url=storage_service.media_path(job.photos[0]) if job.photos else None,
            candidates_count=job.candidates_count, created_time=job.created_time,
            is_mine=job.owner_id == viewer.id, my_candidate_status=mine.get(job.id),
            applications_open=applications_open(job, now),
        ))
    return result


async def detail(db, job: Job, viewer, *, point: tuple[float, float] | None = None) -> GetJobDetail:
    summary = (await summaries(db, [job], viewer, point=point))[0]
    is_owner = job.owner_id == viewer.id
    selected = summary.my_candidate_status == CandidateStatus.ACCEPTED.value  # j'ai pris ce bara
    required_skill = await skill_dao.get(db, job.required_skill_id) if job.required_skill_id else None
    job_type = await job_type_dao.get(db, job.job_type_id) if job.job_type_id else None
    return GetJobDetail(
        **summary.model_dump(),
        description=job.description,
        photo_urls=photo_urls(job),
        required_skill=skill_detail(required_skill) if required_skill else None,
        job_type=job_type_detail(job_type) if job_type else None,
        started_at=job.started_at,
        completed_at=job.completed_at,
        can_start=is_owner and can_start(job),
        can_complete=is_owner and job.status == JobStatus.IN_PROGRESS.value,
        can_cancel=is_owner and job.status in _CANCELLABLE,
        pending_reviews=await pending_for_jobs(db, viewer.id, [job]),
        owner=await owner_card(db, job.owner_id),
        cancel_reason=job.cancel_reason,
        # Le motif de masquage ne regarde que le donneur.
        hidden_reason=job.hidden_reason if is_owner else None,
        # Lieu exact : le donneur et les goomboistes qui ont pris le bara. Personne d'autre, administrateur compris.
        location=GetJobLocationDetail(
            address=job.address, latitude=job.latitude, longitude=job.longitude
        ) if (is_owner or selected) else None,
        diffusion=GetJobDiffusionDetail(
            circle=job.diffusion_circle, radius_km=job.diffusion_radius_km,
            notified_count=await diffusion_dao.notified_count(db, job.id), next_at=job.next_diffusion_at,
        ) if is_owner else None,
    )


async def get_visible(db, pk: int, viewer, *, for_update: bool = False) -> Job:
    """Le bara s'il existe et que le lecteur peut le voir ; 404 sinon (un bara masqué
    n'existe pas pour ceux qui ne sont ni son donneur ni ses candidats)."""
    job = await job_dao.get(db, pk, for_update=for_update)
    if job is None:
        raise errors.NotFoundError(msg=NOT_FOUND)
    if job.is_hidden and job.owner_id != viewer.id:
        if await candidate_dao.get_for(db, job.id, viewer.id) is None:
            raise errors.NotFoundError(msg=NOT_FOUND)
    return job


async def get_owned(db, pk: int, user, *, for_update: bool = True) -> Job:
    """Le bara, pour son donneur seulement (403 pour tout autre, administrateur compris)."""
    job = await get_visible(db, pk, user, for_update=for_update)
    if job.owner_id != user.id:
        raise errors.ForbiddenError(msg='Seul le donneur de ce bara peut faire cela.')
    return job


async def notify_team(db, job: Job, *, kind: NotificationKind, title: str, body: str) -> None:
    """Prévient les goomboistes qui ont pris le bara (``accepted``)."""
    for user_id in await candidate_dao.accepted_user_ids(db, job.id):
        await notification_service.notify(db, user_id=user_id, kind=kind, title=title, body=body, job_id=job.id)


class JobService:
    @staticmethod
    async def nearby(
        *, user, lat: float, lng: float, radius_km: int, category_id: int | None
    ) -> list[GetJobSummaryDetail]:
        async with async_db_session() as db:
            now = timezone.now()
            jobs = await job_dao.open_in_box(
                db, now=now, box=geo_service.bounding_box(lat, lng, radius_km + _BLUR_MARGIN_KM),
                category_id=category_id,
            )
            mine = await candidate_dao.status_map(db, user.id, [job.id for job in jobs])
            limit_m = radius_km * 1000
            # Le rayon se mesure depuis le point que le lecteur a le droit de voir (flouté, sauf
            # pour le donneur et ceux qui ont pris le bara) : le filtre ne trahit pas le lieu exact.
            ranked = sorted(
                (
                    (
                        viewer_distance(job, (lat, lng), exact=_sees_exact(job, user.id, mine.get(job.id))),
                        job.id, job,
                    )
                    for job in jobs
                ),
                key=lambda item: (item[0], item[1]),
            )
            kept = [job for distance, _, job in ranked if distance <= limit_m][:NEARBY_LIMIT]
            return await summaries(db, kept, user, point=(lat, lng), now=now)

    @staticmethod
    async def search(
        *, user, q: str | None, category_id: int | None, commune: str | None, pay_min: int | None,
        sort: str, point: tuple[float, float] | None, page: int, size: int,
    ) -> Paged[GetJobSummaryDetail]:
        async with async_db_session() as db:
            now = timezone.now()
            stmt = job_dao.search_open(
                now=now, q=q, category_id=category_id, commune=commune, pay_min=pay_min, sort=sort
            )
            jobs, total = await fetch_page(db, stmt, page, size)
            items = await summaries(db, jobs, user, point=point, now=now)
            return Paged[GetJobSummaryDetail].of(items, total, page, size)

    @staticmethod
    async def mine(*, user, status: str | None, page: int, size: int) -> Paged[GetJobSummaryDetail]:
        async with async_db_session() as db:
            jobs, total = await fetch_page(db, job_dao.mine(owner_id=user.id, status=status), page, size)
            return Paged[GetJobSummaryDetail].of(await summaries(db, jobs, user), total, page, size)

    @staticmethod
    async def upload_photo(*, user, file) -> GetJobPhotoDetail:
        if is_admin(user):
            raise errors.ForbiddenError(msg=ADMIN_REFUSAL)
        content, ext = await read_photo(file)
        key = await storage_service.store_public(_PHOTO_FOLDER, user.id, content, ext)
        return GetJobPhotoDetail(key=key, url=storage_service.media_path(key))

    @staticmethod
    async def create(*, user, obj: CreateJobParam) -> GetJobDetail:
        if is_admin(user):
            raise errors.ForbiddenError(msg=ADMIN_REFUSAL)
        async with transaction() as db:
            now = timezone.now()
            _check_schedule(obj.scheduled_at, now)
            await _check_category(db, obj.category_id)
            await _check_job_type(db, obj.job_type_id, obj.category_id)
            await _check_skill(db, obj.required_skill_id)
            photos = _check_photos(user.id, obj.photos)
            job = Job(
                owner_id=user.id, category_id=obj.category_id, job_type_id=obj.job_type_id,
                title=obj.title, description=obj.description,
                pay_amount=obj.pay_amount, pay_unit=obj.pay_unit, duration_minutes=obj.duration_minutes,
                workers_needed=obj.workers_needed, scheduled_at=obj.scheduled_at, commune=obj.commune,
                quartier=obj.quartier, latitude=obj.latitude, longitude=obj.longitude,
                required_skill_id=obj.required_skill_id, address=obj.address, photos=photos,
                status=JobStatus.BROADCASTING.value,
            )
            db.add(job)
            await db.flush()
            await db.refresh(job)
            # Cercle 1 dans la transaction de publication : le bara n'existe pas sans sa diffusion.
            await diffusion_service.run_next_circle(db, job, now)
            return await detail(db, job, user)

    @staticmethod
    async def get(*, pk: int, user, point: tuple[float, float] | None) -> GetJobDetail:
        async with async_db_session() as db:
            job = await get_visible(db, pk, user)
            return await detail(db, job, user, point=point)

    @staticmethod
    async def update(*, pk: int, user, obj: UpdateJobParam) -> GetJobDetail:
        async with transaction() as db:
            now = timezone.now()
            job = await get_owned(db, pk, user)
            if job.status not in _OPEN_STATUSES:
                raise errors.RequestError(msg='Ce bara ne peut plus être modifié.')
            sent = obj.model_dump(exclude_unset=True)
            # Un champ obligatoire envoyé à null est ignoré ; adresse et compétence peuvent être vidées.
            changes = {
                field: value for field, value in sent.items()
                if (value is not None or field in _NULLABLE) and getattr(job, field) != value
            }
            if not changes:
                return await detail(db, job, user)
            if job.accepted_count > 0 and any(field in changes for field in _LOCKED_AFTER_SELECTION):
                raise errors.RequestError(
                    msg='Des personnes ont déjà pris ce bara : annulez et republiez pour changer ces informations.'
                )
            if 'workers_needed' in changes and changes['workers_needed'] < job.accepted_count:
                raise errors.RequestError(
                    msg=f'{job.accepted_count} personne(s) ont déjà pris ce bara : le nombre de places ne peut pas être inférieur.'
                )
            if 'scheduled_at' in changes:
                _check_schedule(changes['scheduled_at'], now)
            if 'category_id' in changes:
                await _check_category(db, changes['category_id'])
            if 'category_id' in changes or changes.get('job_type_id') is not None:
                await _check_job_type(
                    db, changes.get('job_type_id', job.job_type_id), changes.get('category_id', job.category_id)
                )
            if changes.get('required_skill_id') is not None:
                await _check_skill(db, changes['required_skill_id'])
            if 'photos' in changes:
                changes['photos'] = _check_photos(user.id, changes['photos'])
            for field, value in changes.items():
                setattr(job, field, value)
            # Places ramenées au nombre de personnes déjà prises : le bara est complet.
            if job.accepted_count > 0 and places_left(job) == 0:
                job.status = JobStatus.ASSIGNED.value
                job.next_diffusion_at = None
            await db.flush()
            await notify_team(
                db, job, kind=NotificationKind.JOB_UPDATED, title='Bara modifié',
                body=f'« {job.title} » a été modifié par le donneur. Vérifiez les informations.',
            )
            return await detail(db, job, user)

    @staticmethod
    async def cancel(*, pk: int, user, obj: CancelJobParam) -> GetJobDetail:
        async with transaction() as db:
            job = await get_owned(db, pk, user)
            if job.status == JobStatus.CANCELLED.value:
                return await detail(db, job, user)  # idempotent
            if job.status not in _CANCELLABLE:
                raise errors.RequestError(msg='Ce bara ne peut plus être annulé.')
            job.status = JobStatus.CANCELLED.value
            job.cancel_reason = obj.reason
            job.cancelled_at = timezone.now()
            job.next_diffusion_at = None
            await db.flush()
            await notify_team(
                db, job, kind=NotificationKind.JOB_CANCELLED, title='Bara annulé',
                body=f'« {job.title} » a été annulé par le donneur. Motif : {obj.reason}',
            )
            return await detail(db, job, user)

    @staticmethod
    async def start(*, pk: int, user) -> GetJobDetail:
        """« Démarrer le bara » : il passe en cours, les places restantes sont fermées."""
        async with transaction() as db:
            job = await get_owned(db, pk, user)
            if job.status == JobStatus.IN_PROGRESS.value:
                return await detail(db, job, user)  # idempotent
            if job.status not in _STARTABLE:
                raise errors.RequestError(msg='Ce bara ne peut plus être démarré.')
            # Recompté sous verrou : une acceptation ou un désistement simultané ne fausse pas le départ.
            job.accepted_count = await candidate_dao.accepted_count(db, job.id)
            job.candidates_count = job.accepted_count
            if job.accepted_count < 1:
                raise errors.RequestError(msg="Personne n'a encore pris ce bara.")
            job.status = JobStatus.IN_PROGRESS.value
            job.started_at = timezone.now()
            job.next_diffusion_at = None
            await db.flush()
            await notify_team(
                db, job, kind=NotificationKind.JOB_STARTED, title='Le bara commence',
                body=f'« {job.title} » a commencé. Bon bara !',
            )
            return await detail(db, job, user)

    @staticmethod
    async def complete(*, pk: int, user) -> GetJobDetail:
        """« Terminer » : le bara est clos, chacun peut donner son avis."""
        async with transaction() as db:
            job = await get_owned(db, pk, user)
            if job.status == JobStatus.COMPLETED.value:
                return await detail(db, job, user)  # idempotent
            if job.status != JobStatus.IN_PROGRESS.value:
                raise errors.RequestError(msg="Ce bara n'est pas en cours.")
            await _complete(db, job, timezone.now())
            return await detail(db, job, user)

    @staticmethod
    async def expiry_tick() -> None:
        """Tâche périodique, idempotente (chaque bara est relu sous verrou) :
        - encore ouvert, date passée, personne ne l'a pris → ``expired`` ;
        - des personnes l'ont pris mais il n'a jamais été démarré → ``expired``
          ``GOOMBO_AUTOCOMPLETE_HOURS`` après la fin du créneau ;
        - en cours → ``completed`` après ce même délai."""
        async with async_db_session() as db:
            overdue = await job_dao.overdue_ids(db, timezone.now())
        for job_id in overdue:
            try:
                async with transaction() as db:
                    job = await job_dao.get(db, job_id, for_update=True)
                    if job is not None:
                        await _settle_overdue(db, job, timezone.now())
            except Exception:  # noqa: BLE001 - un bara en échec ne bloque pas les autres
                log.exception(f'Échéance du bara {job_id} en échec')


async def _complete(db, job: Job, now, *, automatic: bool = False) -> None:
    job.status = JobStatus.COMPLETED.value
    job.completed_at = now
    job.next_diffusion_at = None
    await db.flush()
    body = (
        f'« {job.title} » a été clos automatiquement. Donnez votre avis.' if automatic
        else f'« {job.title} » est terminé. Donnez votre avis.'
    )
    for user_id in [job.owner_id, *await candidate_dao.accepted_user_ids(db, job.id)]:
        await notification_service.notify(
            db, user_id=user_id, kind=NotificationKind.JOB_COMPLETED, job_id=job.id,
            title='Bara terminé : donnez votre avis', body=body,
        )


async def _settle_overdue(db, job: Job, now) -> None:
    """Ce que le temps fait à un bara dont la date est passée (ligne verrouillée par l'appelant)."""
    if job.scheduled_at > now:
        return
    stale = slot_end(job) + timedelta(hours=settings.GOOMBO_AUTOCOMPLETE_HOURS) <= now
    if job.status == JobStatus.IN_PROGRESS.value:
        if stale:
            await _complete(db, job, now, automatic=True)
        return
    if job.status not in _STARTABLE:
        return
    taken = await candidate_dao.accepted_count(db, job.id)
    if taken > 0 and not stale:
        # Des goomboistes l'ont pris : le goombosend peut encore le démarrer, même en retard.
        return
    job.status = JobStatus.EXPIRED.value
    job.next_diffusion_at = None
    await db.flush()
    if taken > 0:
        body = f"« {job.title} » a expiré : il n'a pas été démarré."
        await notify_team(db, job, kind=NotificationKind.JOB_EXPIRED, title='Bara expiré', body=body)
    else:
        body = f"« {job.title} » a expiré : sa date est passée sans que personne ne le prenne."
    await notification_service.notify(
        db, user_id=job.owner_id, kind=NotificationKind.JOB_EXPIRED, job_id=job.id, title='Bara expiré', body=body,
    )


job_service: JobService = JobService()
