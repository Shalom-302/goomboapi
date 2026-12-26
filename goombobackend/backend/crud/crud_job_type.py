"""Accès au catalogue des bara."""
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.job import Job
from backend.models.job_category import JobCategory
from backend.models.job_type import JobType


class JobTypeDao:
    async def get(self, db: AsyncSession, pk: int) -> JobType | None:
        return (await db.execute(select(JobType).where(JobType.id == pk))).scalars().first()

    async def of_category(self, db: AsyncSession, category_id: int) -> list[JobType]:
        rows = await db.execute(
            select(JobType).where(JobType.category_id == category_id).order_by(JobType.sort_order, JobType.name)
        )
        return list(rows.scalars().all())

    async def get_in_category(self, db: AsyncSession, category_id: int, name: str) -> JobType | None:
        return (await db.execute(
            select(JobType).where(JobType.category_id == category_id, func.lower(JobType.name) == name.lower())
        )).scalars().first()

    async def catalogue(
        self, db: AsyncSession, *, active_only: bool, category_id: int | None = None
    ) -> list[JobType]:
        """Tout le catalogue (quelques centaines de lignes), par catégorie puis ordre d'affichage.
        ``active_only`` écarte aussi les types d'une catégorie inactive."""
        stmt = (
            select(JobType)
            .join(JobCategory, JobCategory.id == JobType.category_id)
            .order_by(JobCategory.sort_order, JobCategory.name, JobType.sort_order, JobType.name)
        )
        if active_only:
            stmt = stmt.where(JobType.is_active.is_(True), JobCategory.is_active.is_(True))
        if category_id is not None:
            stmt = stmt.where(JobType.category_id == category_id)
        return list((await db.execute(stmt)).scalars().all())

    async def max_sort_order(self, db: AsyncSession, category_id: int) -> int:
        return int(await db.scalar(
            select(func.max(JobType.sort_order)).where(JobType.category_id == category_id)
        ) or 0)

    async def jobs_count_map(self, db: AsyncSession) -> dict[int, int]:
        rows = await db.execute(
            select(Job.job_type_id, func.count(Job.id)).where(Job.job_type_id.is_not(None)).group_by(Job.job_type_id)
        )
        return {type_id: count for type_id, count in rows.all()}


job_type_dao: JobTypeDao = JobTypeDao()
