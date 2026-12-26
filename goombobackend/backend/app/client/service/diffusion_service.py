"""Moteur de diffusion d'un bara par cercles successifs (CONTRAT §4).

Cercle 1 (à la publication) : les ``first_circle_size`` admissibles les plus
proches dans le rayon initial. Cercle 2 : tous les autres admissibles dans ce
rayon. Puis un cercle par rayon d'élargissement. Après le dernier cercle le bara
passe ``open``. Tout s'arrête dès qu'il n'est plus ``broadcasting``.

Avancer d'un cercle se fait toujours sous verrou de la ligne du bara : deux
exécutions simultanées ne notifient personne deux fois (et la contrainte unique
du journal le garantit en dernier recours).
"""
from datetime import timedelta

from backend.app.client.schema.backoffice import GetDiffusionSettingDetail, UpdateDiffusionSettingParam
from backend.app.client.service import geo_service
from backend.app.client.service.notification_service import notification_service
from backend.app.client.service.tx import transaction
from backend.common.enums import JobStatus, NotificationKind
from backend.common.exception import errors
from backend.common.log import log
from backend.core.conf import settings
from backend.crud.crud_candidate import candidate_dao
from backend.crud.crud_diffusion import diffusion_dao
from backend.crud.crud_job import job_dao
from backend.database.db_postgres import async_db_session
from backend.models.diffusion_setting import DiffusionSetting
from backend.models.job import Job, JobBroadcast
from backend.utils.timezone import timezone


def _default_setting() -> UpdateDiffusionSettingParam:
    """Défauts tirés des réglages GOOMBO_DIFFUSION_* ; valeurs sûres si l'environnement est incohérent."""
    try:
        steps = [int(part) for part in settings.GOOMBO_DIFFUSION_RADIUS_STEPS.split(',') if part.strip()]
        return UpdateDiffusionSettingParam(
            first_circle_size=settings.GOOMBO_DIFFUSION_FIRST_CIRCLE,
            initial_radius_km=settings.GOOMBO_DIFFUSION_RADIUS_KM,
            circle_delay_seconds=settings.GOOMBO_DIFFUSION_DELAY_SECONDS,
            radius_steps_km=steps,
        )
    except ValueError as exc:
        log.error(f'Réglages GOOMBO_DIFFUSION_* invalides, défauts du contrat utilisés : {exc}')
        return UpdateDiffusionSettingParam(
            first_circle_size=5, initial_radius_km=5, circle_delay_seconds=300, radius_steps_km=[10, 20]
        )


def setting_detail(setting: DiffusionSetting) -> GetDiffusionSettingDetail:
    return GetDiffusionSettingDetail(
        first_circle_size=setting.first_circle_size, initial_radius_km=setting.initial_radius_km,
        circle_delay_seconds=setting.circle_delay_seconds, radius_steps_km=list(setting.radius_steps_km or []),
    )


def total_circles(setting: DiffusionSetting) -> int:
    return 2 + len(setting.radius_steps_km or [])


def _radius_for(setting: DiffusionSetting, circle: int) -> int:
    if circle <= 2:
        return setting.initial_radius_km
    return int(setting.radius_steps_km[circle - 3])


async def _broadcast(db, job: Job, targets: list[tuple[int, int, int]], circle: int) -> None:
    """Journal de diffusion et notification ``job_nearby`` pour chaque personne retenue.
    Le journal garde la distance exacte (interne) ; la notification annonce la distance au
    point flouté, comme la fiche du bara : elle ne trahit pas le lieu exact."""
    for user_id, distance, approx_distance in targets:
        db.add(JobBroadcast(job_id=job.id, user_id=user_id, circle=circle, distance_m=distance))
        await notification_service.notify(
            db, user_id=user_id, kind=NotificationKind.JOB_NEARBY, job_id=job.id,
            title='Nouveau bara près de vous',
            body=(
                f'Nouveau bara à {geo_service.format_distance(approx_distance)} : {job.title} — '
                f'{geo_service.format_amount(job.pay_amount)}'
            ),
        )


class DiffusionService:
    @staticmethod
    async def get_setting(db) -> DiffusionSetting:
        """La ligne unique de réglages, créée à la première lecture."""
        setting = await diffusion_dao.get_setting(db)
        if setting is None:
            setting = await diffusion_dao.create_setting(db, **_default_setting().model_dump())
        return setting

    @staticmethod
    async def eligible(db, job: Job, radius_km: int, now) -> list[tuple[int, int, int]]:
        """(user_id, distance exacte, distance au point flouté) en mètres, pour les goomboistes
        admissibles dans le rayon, du plus proche au plus lointain."""
        rows = await diffusion_dao.reachable(
            db, job=job, now=now, box=geo_service.bounding_box(job.latitude, job.longitude, radius_km)
        )
        limit_m = radius_km * 1000
        approx_lat, approx_lng = geo_service.blur(job.latitude, job.longitude)
        near: list[tuple[int, int, int]] = []
        for user_id, lat, lng in rows:
            distance = geo_service.haversine_m(job.latitude, job.longitude, lat, lng)
            if distance <= limit_m:
                approx = geo_service.haversine_m(approx_lat, approx_lng, lat, lng)
                near.append((user_id, int(round(distance)), int(round(approx))))
        # Déjà sélectionné sur un bara dont le créneau chevauche celui-ci : pas notifié.
        slots = await candidate_dao.accepted_slots(db, [item[0] for item in near], exclude_job_id=job.id)
        free = [
            (user_id, distance, approx) for user_id, distance, approx in near
            if not any(
                geo_service.overlaps(job.scheduled_at, job.duration_minutes, start, minutes)
                for start, minutes in slots.get(user_id, [])
            )
        ]
        return sorted(free, key=lambda item: (item[1], item[0]))

    @staticmethod
    async def run_next_circle(db, job: Job, now) -> int:
        """Diffuse le cercle suivant. La ligne du bara DOIT être verrouillée par l'appelant
        (ou tout juste créée dans sa transaction). Renvoie le nombre de personnes notifiées."""
        setting = await DiffusionService.get_setting(db)
        last = total_circles(setting)
        circle = min(job.diffusion_circle + 1, last)
        radius_km = _radius_for(setting, circle)
        targets = await DiffusionService.eligible(db, job, radius_km, now)
        if circle == 1:
            targets = targets[: setting.first_circle_size]
        await _broadcast(db, job, targets, circle)
        job.diffusion_circle = circle
        job.diffusion_radius_km = radius_km
        if circle >= last:
            job.status = JobStatus.OPEN.value
            job.next_diffusion_at = None
        else:
            job.next_diffusion_at = now + timedelta(seconds=setting.circle_delay_seconds)
        await db.flush()
        return len(targets)

    @staticmethod
    async def rebroadcast(db, job: Job, now) -> int:
        """Une place vient de se libérer (désistement ou mise à l'écart) : le bara est reproposé,
        sur son rayon courant, aux admissibles qui ne l'ont pas encore reçu. Le cercle, le statut
        et l'échéance ne changent pas. La ligne du bara DOIT être verrouillée par l'appelant."""
        open_now = (
            job.status in (JobStatus.BROADCASTING.value, JobStatus.OPEN.value)
            and job.scheduled_at > now and not job.is_hidden
        )
        if not open_now or job.diffusion_circle < 1 or job.diffusion_radius_km < 1:
            return 0
        targets = await DiffusionService.eligible(db, job, job.diffusion_radius_km, now)
        await _broadcast(db, job, targets, job.diffusion_circle)
        await db.flush()
        return len(targets)

    @staticmethod
    async def advance(*, job_id: int, force: bool = False) -> bool:
        """Avance un bara d'un cercle s'il est dû (ou tout de suite si ``force``). Idempotent."""
        async with transaction() as db:
            now = timezone.now()
            job = await job_dao.get(db, job_id, for_update=True)
            if job is None:
                if force:
                    raise errors.NotFoundError(msg='Bara introuvable.')
                return False
            if job.status != JobStatus.BROADCASTING.value:
                if force:
                    raise errors.RequestError(msg="Ce bara n'est plus en cours de diffusion.")
                return False
            if job.is_hidden:
                if force:
                    raise errors.RequestError(msg='Ce bara est masqué : réaffichez-le avant de le diffuser.')
                return False
            if job.scheduled_at <= now:
                if force:
                    raise errors.RequestError(msg='La date de ce bara est passée.')
                return False
            if not force and (job.next_diffusion_at is None or job.next_diffusion_at > now):
                return False  # déjà avancé par une autre exécution
            await DiffusionService.run_next_circle(db, job, now)
            return True

    @staticmethod
    async def tick() -> None:
        """Tâche périodique : un cercle de plus pour chaque bara dont l'échéance est passée."""
        async with async_db_session() as db:
            due = await job_dao.due_diffusion_ids(db, timezone.now())
        for job_id in due:
            try:
                await DiffusionService.advance(job_id=job_id)
            except Exception:  # noqa: BLE001 - un bara en échec ne bloque pas les autres
                log.exception(f'Diffusion du bara {job_id} en échec')


diffusion_service: DiffusionService = DiffusionService()
