"""Session de disponibilité d'un goomboiste.

Tient lieu de l'entité WorkerLocation du cahier : la position n'existe que
pendant la session et elle est effacée à la fin (règle d'or 2).
"""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class AvailabilitySession(Base):
    __tablename__ = 'availability_session'
    __table_args__ = (
        # Une seule session active par utilisateur.
        sa.Index(
            'uq_availability_active_user', 'user_id', unique=True,
            postgresql_where=sa.text("status = 'active'"),
        ),
        sa.Index('ix_availability_status_expires', 'status', 'expires_at'),
    )

    id: Mapped[id_key] = mapped_column(init=False)
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    started_at: Mapped[datetime] = mapped_column(sa.DateTime(timezone=True))
    expires_at: Mapped[datetime] = mapped_column(sa.DateTime(timezone=True))
    status: Mapped[str] = mapped_column(sa.String(20), default='active', server_default='active')
    ended_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    # Position prise à l'activation et au renouvellement, jamais entre les deux.
    latitude: Mapped[float | None] = mapped_column(sa.Float, default=None, index=True)
    longitude: Mapped[float | None] = mapped_column(sa.Float, default=None, index=True)
    position_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    # Notification « bientôt terminée » déjà envoyée pour cette période.
    warned: Mapped[bool] = mapped_column(sa.Boolean, default=False, server_default=sa.false())
