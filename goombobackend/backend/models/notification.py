"""Notifications dans l'application (le push s'y branchera plus tard)."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class Notification(Base):
    __tablename__ = 'notification'
    __table_args__ = (sa.Index('ix_notification_user_read', 'user_id', 'is_read'),)

    id: Mapped[id_key] = mapped_column(init=False)
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    kind: Mapped[str] = mapped_column(sa.String(40))
    title: Mapped[str] = mapped_column(sa.String(120))
    body: Mapped[str] = mapped_column(sa.String(300))
    job_id: Mapped[int | None] = mapped_column(sa.ForeignKey('job.id', ondelete='CASCADE'), default=None, index=True)
    # Renseigné pour les notifications « message_new ».
    conversation_id: Mapped[int | None] = mapped_column(
        sa.ForeignKey('conversation.id', ondelete='CASCADE'), default=None, index=True
    )
    is_read: Mapped[bool] = mapped_column(sa.Boolean, default=False, server_default=sa.false())
    read_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
