"""Notifications dans l'application."""
from datetime import datetime

from backend.common.enums import NotificationKind
from backend.common.schema import SchemaBase


class GetNotificationDetail(SchemaBase):
    id: int
    kind: NotificationKind
    title: str
    body: str
    job_id: int | None = None
    conversation_id: int | None = None
    is_read: bool
    created_time: datetime
