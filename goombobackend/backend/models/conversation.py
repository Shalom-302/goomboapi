"""Messagerie entre le donneur d'un bara et un goomboiste qui s'y est positionné."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class Conversation(Base):
    """Une conversation par couple (bara, goomboiste). Le donneur est ``job.owner_id``."""

    __tablename__ = 'conversation'
    __table_args__ = (sa.UniqueConstraint('job_id', 'worker_id', name='uq_conversation_job_worker'),)

    id: Mapped[id_key] = mapped_column(init=False)
    job_id: Mapped[int] = mapped_column(sa.ForeignKey('job.id', ondelete='CASCADE'), index=True)
    worker_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    last_message_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None, index=True)
    # Messages non lus de chaque partie.
    owner_unread: Mapped[int] = mapped_column(sa.Integer, default=0, server_default='0')
    worker_unread: Mapped[int] = mapped_column(sa.Integer, default=0, server_default='0')


class Message(Base):
    """Texte seul. Jamais modifié ni supprimé."""

    __tablename__ = 'message'

    id: Mapped[id_key] = mapped_column(init=False)
    conversation_id: Mapped[int] = mapped_column(sa.ForeignKey('conversation.id', ondelete='CASCADE'), index=True)
    sender_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    body: Mapped[str] = mapped_column(sa.String(1000))
