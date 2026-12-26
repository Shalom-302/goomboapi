"""Prendre un bara : premier arrivé, premier pris, comme pour une course de VTC.

« J'accepte ce bara » donne la place tout de suite s'il en reste une. Le donneur
ne trie pas de candidatures ; il peut seulement écarter quelqu'un, ce qui rouvre
la place. Toute écriture verrouille d'abord la ligne du bara
(``SELECT ... FOR UPDATE``) et recompte les places sous ce verrou : deux
acceptations simultanées ne dépassent jamais ``workers_needed``.
"""
from backend.app.client.schema.candidate import (
    ApplyJobParam,
    GetCandidateCardDetail,
    GetCandidateDetail,
    GetMyCandidateDetail,
    ReleaseCandidateParam,
)
from backend.app.client.schema.common import Paged
from backend.app.client.service import geo_service
from backend.app.client.service.diffusion_service import diffusion_service
from backend.app.client.service.job_service import (
    ADMIN_REFUSAL,
    applications_open,
    get_owned,
    get_visible,
    places_left,
    summaries,
)
from backend.app.client.service.notification_service import notification_service
from backend.app.client.service.profile_service import display_name, public_cards
from backend.app.client.service.tx import transaction
from backend.common.enums import AvailabilityStatus, CandidateStatus, JobStatus, NotificationKind
from backend.common.exception import errors
from backend.common.security.permissions import is_admin
from backend.crud.crud_availability import availability_dao
from backend.crud.crud_candidate import candidate_dao
from backend.crud.crud_job import job_dao
from backend.crud.crud_profile import profile_dao
from backend.crud.paging import fetch_page
from backend.database.db_postgres import async_db_session
from backend.models.job import Job, JobCandidate
from backend.utils.timezone import timezone

_ACCEPTED = CandidateStatus.ACCEPTED.value
_REJECTED = CandidateStatus.REJECTED.value
_WITHDRAWN = CandidateStatus.WITHDRAWN.value
# Une fois démarré (ou terminé), l'équipe ne change plus.
_STARTED = (JobStatus.IN_PROGRESS.value, JobStatus.COMPLETED.value)


def candidate_detail(candidate: JobCandidate) -> GetCandidateDetail:
    return GetCandidateDetail(
        id=candidate.id, job_id=candidate.job_id, status=candidate.status,
        distance_m=geo_service.served_distance(candidate.distance_m),
        created_time=candidate.created_time, decided_at=candidate.decided_at,
    )


async def _card(db, candidate: JobCandidate) -> GetCandidateCardDetail:
    cards = await public_cards(db, [candidate.user_id])
    return GetCandidateCardDetail(**candidate_detail(candidate).model_dump(), user=cards[candidate.user_id])


async def _refresh_counts(db, job: Job) -> None:
    """Recompte les places prises (ligne du bara verrouillée par l'appelant).
    ``candidates_count`` est égal à ``accepted_count`` en passe 1."""
    await db.flush()
    job.accepted_count = await candidate_dao.accepted_count(db, job.id)
    job.candidates_count = job.accepted_count


def _reopen_if_freed(job: Job, now) -> None:
    """Une place se libère sur un bara complet : il rouvre, si sa date est encore à venir."""
    if job.status == JobStatus.ASSIGNED.value and places_left(job) > 0 and job.scheduled_at > now:
        job.status = JobStatus.OPEN.value


async def _busy(db, user_id: int, job: Job) -> bool:
    """Le membre a déjà pris un autre bara dont le créneau chevauche celui-ci."""
    slots = (await candidate_dao.accepted_slots(db, [user_id], exclude_job_id=job.id)).get(user_id, [])
    return any(
        geo_service.overlaps(job.scheduled_at, job.duration_minutes, start, minutes) for start, minutes in slots
    )


async def _distance_to(db, job: Job, user_id: int, obj: ApplyJobParam, now) -> int | None:
    """Distance au lieu de travail : depuis la position de la session de disponibilité,
    sinon depuis celle envoyée avec l'acceptation (non conservée), sinon inconnue."""
    session = await availability_dao.get_active(db, user_id)
    if (
        session is not None and session.status == AvailabilityStatus.ACTIVE.value
        and session.expires_at > now and session.latitude is not None and session.longitude is not None
    ):
        origin = (session.latitude, session.longitude)
    elif obj.latitude is not None and obj.longitude is not None:
        origin = (obj.latitude, obj.longitude)
    else:
        return None
    return int(round(geo_service.haversine_m(origin[0], origin[1], job.latitude, job.longitude)))


class CandidateService:
    @staticmethod
    async def apply(*, pk: int, user, obj: ApplyJobParam) -> GetCandidateDetail:
        """« J'accepte ce bara » : pris immédiatement s'il reste une place."""
        if is_admin(user):
            raise errors.ForbiddenError(msg=ADMIN_REFUSAL)
        async with transaction() as db:
            now = timezone.now()
            job = await get_visible(db, pk, user, for_update=True)  # verrouille la ligne du bara
            if job.owner_id == user.id:
                raise errors.RequestError(msg='Vous ne pouvez pas accepter votre propre bara.')
            candidate = await candidate_dao.get_for(db, job.id, user.id)
            if candidate is not None and candidate.status == _ACCEPTED:
                return candidate_detail(candidate)  # idempotent
            if candidate is not None and candidate.status == _REJECTED:
                raise errors.RequestError(msg='Le donneur ne vous a pas retenu pour ce bara.')
            # Recompté sous verrou : deux acceptations simultanées ne dépassent jamais workers_needed.
            await _refresh_counts(db, job)
            if job.status == JobStatus.ASSIGNED.value or (
                job.status in (JobStatus.BROADCASTING.value, JobStatus.OPEN.value) and places_left(job) <= 0
            ):
                raise errors.RequestError(msg="Trop tard, ce bara vient d'être pris.")
            if not applications_open(job, now):
                raise errors.RequestError(msg="Ce bara n'est plus proposé.")
            owner = (await profile_dao.users_map(db, [job.owner_id])).get(job.owner_id)
            if owner is None or not owner.status:  # goombosend suspendu : son bara ne se prend plus
                raise errors.RequestError(msg="Ce bara n'est plus disponible.")
            # Verrou sur le compte, après celui du bara : deux acceptations simultanées du même
            # membre sur deux bara passent l'une après l'autre, la seconde voit le créneau pris.
            await profile_dao.lock_user(db, user.id)
            if await _busy(db, user.id, job):
                raise errors.RequestError(msg='Vous avez déjà un bara sur ce créneau.')
            distance = await _distance_to(db, job, user.id, obj, now)
            if candidate is None:
                candidate = JobCandidate(
                    job_id=job.id, user_id=user.id, status=_ACCEPTED, distance_m=distance, decided_at=now
                )
                db.add(candidate)
                await db.flush()
                await db.refresh(candidate)
            else:  # désisté auparavant : il reprend une place
                candidate.status = _ACCEPTED
                candidate.distance_m = distance
                candidate.decided_at = now
            await _refresh_counts(db, job)
            name = display_name(user.full_name)
            await notification_service.notify(
                db, user_id=job.owner_id, kind=NotificationKind.CANDIDATE_RECEIVED, job_id=job.id,
                title='Un goomboiste a accepté votre bara',
                body=f'{name} a accepté « {job.title} ». Vous pouvez lui écrire.',
            )
            await notification_service.notify(
                db, user_id=user.id, kind=NotificationKind.CANDIDATE_ACCEPTED, job_id=job.id,
                title='Ce bara est pour vous',
                body=f"« {job.title} » est pour vous. L'adresse exacte est sur la fiche et vous pouvez écrire au donneur.",
            )
            if places_left(job) == 0:  # dernière place : complet, plus aucun cercle de diffusion
                job.status = JobStatus.ASSIGNED.value
                job.next_diffusion_at = None
                await notification_service.notify(
                    db, user_id=job.owner_id, kind=NotificationKind.JOB_FULL, job_id=job.id,
                    title='Votre bara est complet',
                    body=f'Toutes les places de « {job.title} » sont prises.',
                )
            return candidate_detail(candidate)

    @staticmethod
    async def withdraw(*, pk: int, user) -> GetCandidateDetail:
        """« Me désister » : la place se libère."""
        async with transaction() as db:
            now = timezone.now()
            job = await job_dao.get(db, pk, for_update=True)
            candidate = await candidate_dao.get_for(db, pk, user.id) if job is not None else None
            if job is None or candidate is None:
                raise errors.NotFoundError(msg="Vous n'avez pas accepté ce bara.")
            if candidate.status == _WITHDRAWN:
                return candidate_detail(candidate)  # idempotent
            if candidate.status != _ACCEPTED:
                raise errors.RequestError(msg="Le donneur vous a déjà écarté de ce bara.")
            if job.status in _STARTED:
                raise errors.RequestError(
                    msg='Le bara a commencé : contactez le goombosend ou faites un signalement.'
                )
            candidate.status = _WITHDRAWN
            candidate.decided_at = now
            await _refresh_counts(db, job)
            _reopen_if_freed(job, now)
            # La place libérée est reproposée aux goomboistes proches qui n'ont pas encore reçu le bara.
            await diffusion_service.rebroadcast(db, job, now)
            await notification_service.notify(
                db, user_id=job.owner_id, kind=NotificationKind.CANDIDATE_WITHDRAWN, job_id=job.id,
                title="Un goomboiste s'est désisté",
                body=f"{display_name(user.full_name)} s'est désisté de « {job.title} ». La place est de nouveau à prendre.",
            )
            return candidate_detail(candidate)

    @staticmethod
    async def list_for_job(*, pk: int, user) -> list[GetCandidateCardDetail]:
        """L'équipe du bara, pour son donneur."""
        async with async_db_session() as db:
            job = await get_owned(db, pk, user, for_update=False)
            candidates = await candidate_dao.list_for_job(db, job.id)
            cards = await public_cards(db, [c.user_id for c in candidates])
            return [
                GetCandidateCardDetail(**candidate_detail(c).model_dump(), user=cards[c.user_id])
                for c in candidates if c.user_id in cards
            ]

    @staticmethod
    async def release(*, pk: int, user, obj: ReleaseCandidateParam) -> GetCandidateCardDetail:
        """« Écarter » : le donneur retire quelqu'un qui avait pris le bara ; la place se rouvre."""
        async with transaction() as db:
            now = timezone.now()
            job = await get_owned(db, pk, user)  # verrouille la ligne du bara
            candidate = await candidate_dao.get(db, obj.candidate_id)
            if candidate is None or candidate.job_id != job.id:
                raise errors.NotFoundError(msg='Cette personne ne fait pas partie de ce bara.')
            if candidate.status == _REJECTED:
                return await _card(db, candidate)  # idempotent
            if candidate.status != _ACCEPTED:
                raise errors.RequestError(msg="Cette personne s'est déjà désistée.")
            if job.status in _STARTED:
                raise errors.RequestError(
                    msg="Le bara a commencé : vous ne pouvez plus écarter quelqu'un. Donnez votre avis à la fin."
                )
            candidate.status = _REJECTED
            candidate.decided_at = now
            await _refresh_counts(db, job)
            _reopen_if_freed(job, now)
            # La place libérée est reproposée aux goomboistes proches qui n'ont pas encore reçu le bara.
            await diffusion_service.rebroadcast(db, job, now)
            await notification_service.notify(
                db, user_id=candidate.user_id, kind=NotificationKind.CANDIDATE_REJECTED, job_id=job.id,
                title='Le donneur vous a écarté',
                body=f'Le donneur de « {job.title} » ne vous a pas retenu pour ce bara.',
            )
            return await _card(db, candidate)

    @staticmethod
    async def mine(*, user, status: str | None, page: int, size: int) -> Paged[GetMyCandidateDetail]:
        async with async_db_session() as db:
            candidates, total = await fetch_page(db, candidate_dao.mine(user_id=user.id, status=status), page, size)
            jobs = await job_dao.get_map(db, [c.job_id for c in candidates])
            by_job = {s.id: s for s in await summaries(db, list(jobs.values()), user)}
            items = [
                GetMyCandidateDetail(**candidate_detail(c).model_dump(), job=by_job[c.job_id])
                for c in candidates if c.job_id in by_job
            ]
            return Paged[GetMyCandidateDetail].of(items, total, page, size)


candidate_service: CandidateService = CandidateService()
