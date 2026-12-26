"""Avis croisés : après un bara, chacun note l'autre et dit ce qui n'a pas marché.

- Seulement sur un bara ``completed``, ou ``cancelled`` après avoir démarré.
- Seulement entre participants : le goombosend note chaque goomboiste ``accepted`` ;
  chaque goomboiste ``accepted`` note le goombosend.
- Un avis n'est jamais modifié ; un seul par (bara, auteur, personne notée).
- Les avis sont publics sur le profil, auteur compris.
"""
from datetime import timedelta

from backend.app.client.schema.common import Paged
from backend.app.client.schema.review import (
    CreateReviewParam,
    GetPendingReviewDetail,
    GetPendingReviewJobDetail,
    GetReviewDetail,
    GetReviewPartyDetail,
)
from backend.app.client.service.notification_service import notification_service
from backend.app.client.service.profile_service import display_name, party_cards
from backend.app.client.service.tx import transaction
from backend.common.enums import OWNER_ISSUES, WORKER_ISSUES, JobStatus, NotificationKind
from backend.common.exception import errors
from backend.crud.crud_candidate import candidate_dao
from backend.crud.crud_job import job_dao
from backend.crud.crud_profile import profile_dao
from backend.crud.crud_review import review_dao
from backend.crud.paging import fetch_page
from backend.database.db_postgres import async_db_session
from backend.models.job import Job
from backend.models.review import Review
from backend.utils.timezone import timezone

PENDING_DAYS = 30
NOT_FOUND = 'Bara introuvable.'


def reviewable(job: Job) -> bool:
    """Un bara sur lequel on peut donner son avis : terminé, ou annulé après avoir démarré."""
    return job.status == JobStatus.COMPLETED.value or (
        job.status == JobStatus.CANCELLED.value and job.started_at is not None
    )


async def review_details(db, reviews: list[Review]) -> list[GetReviewDetail]:
    jobs = await job_dao.get_map(db, [r.job_id for r in reviews])
    authors = await party_cards(db, [r.author_id for r in reviews])
    return [
        GetReviewDetail(
            id=r.id, job_id=r.job_id, job_title=jobs[r.job_id].title if r.job_id in jobs else '',
            author=GetReviewPartyDetail(**authors[r.author_id]), target_id=r.target_id, rating=r.rating,
            issues=list(r.issues or []), comment=r.comment, created_time=r.created_time,
        )
        for r in reviews
    ]


async def pending_for_jobs(db, user_id: int, jobs: list[Job]) -> list[GetPendingReviewDetail]:
    """Les avis que ``user_id`` doit encore donner sur ces bara (ceux qui s'y prêtent)."""
    jobs = [job for job in jobs if reviewable(job)]
    if not jobs:
        return []
    team = await candidate_dao.accepted_ids_map(db, [job.id for job in jobs])
    given = await review_dao.given_pairs(db, user_id, [job.id for job in jobs])
    expected: list[tuple[Job, int]] = []
    for job in jobs:
        if job.owner_id == user_id:
            expected += [(job, worker_id) for worker_id in team.get(job.id, [])]
        elif user_id in team.get(job.id, []):
            expected.append((job, job.owner_id))
    missing = [(job, target_id) for job, target_id in expected if (job.id, target_id) not in given]
    cards = await party_cards(db, [target_id for _, target_id in missing])
    return [
        GetPendingReviewDetail(
            job=GetPendingReviewJobDetail(id=job.id, title=job.title, completed_at=job.completed_at),
            target=GetReviewPartyDetail(**cards[target_id]),
            target_is_owner=target_id == job.owner_id,
        )
        for job, target_id in missing
    ]


class ReviewService:
    @staticmethod
    async def create(*, job_id: int, user, obj: CreateReviewParam) -> GetReviewDetail:
        if obj.target_id == user.id:
            raise errors.RequestError(msg='Vous ne pouvez pas vous noter vous-même.')
        async with transaction() as db:
            await profile_dao.lock_user(db, user.id)  # deux envois simultanés : un seul avis
            job = await job_dao.get(db, job_id)
            if job is None:
                raise errors.NotFoundError(msg=NOT_FOUND)
            team = await candidate_dao.accepted_user_ids(db, job.id)
            # Qui note qui : le goombosend note un goomboiste pris ; un goomboiste pris note le goombosend.
            if job.owner_id == user.id:
                allowed, family = obj.target_id in team, WORKER_ISSUES
            elif user.id in team:
                allowed, family = obj.target_id == job.owner_id, OWNER_ISSUES
            else:
                raise errors.ForbiddenError(msg="Vous n'avez pas participé à ce bara.")
            if not allowed:
                raise errors.RequestError(msg="Cette personne n'a pas fait ce bara avec vous.")
            if not reviewable(job):
                raise errors.RequestError(msg='Vous pourrez donner votre avis une fois le bara terminé.')
            issues = [getattr(issue, 'value', issue) for issue in obj.issues]
            if any(issue not in family for issue in issues):
                raise errors.RequestError(msg="Un des points cochés ne s'applique pas à cette personne.")
            if await review_dao.get_for(db, job.id, user.id, obj.target_id) is not None:
                raise errors.RequestError(msg='Vous avez déjà donné votre avis.')
            review = Review(
                job_id=job.id, author_id=user.id, target_id=obj.target_id, rating=obj.rating,
                issues=issues, comment=obj.comment,
            )
            db.add(review)
            await db.flush()
            await db.refresh(review)
            await notification_service.notify(
                db, user_id=obj.target_id, kind=NotificationKind.REVIEW_RECEIVED, job_id=job.id,
                title='Vous avez reçu un avis',
                body=f'{display_name(user.full_name)} vous a donné {obj.rating}/5 pour « {job.title} ».',
            )
            return (await review_details(db, [review]))[0]

    @staticmethod
    async def pending(*, user) -> list[GetPendingReviewDetail]:
        """Les avis que je dois encore donner (bara finis depuis moins de 30 jours)."""
        async with async_db_session() as db:
            since = timezone.now() - timedelta(days=PENDING_DAYS)
            jobs = await job_dao.reviewable_for(db, user.id, since)
            return await pending_for_jobs(db, user.id, jobs)

    @staticmethod
    async def received(*, user_id: int, page: int, size: int) -> Paged[GetReviewDetail]:
        async with async_db_session() as db:
            row = (await profile_dao.users_map(db, [user_id])).get(user_id)
            if row is None or not row.status:
                raise errors.NotFoundError(msg='Profil introuvable.')
            reviews, total = await fetch_page(db, review_dao.received(user_id), page, size)
            return Paged[GetReviewDetail].of(await review_details(db, reviews), total, page, size)


review_service: ReviewService = ReviewService()
