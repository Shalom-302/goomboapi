"""Compétences proposées par l'administration et compétences des membres."""
import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class Skill(Base):
    __tablename__ = 'skill'
    # Unique sans tenir compte de la casse.
    __table_args__ = (sa.Index('uq_skill_name_lower', sa.text('lower(name)'), unique=True),)

    id: Mapped[id_key] = mapped_column(init=False)
    name: Mapped[str] = mapped_column(sa.String(60))
    is_active: Mapped[bool] = mapped_column(sa.Boolean, default=True, server_default=sa.true())
    sort_order: Mapped[int] = mapped_column(sa.Integer, default=0, server_default='0')


class UserSkill(Base):
    __tablename__ = 'user_skill'
    __table_args__ = (sa.UniqueConstraint('user_id', 'skill_id', name='uq_user_skill'),)

    id: Mapped[id_key] = mapped_column(init=False)
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    skill_id: Mapped[int] = mapped_column(sa.ForeignKey('skill.id', ondelete='CASCADE'), index=True)
