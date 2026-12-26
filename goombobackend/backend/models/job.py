"""Le bara (mission), ses candidatures et son journal de diffusion.

Montants en entiers FCFA. Le lieu exact (address, latitude, longitude) est privé :
il ne sort du serveur que vers le donneur et les candidats sélectionnés.
"""
from datetime import datetime

import sqlalchemy as sa
from sqlalchemy.orm import Mapped, mapped_column

from backend.common.model import Base, id_key


class Job(Base):
    __tablename__ = 'job'
    __table_args__ = (
        sa.Index('ix_job_category', 'category_id'),
        sa.Index('ix_job_status_next_diffusion', 'status', 'next_diffusion_at'),
        sa.Index('ix_job_status_scheduled', 'status', 'scheduled_at'),
    )

    id: Mapped[id_key] = mapped_column(init=False)
    owner_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    # Index nommé à la main : le nom automatique (ix_job_category_id) est déjà celui de job_category.id.
    category_id: Mapped[int] = mapped_column(sa.ForeignKey('job_category.id', ondelete='RESTRICT'))
    title: Mapped[str] = mapped_column(sa.String(80))
    description: Mapped[str] = mapped_column(sa.String(1000))
    pay_amount: Mapped[int] = mapped_column(sa.Integer, index=True)
    pay_unit: Mapped[str] = mapped_column(sa.String(20))
    duration_minutes: Mapped[int] = mapped_column(sa.Integer)
    workers_needed: Mapped[int] = mapped_column(sa.Integer)
    scheduled_at: Mapped[datetime] = mapped_column(sa.DateTime(timezone=True), index=True)
    commune: Mapped[str] = mapped_column(sa.String(20), index=True)
    quartier: Mapped[str] = mapped_column(sa.String(80))
    latitude: Mapped[float] = mapped_column(sa.Float, index=True)
    longitude: Mapped[float] = mapped_column(sa.Float, index=True)
    required_skill_id: Mapped[int | None] = mapped_column(
        sa.ForeignKey('skill.id', ondelete='SET NULL'), default=None, index=True
    )
    # Type choisi dans le catalogue (null si le goombosend a écrit son propre intitulé).
    job_type_id: Mapped[int | None] = mapped_column(
        sa.ForeignKey('job_type.id', ondelete='SET NULL'), default=None, index=True
    )
    address: Mapped[str | None] = mapped_column(sa.String(200), default=None)
    # Clés des photos dans le stockage public (0 à GOOMBO_JOB_MAX_PHOTOS).
    photos: Mapped[list] = mapped_column(sa.JSON, default_factory=list)
    status: Mapped[str] = mapped_column(sa.String(20), default='broadcasting', server_default='broadcasting', index=True)
    # Posés par le goombosend : « Démarrer le bara », puis « Terminer » (ou clôture automatique).
    started_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    completed_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    cancel_reason: Mapped[str | None] = mapped_column(sa.String(300), default=None)
    cancelled_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)
    is_hidden: Mapped[bool] = mapped_column(sa.Boolean, default=False, server_default=sa.false(), index=True)
    hidden_reason: Mapped[str | None] = mapped_column(sa.String(300), default=None)
    # Dénormalisés, recalculés sous verrou à chaque changement. candidates_count est égal à
    # accepted_count (gardé pour une évolution).
    accepted_count: Mapped[int] = mapped_column(sa.Integer, default=0, server_default='0')
    candidates_count: Mapped[int] = mapped_column(sa.Integer, default=0, server_default='0')
    # Moteur de diffusion : 0 avant le premier cercle.
    diffusion_circle: Mapped[int] = mapped_column(sa.Integer, default=0, server_default='0')
    diffusion_radius_km: Mapped[int] = mapped_column(sa.Integer, default=0, server_default='0')
    next_diffusion_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)


class JobCandidate(Base):
    """Place prise sur un bara. Accepter crée directement une ligne ``accepted`` ;
    elle tient lieu de JobAssignment (passe 2)."""

    __tablename__ = 'job_candidate'
    __table_args__ = (sa.UniqueConstraint('job_id', 'user_id', name='uq_job_candidate'),)

    id: Mapped[id_key] = mapped_column(init=False)
    job_id: Mapped[int] = mapped_column(sa.ForeignKey('job.id', ondelete='CASCADE'), index=True)
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    status: Mapped[str] = mapped_column(sa.String(20), default='accepted', server_default='accepted', index=True)
    # Distance au lieu de travail au moment de la candidature (mètres, non arrondie).
    distance_m: Mapped[int | None] = mapped_column(sa.Integer, default=None)
    decided_at: Mapped[datetime | None] = mapped_column(sa.DateTime(timezone=True), default=None)


class JobBroadcast(Base):
    """Journal de diffusion : qui a été notifié de quel bara, à quel cercle."""

    __tablename__ = 'job_broadcast'
    # Personne n'est notifié deux fois du même bara.
    __table_args__ = (sa.UniqueConstraint('job_id', 'user_id', name='uq_job_broadcast'),)

    id: Mapped[id_key] = mapped_column(init=False)
    job_id: Mapped[int] = mapped_column(sa.ForeignKey('job.id', ondelete='CASCADE'), index=True)
    user_id: Mapped[int] = mapped_column(sa.ForeignKey('user.id', ondelete='CASCADE'), index=True)
    circle: Mapped[int] = mapped_column(sa.Integer)
    distance_m: Mapped[int] = mapped_column(sa.Integer)
