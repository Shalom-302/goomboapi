"""Back-office : statistiques, modération des bara, réglages de diffusion."""
from datetime import datetime

from pydantic import Field, field_validator, model_validator
from typing_extensions import Self

from backend.app.client.schema.catalog import GetCategoryDetail, GetSkillDetail
from backend.app.client.schema.report import GetAdminReportDetail
from backend.app.client.schema.review import GetReviewDetail
from backend.common.enums import Commune, JobStatus, PayUnit
from backend.common.schema import SchemaBase


class GetStatsDetail(SchemaBase):
    users_total: int
    users_suspended: int
    reports_open: int
    available_now: int
    jobs_total: int
    jobs_open: int
    jobs_in_progress: int
    # L'indicateur principal du cahier : les bara réellement réalisés.
    jobs_completed: int
    completion_rate_percent: int
    reviews_total: int
    rating_avg_global: float | None = None
    jobs_assigned: int
    jobs_cancelled: int
    jobs_expired: int
    candidates_total: int
    fill_rate_percent: int
    avg_first_candidate_minutes: int | None = None


class GetAdminJobOwnerDetail(SchemaBase):
    id: int
    full_name: str


class GetAdminJobDetail(SchemaBase):
    id: int
    title: str
    category: GetCategoryDetail
    owner: GetAdminJobOwnerDetail
    commune: Commune
    quartier: str
    pay_amount: int
    pay_unit: PayUnit
    workers_needed: int
    accepted_count: int
    candidates_count: int
    scheduled_at: datetime
    status: JobStatus
    is_hidden: bool
    diffusion_circle: int
    created_time: datetime


class GetAdminCircleDetail(SchemaBase):
    circle: int
    notified: int


class GetAdminDiffusionDetail(SchemaBase):
    circle: int
    radius_km: int
    next_at: datetime | None = None
    circles: list[GetAdminCircleDetail] = Field(default_factory=list)


class GetAdminJobFullDetail(GetAdminJobDetail):
    """Fiche d'administration : ni adresse ni position exacte."""

    description: str
    photo_urls: list[str] = Field(default_factory=list)
    hidden_reason: str | None = None
    cancel_reason: str | None = None
    diffusion: GetAdminDiffusionDetail


class GetAdminUserDetail(SchemaBase):
    """Un membre vu du back-office : le téléphone y figure, jamais la position."""

    id: int
    full_name: str
    phone: str | None = None
    photo_url: str | None = None
    commune: Commune | None = None
    quartier: str | None = None
    is_active: bool
    rating_avg: float | None = None
    rating_count: int = 0
    jobs_done: int = 0
    suspended_reason: str | None = None
    is_available: bool = False
    jobs_published: int = 0
    jobs_accepted: int = 0
    reports_against: int = 0
    member_since: datetime
    last_login_time: datetime | None = None


class GetAdminUserFullDetail(GetAdminUserDetail):
    bio: str | None = None
    skills: list[GetSkillDetail] = Field(default_factory=list)
    recent_jobs: list[GetAdminJobDetail] = Field(default_factory=list)
    recent_accepted: list[GetAdminJobDetail] = Field(default_factory=list)
    reports: list[GetAdminReportDetail] = Field(default_factory=list)
    reviews: list[GetReviewDetail] = Field(default_factory=list)


class SuspendUserParam(SchemaBase):
    reason: str = Field(min_length=5, max_length=300)

    @field_validator('reason', mode='before')
    @classmethod
    def _strip(cls, value):
        return value.strip() if isinstance(value, str) else value


class HideJobParam(SchemaBase):
    reason: str = Field(min_length=5, max_length=300)

    @field_validator('reason', mode='before')
    @classmethod
    def _strip(cls, value):
        return value.strip() if isinstance(value, str) else value


class DiffusionSettingBase(SchemaBase):
    first_circle_size: int = Field(ge=1, le=50)
    initial_radius_km: int = Field(ge=1, le=50)
    circle_delay_seconds: int = Field(ge=5, le=86_400)
    radius_steps_km: list[int] = Field(default_factory=list, max_length=4)


class UpdateDiffusionSettingParam(DiffusionSettingBase):
    @model_validator(mode='after')
    def _steps(self) -> Self:
        previous = self.initial_radius_km
        for step in self.radius_steps_km:
            if step <= previous:
                raise ValueError(
                    'Les rayons d’élargissement doivent être strictement croissants et supérieurs au rayon initial.'
                )
            if step > 100:
                raise ValueError('Un rayon d’élargissement ne dépasse pas 100 km.')
            previous = step
        return self


class GetDiffusionSettingDetail(DiffusionSettingBase):
    pass
