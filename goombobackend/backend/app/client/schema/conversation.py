"""Messagerie : conversations entre un donneur et un goomboiste, messages en texte seul."""
from datetime import datetime

from pydantic import Field, field_validator

from backend.common.enums import JobStatus
from backend.common.schema import SchemaBase


class OpenConversationParam(SchemaBase):
    """Le goomboiste n'envoie rien ; le donneur précise le candidat."""

    user_id: int | None = None


class CreateMessageParam(SchemaBase):
    body: str = Field(min_length=1, max_length=1000)

    @field_validator('body', mode='before')
    @classmethod
    def _strip(cls, value):
        return value.strip() if isinstance(value, str) else value


class GetMessageDetail(SchemaBase):
    id: int
    conversation_id: int
    sender_id: int
    body: str
    created_time: datetime
    is_mine: bool


class GetConversationJobDetail(SchemaBase):
    id: int
    title: str
    status: JobStatus


class GetConversationPartyDetail(SchemaBase):
    id: int
    full_name: str
    photo_url: str | None = None


class GetConversationSummaryDetail(SchemaBase):
    id: int
    job: GetConversationJobDetail
    other: GetConversationPartyDetail
    i_am_owner: bool
    last_message: GetMessageDetail | None = None
    unread_count: int = 0
    can_write: bool = False
