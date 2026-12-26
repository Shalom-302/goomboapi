"""Accès aux bara."""
from datetime import datetime

from sqlalchemy import Select, and_, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.common.enums import JobSort, JobStatus
from backend.crud.paging import like
from backend.models.job import Job, JobCandidate
from backend.models.user import User

_OPEN_STATUSES = (JobStatus.BROADCASTING.value, JobStatus.OPEN.value)


def applications_open_clause(now: datetime):
    """« Candidatures ouvertes » (CONTRAT §3) : notion calculée, jamais le statut seul."""
    return Job.status.in_(_OPEN_STATUSES) & (Job.scheduled_at > now) & Job.is_hidden.is_(False)


class JobDao:
    async def get(self, db: AsyncSession, pk: int, *, for_update: bool = False) -> Job | None:
        stmt = select(Job).where(Job.id == pk)
        if for_update:
            stmt = stmt.with_for_update()
        return (await db.execute(stmt)).scalars().first()

    async def get_map(self, db: AsyncSession, ids: list[int]) -> dict[int, Job]:
        if not ids:
            return {}
        rows = await db.execute(select(Job).where(Job.id.in_(set(ids))))
        return {j.id: j for j in rows.scalars().all()}

    def search_open(
        self, *, now: datetime, q: str | None, category_id: int | None, commune: str | None,
        pay_min: int | None, sort: str,
    ) -> Select:
        stmt = select(Job).where(applications_open_clause(now))
        if q and q.strip():
            pattern = like(q)
            stmt = stmt.where(or_(
                Job.title.ilike(pattern, escape='\\'), Job.description.ilike(pattern, escape='\\')
            ))
        if category_id is not None:
            stmt = stmt.where(Job.category_id == category_id)
        if commune:
            stmt = stmt.where(Job.commune == commune)
        if pay_min is not None:
            stmt = stmt.where(Job.pay_amount >= pay_min)
        if sort == JobSort.SOONEST.value:
            return stmt.order_by(Job.scheduled_at, Job.id)
        if sort == JobSort.PAY_DESC.value:
            return stmt.order_by(Job.pay_amount.desc(), Job.id.desc())
        return stmt.order_by(Job.created_time.desc(), Job.id.desc())

    async def open_in_box(
        self, db: AsyncSession, *, now: datetime, box: tuple[float, float, float, float], category_id: int | None
    ) -> list[Job]:
        min_lat, max_lat, min_lng, max_lng = box
        stmt = select(Job).where(
            applications_open_clause(now),
            Job.latitude.between(min_lat, max_lat),
            Job.longitude.between(min_lng, max_lng),
        )
        if category_id is not None:
            stmt = stmt.where(Job.category_id == category_id)
        return list((await db.execute(stmt)).scalars().all())

    def mine(self, *, owner_id: int, status: str | None) -> Select:
        stmt = select(Job).where(Job.owner_id == owner_id)
        if status:
            stmt = stmt.where(Job.status == status)
        return stmt.order_by(Job.created_time.desc(), Job.id.desc())

    def admin_search(self, *, status: str | None, hidden: bool | None, q: str | None) -> Select:
        stmt = select(Job)
        if status:
            stmt = stmt.where(Job.status == status)
        if hidden is not None:
            stmt = stmt.where(Job.is_hidden.is_(hidden))
        if q and q.strip():
            pattern = like(q)
            stmt = stmt.join(User, User.id == Job.owner_id).where(or_(
                Job.title.ilike(pattern, escape='\\'),
                Job.description.ilike(pattern, escape='\\'),
                Job.quartier.ilike(pattern, escape='\\'),
                User.full_name.ilike(pattern, escape='\\'),
            ))
        return stmt.order_by(Job.created_time.desc(), Job.id.desc())

    async def published_count_map(self, db: AsyncSession, owner_ids: list[int]) -> dict[int, int]:
        if not owner_ids:
            return {}
        rows = await db.execute(
            select(Job.owner_id, func.count(Job.id)).where(Job.owner_id.in_(set(owner_ids))).group_by(Job.owner_id)
        )
        return {owner_id: count for owner_id, count in rows.all()}

    async def due_diffusion_ids(self, db: AsyncSession, now: datetime) -> list[int]:
        """Bara en diffusion dont l'échéance du prochain cercle est passée (masqués exclus)."""
        rows = await db.execute(
            select(Job.id).where(
                Job.status == JobStatus.BROADCASTING.value,
                Job.next_diffusion_at.is_not(None),
                Job.next_diffusion_at <= now,
                Job.scheduled_at > now,
                Job.is_hidden.is_(False),
            ).order_by(Job.next_diffusion_at)
        )
        return list(rows.scalars().all())

    async def overdue_ids(self, db: AsyncSession, now: datetime) -> list[int]:
        """Bara dont la date est passée et qui ne sont ni démarrés, ni clos : le service
        décide sous verrou (expiration, clôture automatique, ou rien encore)."""
        rows = await db.execute(
            select(Job.id).where(
                Job.status.in_((*_OPEN_STATUSES, JobStatus.ASSIGNED.value, JobStatus.IN_PROGRESS.value)),
                Job.scheduled_at <= now,
            ).order_by(Job.scheduled_at)
        )
        return list(rows.scalars().all())

    async def reviewable_for(self, db: AsyncSession, user_id: int, since: datetime) -> list[Job]:
        """Bara finis depuis ``since`` (terminés, ou annulés après avoir démarré) auxquels le
        membre a participé, comme goombosend ou comme goomboiste ``accepted``."""
        mine_accepted = select(JobCandidate.job_id).where(
            JobCandidate.user_id == user_id, JobCandidate.status == 'accepted'
        )
        rows = await db.execute(
            select(Job).where(
                or_(
                    and_(Job.status == JobStatus.COMPLETED.value, Job.completed_at >= since),
                    and_(
                        Job.status == JobStatus.CANCELLED.value, Job.started_at.is_not(None),
                        Job.cancelled_at >= since,
                    ),
                ),
                or_(Job.owner_id == user_id, Job.id.in_(mine_accepted)),
            ).order_by(func.coalesce(Job.completed_at, Job.cancelled_at).desc(), Job.id.desc())
        )
        return list(rows.scalars().all())

    async def count_past_not_cancelled(self, db: AsyncSession, now: datetime) -> int:
        """Bara non annulés dont la date est passée (dénominateur du taux de réalisation)."""
        return int(await db.scalar(
            select(func.count(Job.id)).where(Job.status != JobStatus.CANCELLED.value, Job.scheduled_at <= now)
        ) or 0)

    async def open_ids_of(self, db: AsyncSession, owner_id: int) -> list[int]:
        """Bara ``broadcasting``/``open`` d'un donneur (masqués lors de la suspension du compte)."""
        rows = await db.execute(
            select(Job.id).where(Job.owner_id == owner_id, Job.status.in_(_OPEN_STATUSES), Job.is_hidden.is_(False))
        )
        return list(rows.scalars().all())

    async def count_by_status(self, db: AsyncSession) -> dict[str, int]:
        rows = await db.execute(select(Job.status, func.count(Job.id)).group_by(Job.status))
        return {status: count for status, count in rows.all()}


job_dao: JobDao = JobDao()
