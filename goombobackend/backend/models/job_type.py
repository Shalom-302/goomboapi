"""Catalogue des petits bara : la liste dans laquelle le goombosend choisit."""
import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class JobType(Base):
    __tablename__ = 'job_type'
    # Unique dans sa catégorie, sans tenir compte de la casse.
    __table_args__ = (
        sa.Index('uq_job_type_category_name_lower', 'category_id', sa.text('lower(name)'), unique=True),
    )

    id: Mapped[id_key] = mapped_column(init=False)
    category_id: Mapped[int] = mapped_column(sa.ForeignKey('job_category.id', ondelete='RESTRICT'))
    name: Mapped[str] = mapped_column(sa.String(80))
    is_active: Mapped[bool] = mapped_column(sa.Boolean, default=True, server_default=sa.true())
    sort_order: Mapped[int] = mapped_column(sa.Integer, default=0, server_default='0')
