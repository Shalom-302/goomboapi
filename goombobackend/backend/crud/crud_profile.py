"""Accès aux profils GOOMBO et aux quelques colonnes de User que le domaine lit."""
from sqlalchemy import Select, exists, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.common.enums import Role as RoleEnum
from backend.crud.paging import like
from backend.models.associations import user_role
from backend.models.job import Job, JobCandidate
from backend.models.profile import UserProfile
from backend.models.role import Role
from backend.models.user import User


class ProfileDao:
    async def get(self, db: AsyncSession, user_id: int) -> UserProfile | None:
        return (await db.execute(select(UserProfile).where(UserProfile.user_id == user_id))).scalars().first()

    async def get_map(self, db: AsyncSession, user_ids: list[int]) -> dict[int, UserProfile]:
        if not user_ids:
            return {}
        rows = await db.execute(select(UserProfile).where(UserProfile.user_id.in_(set(user_ids))))
        return {p.user_id: p for p in rows.scalars().all()}

    async def users_map(self, db: AsyncSession, user_ids: list[int]) -> dict[int, object]:
        """Lignes (id, x_id, full_name, phone, join_time, last_login_time, status) : jamais le
        modèle User entier."""
        if not user_ids:
            return {}
        rows = await db.execute(
            select(
                User.id, User.x_id, User.full_name, User.phone, User.join_time, User.last_login_time, User.status
            ).where(User.id.in_(set(user_ids)))
        )
        return {row.id: row for row in rows.all()}

    async def lock_user(self, db: AsyncSession, user_id: int) -> None:
        """Sérialise les écritures concurrentes d'un même membre (profil, disponibilité)."""
        await db.execute(select(User.id).where(User.id == user_id).with_for_update())

    async def set_full_name(self, db: AsyncSession, user_id: int, full_name: str) -> None:
        user = await db.get(User, user_id)
        if user is not None:
            user.full_name = full_name
            await db.flush()

    async def set_status(self, db: AsyncSession, user_id: int, status: bool) -> None:
        user = await db.get(User, user_id)
        if user is not None:
            user.status = status
            await db.flush()

    @staticmethod
    def _admin_ids() -> Select:
        return (
            select(user_role.c.user_id)
            .join(Role, Role.id == user_role.c.role_id)
            .where(Role.name == RoleEnum.ADMIN.value)
        )

    async def is_admin(self, db: AsyncSession, user_id: int) -> bool:
        return bool(await db.scalar(select(exists().where(User.id == user_id, User.id.in_(self._admin_ids())))))

    async def count_members(self, db: AsyncSession, *, suspended_only: bool = False) -> int:
        """Comptes qui ne portent pas le rôle administrateur."""
        stmt = select(func.count(User.id)).where(User.id.not_in(self._admin_ids()))
        if suspended_only:
            stmt = stmt.where(User.status.is_(False))
        return int(await db.scalar(stmt) or 0)

    def members(self, *, q: str | None, suspended: bool | None, role: str | None) -> Select:
        """Identifiants des membres (administrateurs exclus), les plus récents d'abord.
        ``role`` : ``goomboiste`` (a accepté au moins un bara) ou ``goombosend`` (en a publié un)."""
        stmt = select(User.id).where(User.id.not_in(self._admin_ids()))
        if q and q.strip():
            pattern = like(q)
            digits = ''.join(ch for ch in q if ch.isdigit())
            clauses = [User.full_name.ilike(pattern, escape='\\')]
            if digits:
                clauses.append(User.phone.ilike(f'%{digits}%'))
            stmt = stmt.where(or_(*clauses))
        if suspended is not None:
            stmt = stmt.where(User.status.is_(not suspended))
        if role == 'goomboiste':
            stmt = stmt.where(exists().where(JobCandidate.user_id == User.id))
        elif role == 'goombosend':
            stmt = stmt.where(exists().where(Job.owner_id == User.id))
        return stmt.order_by(User.join_time.desc(), User.id.desc())


profile_dao: ProfileDao = ProfileDao()
