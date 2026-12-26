"""Accès aux signalements."""
from sqlalchemy import Select, case, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.common.enums import ReportStatus
from backend.models.report import Report

_OPEN = ReportStatus.OPEN.value


class ReportDao:
    async def get(self, db: AsyncSession, pk: int, *, for_update: bool = False) -> Report | None:
        stmt = select(Report).where(Report.id == pk)
        if for_update:
            stmt = stmt.with_for_update()
        return (await db.execute(stmt)).scalars().first()

    async def get_open_same(
        self, db: AsyncSession, *, reporter_id: int, target_user_id: int | None, job_id: int | None
    ) -> Report | None:
        """Signalement encore ouvert du même auteur sur la même personne et le même bara."""
        stmt = select(Report).where(Report.reporter_id == reporter_id, Report.status == _OPEN)
        stmt = stmt.where(
            Report.target_user_id.is_(None) if target_user_id is None else Report.target_user_id == target_user_id
        )
        stmt = stmt.where(Report.job_id.is_(None) if job_id is None else Report.job_id == job_id)
        return (await db.execute(stmt)).scalars().first()

    def search(self, *, status: str | None, reason: str | None) -> Select:
        """Les signalements à traiter d'abord, puis les plus récents."""
        stmt = select(Report)
        if status:
            stmt = stmt.where(Report.status == status)
        if reason:
            stmt = stmt.where(Report.reason == reason)
        return stmt.order_by(case((Report.status == _OPEN, 0), else_=1), Report.created_time.desc(), Report.id.desc())

    async def against(self, db: AsyncSession, user_id: int, limit: int = 50) -> list[Report]:
        rows = await db.execute(
            select(Report).where(Report.target_user_id == user_id)
            .order_by(Report.created_time.desc(), Report.id.desc()).limit(limit)
        )
        return list(rows.scalars().all())

    async def against_count_map(self, db: AsyncSession, user_ids: list[int]) -> dict[int, int]:
        if not user_ids:
            return {}
        rows = await db.execute(
            select(Report.target_user_id, func.count(Report.id))
            .where(Report.target_user_id.in_(set(user_ids)))
            .group_by(Report.target_user_id)
        )
        return {user_id: count for user_id, count in rows.all()}

    async def count_open(self, db: AsyncSession) -> int:
        return int(await db.scalar(select(func.count(Report.id)).where(Report.status == _OPEN)) or 0)


report_dao: ReportDao = ReportDao()
