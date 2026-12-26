"""Profil GOOMBO d'un membre (1-1 avec User, créé à la première lecture)."""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class UserProfile(Base):
    __tablename__ = 'user_profile'

    id: Mapped[id_key] = mapped_column(init=False)
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), unique=True, index=True)
    # Clé de la photo dans le stockage public (servie par /api/v1/media/...).
    photo_key: Mapped[str | None] = mapped_column(sa.String(120), default=None)
    commune: Mapped[str | None] = mapped_column(sa.String(20), default=None, index=True)
    quartier: Mapped[str | None] = mapped_column(sa.String(80), default=None)
    bio: Mapped[str | None] = mapped_column(sa.String(500), default=None)
    # Posés à la suspension du compte (User.status = false), effacés à la réactivation.
    suspended_reason: Mapped[str | None] = mapped_column(sa.String(300), default=None)
    suspended_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
