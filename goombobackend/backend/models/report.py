"""Signalement d'un bara ou d'un membre, traité au back-office."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class Report(Base):
    __tablename__ = 'report'
    __table_args__ = (sa.Index('ix_report_reporter_target_job', 'reporter_id', 'target_user_id', 'job_id'),)

    id: Mapped[id_key] = mapped_column(init=False)
    reporter_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    reason: Mapped[str] = mapped_column(sa.String(20), index=True)
    details: Mapped[str] = mapped_column(sa.String(1000))
    # Au moins l'un des deux.
    target_user_id: Mapped[int | None] = mapped_column(
        sa.ForeignKey('user.id', ondelete='CASCADE'), default=None, index=True
    )
    job_id: Mapped[int | None] = mapped_column(sa.ForeignKey('job.id', ondelete='CASCADE'), default=None, index=True)
    status: Mapped[str] = mapped_column(sa.String(20), default='open', server_default='open', index=True)
    admin_note: Mapped[str | None] = mapped_column(sa.String(1000), default=None)
    resolved_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    resolved_by: Mapped[int | None] = mapped_column(sa.ForeignKey('user.id', ondelete='SET NULL'), default=None)
