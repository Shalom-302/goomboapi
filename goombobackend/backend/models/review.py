"""Avis croisés après un bara : chacun note l'autre et dit ce qui n'a pas marché."""
import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class Review(Base):
    """Jamais modifié. Un seul avis par (bara, auteur, personne notée)."""

    __tablename__ = 'review'
    __table_args__ = (
        sa.UniqueConstraint('job_id', 'author_id', 'target_id', name='uq_review_job_author_target'),
        sa.CheckConstraint('rating BETWEEN 1 AND 5', name='ck_review_rating'),
    )

    id: Mapped[id_key] = mapped_column(init=False)
    job_id: Mapped[int] = mapped_column(sa.ForeignKey('job.id', ondelete='CASCADE'), index=True)
    author_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    target_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    rating: Mapped[int] = mapped_column(sa.Integer)
    # Valeurs de ReviewIssue ; vide = « tout s'est bien passé ».
    issues: Mapped[list] = mapped_column(sa.JSON, default_factory=list)
    comment: Mapped[str | None] = mapped_column(sa.String(500), default=None)
