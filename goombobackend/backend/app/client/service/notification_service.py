"""Notifications dans l'application.

``notify`` est le SEUL point d'entrée pour en créer une : le push (FCM) s'y
branchera plus tard sans toucher au reste du métier. Chaque notification est
aussi poussée en temps réel (événement ``notification_new``) une fois la
transaction de l'appelant validée.
"""
from backend.app.client.schema.common import CountDetail, Paged
from backend.app.client.schema.notification import GetNotificationDetail
from backend.app.client.service.tx import after_commit, transaction
from backend.common.enums import NotificationKind
from backend.common.exception import errors
from backend.crud.crud_notification import notification_dao
from backend.crud.paging import fetch_page
from backend.database.db_postgres import async_db_session
from backend.models.notification import Notification
from backend.utils.realtime import realtime
from backend.utils.timezone import timezone

_PENDING = 'goombo_pending_notifications'


def _detail(n: Notification) -> GetNotificationDetail:
    return GetNotificationDetail(
        id=n.id, kind=n.kind, title=n.title, body=n.body, job_id=n.job_id,
        conversation_id=n.conversation_id, is_read=n.is_read, created_time=n.created_time,
    )


def _fit(text: str, limit: int) -> str:
    return text if len(text) <= limit else text[: limit - 1].rstrip() + '…'


async def _publish(notifications: list[Notification]) -> None:
    """Relit les notifications validées et les pousse à leurs destinataires."""
    ids = [n.id for n in notifications if n.id is not None]
    if not ids:
        return
    async with async_db_session() as db:
        rows = await notification_dao.get_many(db, ids)
        unread = await notification_dao.unread_count_map(db, [n.user_id for n in rows])
    for row in rows:
        await realtime.publish(row.user_id, 'notification_new', {
            'notification': _detail(row).model_dump(mode='json'),
            'unread_count': unread.get(row.user_id, 0),
        })


class NotificationService:
    @staticmethod
    async def notify(
        db, *, user_id: int, kind: NotificationKind, title: str, body: str,
        job_id: int | None = None, conversation_id: int | None = None,
    ) -> None:
        """Crée une notification dans la transaction de l'appelant (validée ou annulée avec
        elle). L'événement temps réel part après la validation, si la transaction a été
        ouverte par ``tx.transaction()``."""
        notification = Notification(
            user_id=user_id, kind=kind.value, title=_fit(title, 120), body=_fit(body, 300),
            job_id=job_id, conversation_id=conversation_id,
        )
        db.add(notification)
        pending = db.info.get(_PENDING)
        if pending is None:
            pending = db.info[_PENDING] = []

            async def _flush() -> None:
                await _publish(db.info.pop(_PENDING, []))

            after_commit(db, _flush)
        pending.append(notification)

    @staticmethod
    async def list_mine(*, user, unread_only: bool, page: int, size: int) -> Paged[GetNotificationDetail]:
        async with async_db_session() as db:
            rows, total = await fetch_page(
                db, notification_dao.mine(user_id=user.id, unread_only=unread_only), page, size
            )
            return Paged[GetNotificationDetail].of([_detail(n) for n in rows], total, page, size)

    @staticmethod
    async def unread_count(*, user) -> CountDetail:
        async with async_db_session() as db:
            return CountDetail(count=await notification_dao.unread_count(db, user.id))

    @staticmethod
    async def mark_read(*, pk: int, user) -> GetNotificationDetail:
        async with transaction() as db:
            notification = await notification_dao.get_mine(db, pk, user.id)
            if notification is None:
                raise errors.NotFoundError(msg='Notification introuvable.')
            if not notification.is_read:
                notification.is_read = True
                notification.read_at = timezone.now()
            return _detail(notification)

    @staticmethod
    async def mark_all_read(*, user) -> CountDetail:
        async with transaction() as db:
            return CountDetail(count=await notification_dao.mark_all_read(db, user.id, timezone.now()))


notification_service: NotificationService = NotificationService()
