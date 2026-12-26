"""Réglages du moteur de diffusion : une seule ligne, modifiée au back-office."""
import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class DiffusionSetting(Base):
    __tablename__ = 'diffusion_setting'

    id: Mapped[id_key] = mapped_column(init=False)
    first_circle_size: Mapped[int] = mapped_column(sa.Integer)
    initial_radius_km: Mapped[int] = mapped_column(sa.Integer)
    circle_delay_seconds: Mapped[int] = mapped_column(sa.Integer)
    # Rayons des cercles d'élargissement, en km, strictement croissants.
    radius_steps_km: Mapped[list] = mapped_column(sa.JSON, default_factory=list)
