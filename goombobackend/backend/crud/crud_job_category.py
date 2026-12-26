"""Accès aux catégories de bara."""
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.job import Job
from backend.models.job_category import JobCategory


class JobCategoryDao:
    async def list_all(self, db: AsyncSession, *, active_only: bool) -> list[JobCategory]:
        stmt = select(JobCategory).order_by(JobCategory.sort_order, JobCategory.name)
        if active_only:
            stmt = stmt.where(JobCategory.is_active.is_(True))
        return list((await db.execute(stmt)).scalars().all())

    async def get(self, db: AsyncSession, pk: int) -> JobCategory | None:
        return (await db.execute(select(JobCategory).where(JobCategory.id == pk))).scalars().first()

    async def get_by_name(self, db: AsyncSession, name: str) -> JobCategory | None:
        return (await db.execute(
            select(JobCategory).where(func.lower(JobCategory.name) == name.lower())
        )).scalars().first()

    async def get_by_slug(self, db: AsyncSession, slug: str) -> JobCategory | None:
        return (await db.execute(select(JobCategory).where(JobCategory.slug == slug))).scalars().first()

    async def get_map(self, db: AsyncSession, ids: list[int]) -> dict[int, JobCategory]:
        if not ids:
            return {}
        rows = await db.execute(select(JobCategory).where(JobCategory.id.in_(set(ids))))
        return {c.id: c for c in rows.scalars().all()}

    async def jobs_count_map(self, db: AsyncSession) -> dict[int, int]:
        rows = await db.execute(select(Job.category_id, func.count(Job.id)).group_by(Job.category_id))
        return {category_id: count for category_id, count in rows.all()}


job_category_dao: JobCategoryDao = JobCategoryDao()
