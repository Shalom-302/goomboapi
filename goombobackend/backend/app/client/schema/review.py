"""Avis croisés : une note de 1 à 5 et « ce qui n'a pas marché »."""
from datetime import datetime

from pydantic import Field, field_validator, model_validator
from typing_extensions import Self

from backend.common.enums import ReviewIssue
from backend.common.schema import SchemaBase

MAX_ISSUES = 5


class CreateReviewParam(SchemaBase):
    target_id: int
    rating: int = Field(ge=1, le=5)
    issues: list[ReviewIssue] = Field(default_factory=list, description="Vide : tout s'est bien passé")
    comment: str | None = Field(default=None, max_length=500)

    @field_validator('comment', mode='before')
    @classmethod
    def _blank(cls, value):
        if isinstance(value, str):
            value = value.strip()
            return value or None
        return value

    @field_validator('issues')
    @classmethod
    def _unique(cls, value: list[ReviewIssue]) -> list[ReviewIssue]:
        unique = list(dict.fromkeys(value))
        if len(unique) > MAX_ISSUES:
            raise ValueError(f'Choisissez {MAX_ISSUES} points au plus.')
        return unique

    @model_validator(mode='after')
    def _explain_low_rating(self) -> Self:
        if self.rating <= 3 and not self.issues and not self.comment:
            raise ValueError("Dites-nous ce qui n'a pas marché.")
        return self


class GetReviewPartyDetail(SchemaBase):
    id: int
    full_name: str
    photo_url: str | None = None


class GetReviewDetail(SchemaBase):
    id: int
    job_id: int
    job_title: str
    author: GetReviewPartyDetail
    target_id: int
    rating: int
    issues: list[ReviewIssue] = Field(default_factory=list)
    comment: str | None = None
    created_time: datetime


class GetPendingReviewJobDetail(SchemaBase):
    id: int
    title: str
    completed_at: datetime | None = None


class GetPendingReviewDetail(SchemaBase):
    """Un avis que je dois encore donner."""

    job: GetPendingReviewJobDetail
    target: GetReviewPartyDetail
    # Choisit la famille de « ce qui n'a pas marché » à proposer.
    target_is_owner: bool
