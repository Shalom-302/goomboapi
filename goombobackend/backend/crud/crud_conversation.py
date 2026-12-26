"""Accès aux conversations et aux messages."""
from sqlalchemy import Select, case, func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession

from backend.models.conversation import Conversation, Message
from backend.models.job import Job


class ConversationDao:
    async def get(self, db: AsyncSession, pk: int, *, for_update: bool = False) -> Conversation | None:
        stmt = select(Conversation).where(Conversation.id == pk)
        if for_update:
            stmt = stmt.with_for_update()
        return (await db.execute(stmt)).scalars().first()

    async def get_for(self, db: AsyncSession, job_id: int, worker_id: int) -> Conversation | None:
        return (await db.execute(
            select(Conversation).where(Conversation.job_id == job_id, Conversation.worker_id == worker_id)
        )).scalars().first()

    def mine(self, *, user_id: int) -> Select:
        """Mes conversations (donneur ou goomboiste) qui ont au moins un message, la plus récente d'abord."""
        return (
            select(Conversation)
            .join(Job, Job.id == Conversation.job_id)
            .where(
                or_(Conversation.worker_id == user_id, Job.owner_id == user_id),
                Conversation.last_message_at.is_not(None),
            )
            .order_by(Conversation.last_message_at.desc(), Conversation.id.desc())
        )

    async def unread_total(self, db: AsyncSession, user_id: int) -> int:
        mine = case(
            (Job.owner_id == user_id, Conversation.owner_unread),
            else_=Conversation.worker_unread,
        )
        return int(await db.scalar(
            select(func.coalesce(func.sum(mine), 0))
            .select_from(Conversation)
            .join(Job, Job.id == Conversation.job_id)
            .where(or_(Conversation.worker_id == user_id, Job.owner_id == user_id))
        ) or 0)

    async def messages(self, db: AsyncSession, conversation_id: int, *, before_id: int | None, size: int) -> list[Message]:
        """Du plus récent au plus ancien."""
        stmt = select(Message).where(Message.conversation_id == conversation_id)
        if before_id is not None:
            stmt = stmt.where(Message.id < before_id)
        return list((await db.execute(stmt.order_by(Message.id.desc()).limit(size))).scalars().all())

    async def last_messages(self, db: AsyncSession, conversation_ids: list[int]) -> dict[int, Message]:
        if not conversation_ids:
            return {}
        latest = (
            select(func.max(Message.id))
            .where(Message.conversation_id.in_(set(conversation_ids)))
            .group_by(Message.conversation_id)
        )
        rows = await db.execute(select(Message).where(Message.id.in_(latest)))
        return {m.conversation_id: m for m in rows.scalars().all()}


conversation_dao: ConversationDao = ConversationDao()
