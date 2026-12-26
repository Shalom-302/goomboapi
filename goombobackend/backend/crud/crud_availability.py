"""Accès aux sessions de disponibilité."""
from datetime import datetime

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.common.enums import AvailabilityStatus
from backend.models.availability import AvailabilitySession
from backend.models.user import User

_ACTIVE = AvailabilityStatus.ACTIVE.value


def available_clause(now: datetime):
    """« Disponible » : statut actif ET échéance à venir. Jamais le statut seul."""
    return (AvailabilitySession.status == _ACTIVE) & (AvailabilitySession.expires_at > now)


class AvailabilityDao:
    async def get_active(self, db: AsyncSession, user_id: int, *, for_update: bool = False) -> AvailabilitySession | None:
        """La session au statut ``active`` (échue ou non) : il n'y en a qu'une par membre."""
        stmt = select(AvailabilitySession).where(
            AvailabilitySession.user_id == user_id, AvailabilitySession.status == _ACTIVE
        )
        if for_update:
            stmt = stmt.with_for_update()
        return (await db.execute(stmt)).scalars().first()

    async def get(self, db: AsyncSession, pk: int, *, for_update: bool = False) -> AvailabilitySession | None:
        stmt = select(AvailabilitySession).where(AvailabilitySession.id == pk)
        if for_update:
            stmt = stmt.with_for_update()
        return (await db.execute(stmt)).scalars().first()

    async def available_user_ids(self, db: AsyncSession, user_ids: list[int], now: datetime) -> set[int]:
        if not user_ids:
            return set()
        rows = await db.execute(
            select(AvailabilitySession.user_id).where(
                AvailabilitySession.user_id.in_(set(user_ids)), available_clause(now)
            )
        )
        return set(rows.scalars().all())

    async def positions_in_box(
        self, db: AsyncSession, *, now: datetime, box: tuple[float, float, float, float], exclude_user_id: int | None
    ) -> list[tuple[float, float]]:
        """Positions des goomboistes disponibles (comptes actifs) dans une boîte englobante."""
        min_lat, max_lat, min_lng, max_lng = box
        stmt = (
            select(AvailabilitySession.latitude, AvailabilitySession.longitude)
            .join(User, User.id == AvailabilitySession.user_id)
            .where(
                available_clause(now),
                User.status.is_(True),
                AvailabilitySession.latitude.between(min_lat, max_lat),
                AvailabilitySession.longitude.between(min_lng, max_lng),
            )
        )
        if exclude_user_id is not None:
            stmt = stmt.where(AvailabilitySession.user_id != exclude_user_id)
        return [(lat, lng) for lat, lng in (await db.execute(stmt)).all()]

    async def lapsed_ids(self, db: AsyncSession, now: datetime) -> list[int]:
        rows = await db.execute(
            select(AvailabilitySession.id).where(
                AvailabilitySession.status == _ACTIVE, AvailabilitySession.expires_at <= now
            )
        )
        return list(rows.scalars().all())

    async def expiring_ids(self, db: AsyncSession, now: datetime, until: datetime) -> list[int]:
        rows = await db.execute(
            select(AvailabilitySession.id).where(
                AvailabilitySession.status == _ACTIVE,
                AvailabilitySession.expires_at > now,
                AvailabilitySession.expires_at <= until,
                AvailabilitySession.warned.is_(False),
            )
        )
        return list(rows.scalars().all())

    async def count_available(self, db: AsyncSession, now: datetime) -> int:
        return int(await db.scalar(
            select(func.count(AvailabilitySession.id)).where(available_clause(now))
        ) or 0)


availability_dao: AvailabilityDao = AvailabilityDao()
