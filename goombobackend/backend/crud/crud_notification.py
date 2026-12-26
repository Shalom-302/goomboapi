"""Accès aux notifications."""
from datetime import datetime

from sqlalchemy import Select, func, select, update
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.notification import Notification


class NotificationDao:
    def mine(self, *, user_id: int, unread_only: bool) -> Select:
        stmt = select(Notification).where(Notification.user_id == user_id)
        if unread_only:
            stmt = stmt.where(Notification.is_read.is_(False))
        return stmt.order_by(Notification.created_time.desc(), Notification.id.desc())

    async def get_mine(self, db: AsyncSession, pk: int, user_id: int) -> Notification | None:
        return (await db.execute(
            select(Notification).where(Notification.id == pk, Notification.user_id == user_id)
        )).scalars().first()

    async def unread_count(self, db: AsyncSession, user_id: int) -> int:
        return int(await db.scalar(
            select(func.count(Notification.id)).where(
                Notification.user_id == user_id, Notification.is_read.is_(False)
            )
        ) or 0)

    async def mark_all_read(self, db: AsyncSession, user_id: int, now: datetime) -> int:
        result = await db.execute(
            update(Notification)
            .where(Notification.user_id == user_id, Notification.is_read.is_(False))
            .values(is_read=True, read_at=now)
        )
        return int(result.rowcount or 0)


    async def get_many(self, db: AsyncSession, ids: list[int]) -> list[Notification]:
        if not ids:
            return []
        rows = await db.execute(select(Notification).where(Notification.id.in_(ids)).order_by(Notification.id))
        return list(rows.scalars().all())

    async def unread_count_map(self, db: AsyncSession, user_ids: list[int]) -> dict[int, int]:
        if not user_ids:
            return {}
        rows = await db.execute(
            select(Notification.user_id, func.count(Notification.id))
            .where(Notification.user_id.in_(set(user_ids)), Notification.is_read.is_(False))
            .group_by(Notification.user_id)
        )
        return {user_id: count for user_id, count in rows.all()}

    async def mark_conversation_read(self, db: AsyncSession, user_id: int, conversation_id: int, now: datetime) -> int:
        result = await db.execute(
            update(Notification)
            .where(
                Notification.user_id == user_id,
                Notification.conversation_id == conversation_id,
                Notification.is_read.is_(False),
            )
            .values(is_read=True, read_at=now)
        )
        return int(result.rowcount or 0)


notification_dao: NotificationDao = NotificationDao()
