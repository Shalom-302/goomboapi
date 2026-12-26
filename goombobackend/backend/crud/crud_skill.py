"""Accès aux compétences et aux compétences des membres."""
from sqlalchemy import delete, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.skill import Skill, UserSkill


class SkillDao:
    async def list_all(self, db: AsyncSession, *, active_only: bool) -> list[Skill]:
        stmt = select(Skill).order_by(Skill.sort_order, Skill.name)
        if active_only:
            stmt = stmt.where(Skill.is_active.is_(True))
        return list((await db.execute(stmt)).scalars().all())

    async def get(self, db: AsyncSession, pk: int) -> Skill | None:
        return (await db.execute(select(Skill).where(Skill.id == pk))).scalars().first()

    async def get_by_name(self, db: AsyncSession, name: str) -> Skill | None:
        return (await db.execute(select(Skill).where(func.lower(Skill.name) == name.lower()))).scalars().first()

    async def get_many(self, db: AsyncSession, ids: list[int]) -> list[Skill]:
        if not ids:
            return []
        return list((await db.execute(select(Skill).where(Skill.id.in_(ids)))).scalars().all())

    async def for_users(self, db: AsyncSession, user_ids: list[int]) -> dict[int, list[Skill]]:
        """Compétences de chaque membre, dans l'ordre d'affichage."""
        result: dict[int, list[Skill]] = {uid: [] for uid in user_ids}
        if not user_ids:
            return result
        rows = await db.execute(
            select(UserSkill.user_id, Skill)
            .join(Skill, Skill.id == UserSkill.skill_id)
            .where(UserSkill.user_id.in_(user_ids))
            .order_by(Skill.sort_order, Skill.name)
        )
        for user_id, skill in rows.all():
            result[user_id].append(skill)
        return result

    async def replace_for_user(self, db: AsyncSession, user_id: int, skill_ids: list[int]) -> None:
        await db.execute(delete(UserSkill).where(UserSkill.user_id == user_id))
        for skill_id in skill_ids:
            db.add(UserSkill(user_id=user_id, skill_id=skill_id))
        await db.flush()

    async def users_count_map(self, db: AsyncSession) -> dict[int, int]:
        rows = await db.execute(select(UserSkill.skill_id, func.count(UserSkill.id)).group_by(UserSkill.skill_id))
        return {skill_id: count for skill_id, count in rows.all()}


skill_dao: SkillDao = SkillDao()
