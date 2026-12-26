"""Places prises sur un bara : « J'accepte ce bara », désistement, mise à l'écart."""
from datetime import datetime

from pydantic import Field, model_validator
from typing_extensions import Self

from backend.app.client.schema.job import GetJobSummaryDetail
from backend.app.client.schema.profile import GetPublicProfileDetail
from backend.common.enums import CandidateStatus
from backend.common.schema import SchemaBase


class ApplyJobParam(SchemaBase):
    """Position facultative : ne sert qu'à calculer la distance, elle n'est pas conservée."""

    latitude: float | None = Field(default=None, ge=-90, le=90)
    longitude: float | None = Field(default=None, ge=-180, le=180)

    @model_validator(mode='after')
    def _pair(self) -> Self:
        if (self.latitude is None) != (self.longitude is None):
            raise ValueError('Envoyez la latitude et la longitude ensemble.')
        return self


class ReleaseCandidateParam(SchemaBase):
    candidate_id: int


class GetCandidateDetail(SchemaBase):
    id: int
    job_id: int
    status: CandidateStatus
    distance_m: int | None = None
    created_time: datetime
    decided_at: datetime | None = None


class GetCandidateCardDetail(GetCandidateDetail):
    user: GetPublicProfileDetail


class GetMyCandidateDetail(GetCandidateDetail):
    job: GetJobSummaryDetail
