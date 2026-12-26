"""Catégories de bara, gérées par l'administration."""
import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class JobCategory(Base):
    __tablename__ = 'job_category'
    __table_args__ = (sa.Index('uq_job_category_name_lower', sa.text('lower(name)'), unique=True),)

    id: Mapped[id_key] = mapped_column(init=False)
    name: Mapped[str] = mapped_column(sa.String(60))
    # Dérivé du nom à la création, immuable ensuite.
    slug: Mapped[str] = mapped_column(sa.String(80), unique=True)
    is_active: Mapped[bool] = mapped_column(sa.Boolean, default=True, server_default=sa.true())
    sort_order: Mapped[int] = mapped_column(sa.Integer, default=0, server_default='0')
