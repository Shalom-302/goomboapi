"""Accès aux avis."""
from sqlalchemy import Select, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.review import Review


class ReviewDao:
    async def get_for(self, db: AsyncSession, job_id: int, author_id: int, target_id: int) -> Review | None:
        return (await db.execute(
            select(Review).where(
                Review.job_id == job_id, Review.author_id == author_id, Review.target_id == target_id
            )
        )).scalars().first()

    def received(self, target_id: int) -> Select:
        """Avis reçus par un membre, récents d'abord."""
        return select(Review).where(Review.target_id == target_id).order_by(
            Review.created_time.desc(), Review.id.desc()
        )

    async def given_pairs(self, db: AsyncSession, author_id: int, job_ids: list[int]) -> set[tuple[int, int]]:
        """Couples (bara, personne notée) pour lesquels l'auteur a déjà donné son avis."""
        if not job_ids:
            return set()
        rows = await db.execute(
            select(Review.job_id, Review.target_id).where(
                Review.author_id == author_id, Review.job_id.in_(set(job_ids))
            )
        )
        return {(job_id, target_id) for job_id, target_id in rows.all()}

    async def stats_map(self, db: AsyncSession, user_ids: list[int]) -> dict[int, tuple[float, int]]:
        """(moyenne, nombre) des avis reçus par chaque membre qui en a."""
        if not user_ids:
            return {}
        rows = await db.execute(
            select(Review.target_id, func.avg(Review.rating), func.count(Review.id))
            .where(Review.target_id.in_(set(user_ids)))
            .group_by(Review.target_id)
        )
        return {target_id: (float(avg), int(count)) for target_id, avg, count in rows.all()}

    async def global_stats(self, db: AsyncSession) -> tuple[float | None, int]:
        avg, count = (await db.execute(select(func.avg(Review.rating), func.count(Review.id)))).one()
        return (float(avg) if avg is not None else None), int(count or 0)


review_dao: ReviewDao = ReviewDao()
