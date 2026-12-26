"""Signalements : un bara ou un membre, traités au back-office."""
from datetime import datetime
from typing import Literal

from pydantic import Field, field_validator, model_validator
from typing_extensions import Self

from backend.common.enums import JobStatus, ReportReason, ReportStatus
from backend.common.schema import SchemaBase


def _strip(value):
    return value.strip() if isinstance(value, str) else value


class CreateReportParam(SchemaBase):
    target_user_id: int | None = None
    job_id: int | None = None
    reason: ReportReason
    details: str = Field(min_length=10, max_length=1000)

    _details = field_validator('details', mode='before')(_strip)

    @model_validator(mode='after')
    def _target(self) -> Self:
        if self.target_user_id is None and self.job_id is None:
            raise ValueError('Précisez le bara ou la personne que vous signalez.')
        return self


class GetReportDetail(SchemaBase):
    id: int
    reason: ReportReason
    details: str
    status: ReportStatus
    job_id: int | None = None
    target_user_id: int | None = None
    created_time: datetime


# --- Back-office -------------------------------------------------------------
class ResolveReportParam(SchemaBase):
    status: Literal['resolved', 'dismissed']
    admin_note: str = Field(min_length=5, max_length=1000)

    _note = field_validator('admin_note', mode='before')(_strip)


class GetReportPartyDetail(SchemaBase):
    id: int
    full_name: str


class GetReportTargetDetail(GetReportPartyDetail):
    is_active: bool


class GetReportJobDetail(SchemaBase):
    id: int
    title: str
    status: JobStatus
    is_hidden: bool


class GetAdminReportDetail(SchemaBase):
    id: int
    reason: ReportReason
    details: str
    status: ReportStatus
    reporter: GetReportPartyDetail
    target_user: GetReportTargetDetail | None = None
    job: GetReportJobDetail | None = None
    admin_note: str | None = None
    resolved_at: datetime | None = None
    created_time: datetime
