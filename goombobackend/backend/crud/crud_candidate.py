"""Accès aux candidatures."""
from datetime import datetime

from sqlalchemy import Select, case, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.common.enums import CandidateStatus, JobStatus
from backend.models.job import Job, JobCandidate

# Un bara annulé, expiré ou terminé libère le créneau de ceux qui l'avaient pris.
_DEAD_JOBS = (JobStatus.CANCELLED.value, JobStatus.EXPIRED.value, JobStatus.COMPLETED.value)


class CandidateDao:
    async def get(self, db: AsyncSession, pk: int) -> JobCandidate | None:
        return (await db.execute(select(JobCandidate).where(JobCandidate.id == pk))).scalars().first()

    async def get_for(self, db: AsyncSession, job_id: int, user_id: int) -> JobCandidate | None:
        return (await db.execute(
            select(JobCandidate).where(JobCandidate.job_id == job_id, JobCandidate.user_id == user_id)
        )).scalars().first()

    async def list_for_job(self, db: AsyncSession, job_id: int) -> list[JobCandidate]:
        """L'équipe du bara : ``accepted`` d'abord, puis ``rejected`` ; désistements exclus."""
        rows = await db.execute(
            select(JobCandidate)
            .where(JobCandidate.job_id == job_id, JobCandidate.status != CandidateStatus.WITHDRAWN.value)
            .order_by(
                case((JobCandidate.status == CandidateStatus.ACCEPTED.value, 0), else_=1),
                JobCandidate.created_time, JobCandidate.id,
            )
        )
        return list(rows.scalars().all())

    async def accepted_user_ids(self, db: AsyncSession, job_id: int) -> list[int]:
        """Les goomboistes qui ont pris le bara : ceux qu'un changement du bara concerne."""
        rows = await db.execute(
            select(JobCandidate.user_id).where(
                JobCandidate.job_id == job_id, JobCandidate.status == CandidateStatus.ACCEPTED.value
            )
        )
        return list(rows.scalars().all())

    async def accepted_count(self, db: AsyncSession, job_id: int) -> int:
        return int(await db.scalar(
            select(func.count(JobCandidate.id)).where(
                JobCandidate.job_id == job_id, JobCandidate.status == CandidateStatus.ACCEPTED.value
            )
        ) or 0)

    async def status_map(self, db: AsyncSession, user_id: int, job_ids: list[int]) -> dict[int, str]:
        if not job_ids:
            return {}
        rows = await db.execute(
            select(JobCandidate.job_id, JobCandidate.status).where(
                JobCandidate.user_id == user_id, JobCandidate.job_id.in_(set(job_ids))
            )
        )
        return {job_id: status for job_id, status in rows.all()}

    async def accepted_slots(
        self, db: AsyncSession, user_ids: list[int], *, exclude_job_id: int
    ) -> dict[int, list[tuple[datetime, int]]]:
        """Créneaux (début, durée en minutes) déjà pris par chaque membre sélectionné ailleurs."""
        result: dict[int, list[tuple[datetime, int]]] = {}
        if not user_ids:
            return result
        rows = await db.execute(
            select(JobCandidate.user_id, Job.scheduled_at, Job.duration_minutes)
            .join(Job, Job.id == JobCandidate.job_id)
            .where(
                JobCandidate.user_id.in_(set(user_ids)),
                JobCandidate.status == CandidateStatus.ACCEPTED.value,
                JobCandidate.job_id != exclude_job_id,
                Job.status.not_in(_DEAD_JOBS),
            )
        )
        for user_id, scheduled_at, duration in rows.all():
            result.setdefault(user_id, []).append((scheduled_at, duration))
        return result

    async def status_by_pair(self, db: AsyncSession, pairs: list[tuple[int, int]]) -> dict[tuple[int, int], str]:
        """Statut de la candidature de chaque couple (job_id, user_id)."""
        if not pairs:
            return {}
        rows = await db.execute(
            select(JobCandidate.job_id, JobCandidate.user_id, JobCandidate.status).where(
                JobCandidate.job_id.in_({job_id for job_id, _ in pairs}),
                JobCandidate.user_id.in_({user_id for _, user_id in pairs}),
            )
        )
        return {(job_id, user_id): status for job_id, user_id, status in rows.all()}

    def mine(self, *, user_id: int, status: str | None) -> Select:
        stmt = select(JobCandidate).where(JobCandidate.user_id == user_id)
        if status:
            stmt = stmt.where(JobCandidate.status == status)
        return stmt.order_by(JobCandidate.created_time.desc(), JobCandidate.id.desc())

    async def accepted_count_map(self, db: AsyncSession, user_ids: list[int]) -> dict[int, int]:
        if not user_ids:
            return {}
        rows = await db.execute(
            select(JobCandidate.user_id, func.count(JobCandidate.id))
            .where(JobCandidate.user_id.in_(set(user_ids)), JobCandidate.status == CandidateStatus.ACCEPTED.value)
            .group_by(JobCandidate.user_id)
        )
        return {user_id: count for user_id, count in rows.all()}

    def accepted_jobs_of(self, user_id: int, limit: int) -> Select:
        """Les derniers bara acceptés par un membre (lignes ``accepted``)."""
        return (
            select(Job)
            .join(JobCandidate, JobCandidate.job_id == Job.id)
            .where(JobCandidate.user_id == user_id, JobCandidate.status == CandidateStatus.ACCEPTED.value)
            .order_by(JobCandidate.created_time.desc(), JobCandidate.id.desc())
            .limit(limit)
        )

    async def jobs_done_map(self, db: AsyncSession, user_ids: list[int]) -> dict[int, int]:
        """Bara ``completed`` où chaque membre était ``accepted``."""
        if not user_ids:
            return {}
        rows = await db.execute(
            select(JobCandidate.user_id, func.count(JobCandidate.id))
            .join(Job, Job.id == JobCandidate.job_id)
            .where(
                JobCandidate.user_id.in_(set(user_ids)),
                JobCandidate.status == CandidateStatus.ACCEPTED.value,
                Job.status == JobStatus.COMPLETED.value,
            )
            .group_by(JobCandidate.user_id)
        )
        return {user_id: count for user_id, count in rows.all()}

    async def accepted_ids_map(self, db: AsyncSession, job_ids: list[int]) -> dict[int, list[int]]:
        """Les goomboistes ``accepted`` de chaque bara, dans l'ordre d'arrivée."""
        result: dict[int, list[int]] = {}
        if not job_ids:
            return result
        rows = await db.execute(
            select(JobCandidate.job_id, JobCandidate.user_id)
            .where(JobCandidate.job_id.in_(set(job_ids)), JobCandidate.status == CandidateStatus.ACCEPTED.value)
            .order_by(JobCandidate.created_time, JobCandidate.id)
        )
        for job_id, user_id in rows.all():
            result.setdefault(job_id, []).append(user_id)
        return result

    async def count_all(self, db: AsyncSession) -> int:
        return int(await db.scalar(select(func.count(JobCandidate.id))) or 0)

    async def avg_first_candidate_seconds(self, db: AsyncSession) -> float | None:
        """Délai moyen entre la publication d'un bara et sa première acceptation."""
        first = (
            select(JobCandidate.job_id, func.min(JobCandidate.created_time).label('first_at'))
            .group_by(JobCandidate.job_id)
            .subquery()
        )
        value = await db.scalar(
            select(func.avg(func.extract('epoch', first.c.first_at - Job.created_time)))
            .select_from(first.join(Job, Job.id == first.c.job_id))
        )
        return float(value) if value is not None else None


candidate_dao: CandidateDao = CandidateDao()
