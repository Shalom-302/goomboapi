"""Accès aux réglages et au journal de diffusion, et requête des goomboistes joignables."""
from datetime import datetime

from sqlalchemy import exists, func, select
from sqlalchemy.dialects.postgresql import insert as pg_insert
from sqlalchemy.ext.asyncio import AsyncSession

from backend.common.enums import Role as RoleEnum
from backend.crud.crud_availability import available_clause
from backend.models.associations import user_role
from backend.models.availability import AvailabilitySession
from backend.models.diffusion_setting import DiffusionSetting
from backend.models.job import Job, JobBroadcast, JobCandidate
from backend.models.role import Role
from backend.models.skill import UserSkill
from backend.models.user import User

_SETTING_ID = 1  # une seule ligne


class DiffusionDao:
    async def get_setting(self, db: AsyncSession) -> DiffusionSetting | None:
        return (await db.execute(
            select(DiffusionSetting).where(DiffusionSetting.id == _SETTING_ID)
        )).scalars().first()

    async def create_setting(
        self, db: AsyncSession, *, first_circle_size: int, initial_radius_km: int,
        circle_delay_seconds: int, radius_steps_km: list[int],
    ) -> DiffusionSetting:
        """Crée la ligne unique ; sans effet si une autre requête vient de la créer."""
        await db.execute(
            pg_insert(DiffusionSetting).values(
                id=_SETTING_ID, first_circle_size=first_circle_size, initial_radius_km=initial_radius_km,
                circle_delay_seconds=circle_delay_seconds, radius_steps_km=radius_steps_km,
            ).on_conflict_do_nothing(index_elements=['id'])
        )
        return await self.get_setting(db)

    async def reachable(
        self, db: AsyncSession, *, job: Job, now: datetime, box: tuple[float, float, float, float]
    ) -> list[tuple[int, float, float]]:
        """(user_id, latitude, longitude) des goomboistes disponibles dans la boîte, qui ne sont ni
        le donneur ni administrateurs, n'ont ni ligne de diffusion ni candidature pour ce bara, et
        possèdent la compétence exigée. Le rayon exact et les créneaux sont vérifiés par le service."""
        min_lat, max_lat, min_lng, max_lng = box
        is_admin = exists().where(
            user_role.c.user_id == AvailabilitySession.user_id,
            user_role.c.role_id == Role.id,
            Role.name == RoleEnum.ADMIN.value,
        )
        already_notified = exists().where(
            JobBroadcast.job_id == job.id, JobBroadcast.user_id == AvailabilitySession.user_id
        )
        already_candidate = exists().where(
            JobCandidate.job_id == job.id, JobCandidate.user_id == AvailabilitySession.user_id
        )
        stmt = (
            select(AvailabilitySession.user_id, AvailabilitySession.latitude, AvailabilitySession.longitude)
            .join(User, User.id == AvailabilitySession.user_id)
            .where(
                available_clause(now),
                User.status.is_(True),
                AvailabilitySession.user_id != job.owner_id,
                AvailabilitySession.latitude.between(min_lat, max_lat),
                AvailabilitySession.longitude.between(min_lng, max_lng),
                ~is_admin,
                ~already_notified,
                ~already_candidate,
            )
        )
        if job.required_skill_id is not None:
            stmt = stmt.where(exists().where(
                UserSkill.user_id == AvailabilitySession.user_id, UserSkill.skill_id == job.required_skill_id
            ))
        return [(user_id, lat, lng) for user_id, lat, lng in (await db.execute(stmt)).all()]

    async def notified_count(self, db: AsyncSession, job_id: int) -> int:
        return int(await db.scalar(
            select(func.count(JobBroadcast.id)).where(JobBroadcast.job_id == job_id)
        ) or 0)

    async def circle_counts(self, db: AsyncSession, job_id: int) -> dict[int, int]:
        rows = await db.execute(
            select(JobBroadcast.circle, func.count(JobBroadcast.id))
            .where(JobBroadcast.job_id == job_id)
            .group_by(JobBroadcast.circle)
        )
        return {circle: count for circle, count in rows.all()}


diffusion_dao: DiffusionDao = DiffusionDao()
