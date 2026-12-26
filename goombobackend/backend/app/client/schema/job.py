"""Bara : création, modification, résumé de liste et fiche détaillée."""
from datetime import datetime

from pydantic import Field, field_validator

from backend.app.client.schema.catalog import GetCategoryDetail, GetJobTypeDetail, GetSkillDetail, clean_name
from backend.app.client.schema.profile import GetOwnerCardDetail
from backend.app.client.schema.review import GetPendingReviewDetail
from backend.common.enums import CandidateStatus, Commune, JobStatus, PayUnit
from backend.common.schema import SchemaBase


def _aware(value: datetime | None) -> datetime | None:
    if value is not None and value.tzinfo is None:
        raise ValueError('La date doit préciser son fuseau horaire (ISO 8601).')
    return value


def _strip(value):
    return value.strip() if isinstance(value, str) else value


def _blank_to_none(value):
    if isinstance(value, str):
        value = value.strip()
        return value or None
    return value


class CreateJobParam(SchemaBase):
    title: str = Field(min_length=5, max_length=80)
    job_type_id: int | None = Field(default=None, description='Type choisi dans le catalogue')
    category_id: int
    description: str = Field(min_length=10, max_length=1000)
    pay_amount: int = Field(ge=100, le=1_000_000, description='Montant en FCFA')
    pay_unit: PayUnit
    duration_minutes: int = Field(ge=15, le=1440)
    workers_needed: int = Field(ge=1, le=20)
    scheduled_at: datetime
    commune: Commune
    quartier: str = Field(min_length=2, max_length=80)
    address: str | None = Field(default=None, max_length=200)
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    required_skill_id: int | None = None
    photos: list[str] = Field(default_factory=list, description='Clés renvoyées par POST /jobs/photos')

    _title = field_validator('title', 'quartier', mode='before')(clean_name)
    _description = field_validator('description', mode='before')(_strip)
    _address = field_validator('address', mode='before')(_blank_to_none)
    _scheduled = field_validator('scheduled_at')(_aware)


class UpdateJobParam(SchemaBase):
    """Tous les champs sont facultatifs : seuls ceux envoyés sont modifiés."""

    title: str | None = Field(default=None, min_length=5, max_length=80)
    job_type_id: int | None = None
    category_id: int | None = None
    description: str | None = Field(default=None, min_length=10, max_length=1000)
    pay_amount: int | None = Field(default=None, ge=100, le=1_000_000)
    pay_unit: PayUnit | None = None
    duration_minutes: int | None = Field(default=None, ge=15, le=1440)
    workers_needed: int | None = Field(default=None, ge=1, le=20)
    scheduled_at: datetime | None = None
    commune: Commune | None = None
    quartier: str | None = Field(default=None, min_length=2, max_length=80)
    address: str | None = Field(default=None, max_length=200)
    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)
    required_skill_id: int | None = None
    photos: list[str] | None = None

    _title = field_validator('title', 'quartier', mode='before')(clean_name)
    _description = field_validator('description', mode='before')(_strip)
    _address = field_validator('address', mode='before')(_blank_to_none)
    _scheduled = field_validator('scheduled_at')(_aware)


class CancelJobParam(SchemaBase):
    reason: str = Field(min_length=5, max_length=300)

    _reason = field_validator('reason', mode='before')(_strip)


class GetJobPhotoDetail(SchemaBase):
    key: str
    url: str = Field(description="Chemin à préfixer par l'origine de l'API")


class GetJobSummaryDetail(SchemaBase):
    id: int
    title: str
    category: GetCategoryDetail
    pay_amount: int
    pay_unit: PayUnit
    duration_minutes: int
    workers_needed: int
    places_left: int
    scheduled_at: datetime
    commune: Commune
    quartier: str
    # Position floutée : centre de la maille de 0,005° qui contient le lieu.
    approx_latitude: float
    approx_longitude: float
    # Arrondie à la centaine de mètres ; null si l'appelant n'a pas donné sa position.
    distance_m: int | None = None
    status: JobStatus
    is_hidden: bool = False
    cover_url: str | None = None
    candidates_count: int = 0
    created_time: datetime
    is_mine: bool = False
    my_candidate_status: CandidateStatus | None = None
    applications_open: bool = False


class GetJobLocationDetail(SchemaBase):
    """Lieu exact : seulement pour le donneur et les candidats sélectionnés."""

    address: str | None = None
    latitude: float
    longitude: float


class GetJobDiffusionDetail(SchemaBase):
    circle: int
    radius_km: int
    notified_count: int
    next_at: datetime | None = None


class GetJobDetail(GetJobSummaryDetail):
    description: str
    photo_urls: list[str] = Field(default_factory=list)
    required_skill: GetSkillDetail | None = None
    job_type: GetJobTypeDetail | None = None
    started_at: datetime | None = None
    completed_at: datetime | None = None
    # Gestes du goombosend (toujours faux pour les autres) : le serveur revérifie à l'appel.
    can_start: bool = False
    can_complete: bool = False
    can_cancel: bool = False
    # Les avis que je dois encore donner sur ce bara.
    pending_reviews: list[GetPendingReviewDetail] = Field(default_factory=list)
    owner: GetOwnerCardDetail
    cancel_reason: str | None = None
    hidden_reason: str | None = None
    location: GetJobLocationDetail | None = None
    diffusion: GetJobDiffusionDetail | None = None
