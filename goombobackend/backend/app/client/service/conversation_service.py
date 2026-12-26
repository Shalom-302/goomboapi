"""Messagerie entre le donneur d'un bara et un goomboiste qui l'a accepté.

- Une conversation n'existe qu'avec une ligne ``accepted`` ; elle est créée à la
  première ouverture.
- ``can_write`` : ligne ``accepted`` ET bara ``broadcasting``,
  ``open`` ou ``assigned``. Sinon elle reste lisible, plus personne n'écrit.
- Visible des deux parties seulement (403 pour tout autre, administrateur compris).
- Toute écriture passe par REST ; le WebSocket ne fait que pousser, après la
  validation de la transaction. Le téléphone n'est jamais montré.
"""
from backend.app.client.schema.common import CountDetail, Paged
from backend.app.client.schema.conversation import (
    CreateMessageParam,
    GetConversationJobDetail,
    GetConversationPartyDetail,
    GetConversationSummaryDetail,
    GetMessageDetail,
    OpenConversationParam,
)
from backend.app.client.service.job_service import get_visible
from backend.app.client.service.notification_service import notification_service
from backend.app.client.service.profile_service import display_name, photo_url
from backend.app.client.service.tx import push_after_commit, transaction
from backend.common.enums import CandidateStatus, JobStatus, NotificationKind
from backend.common.exception import errors
from backend.crud.crud_candidate import candidate_dao
from backend.crud.crud_conversation import conversation_dao
from backend.crud.crud_job import job_dao
from backend.crud.crud_notification import notification_dao
from backend.crud.crud_profile import profile_dao
from backend.crud.paging import fetch_page
from backend.database.db_postgres import async_db_session
from backend.models.conversation import Conversation, Message
from backend.models.job import Job
from backend.utils.timezone import timezone

_LIVE_CANDIDATE = (CandidateStatus.ACCEPTED.value,)
_LIVE_JOB = (
    JobStatus.BROADCASTING.value, JobStatus.OPEN.value, JobStatus.ASSIGNED.value, JobStatus.IN_PROGRESS.value,
)
NOT_FOUND = 'Conversation introuvable.'


def message_detail(message: Message, viewer_id: int) -> GetMessageDetail:
    return GetMessageDetail(
        id=message.id, conversation_id=message.conversation_id, sender_id=message.sender_id,
        body=message.body, created_time=message.created_time, is_mine=message.sender_id == viewer_id,
    )


def _can_write(job: Job, candidate_status: str | None) -> bool:
    return candidate_status in _LIVE_CANDIDATE and job.status in _LIVE_JOB


async def _summaries(db, conversations: list[Conversation], viewer_id: int) -> list[GetConversationSummaryDetail]:
    jobs = await job_dao.get_map(db, [c.job_id for c in conversations])
    statuses = await candidate_dao.status_by_pair(db, [(c.job_id, c.worker_id) for c in conversations])
    last = await conversation_dao.last_messages(db, [c.id for c in conversations])
    other_ids = []
    for c in conversations:
        job = jobs[c.job_id]
        other_ids.append(c.worker_id if job.owner_id == viewer_id else job.owner_id)
    users = await profile_dao.users_map(db, other_ids)
    profiles = await profile_dao.get_map(db, other_ids)
    result = []
    for c, other_id in zip(conversations, other_ids):
        job = jobs[c.job_id]
        i_am_owner = job.owner_id == viewer_id
        row = users.get(other_id)
        profile = profiles.get(other_id)
        message = last.get(c.id)
        result.append(GetConversationSummaryDetail(
            id=c.id,
            job=GetConversationJobDetail(id=job.id, title=job.title, status=job.status),
            other=GetConversationPartyDetail(
                id=other_id, full_name=display_name(row.full_name if row else None),
                photo_url=photo_url(profile.photo_key) if profile else None,
            ),
            i_am_owner=i_am_owner,
            last_message=message_detail(message, viewer_id) if message else None,
            unread_count=c.owner_unread if i_am_owner else c.worker_unread,
            can_write=_can_write(job, statuses.get((c.job_id, c.worker_id))),
        ))
    return result


async def _get_party(db, pk: int, user, *, for_update: bool = False) -> tuple[Conversation, Job]:
    """La conversation et son bara, pour l'une des deux parties seulement."""
    conversation = await conversation_dao.get(db, pk, for_update=for_update)
    job = await job_dao.get(db, conversation.job_id) if conversation is not None else None
    if conversation is None or job is None:
        raise errors.NotFoundError(msg=NOT_FOUND)
    if user.id not in (conversation.worker_id, job.owner_id):
        raise errors.ForbiddenError(msg='Cette conversation ne vous concerne pas.')
    return conversation, job


class ConversationService:
    @staticmethod
    async def open(*, job_id: int, user, obj: OpenConversationParam) -> GetConversationSummaryDetail:
        async with transaction() as db:
            # Verrou sur le bara : deux ouvertures simultanées ne créent qu'une conversation.
            job = await get_visible(db, job_id, user, for_update=True)
            if job.owner_id == user.id:
                if obj.user_id is None or obj.user_id == user.id:
                    raise errors.RequestError(msg='Précisez le goomboiste à qui vous voulez écrire.')
                worker_id = obj.user_id
            else:
                worker_id = user.id
            conversation = await conversation_dao.get_for(db, job.id, worker_id)
            if conversation is None:
                candidate = await candidate_dao.get_for(db, job.id, worker_id)
                if candidate is None or candidate.status not in _LIVE_CANDIDATE:
                    raise errors.RequestError(
                        msg="Cette personne n'a pas accepté ce bara."
                        if job.owner_id == user.id
                        else 'Vous pourrez écrire une fois le bara accepté.'
                    )
                conversation = Conversation(job_id=job.id, worker_id=worker_id)
                db.add(conversation)
                await db.flush()
            return (await _summaries(db, [conversation], user.id))[0]

    @staticmethod
    async def list_mine(*, user, page: int, size: int) -> Paged[GetConversationSummaryDetail]:
        async with async_db_session() as db:
            rows, total = await fetch_page(db, conversation_dao.mine(user_id=user.id), page, size)
            return Paged[GetConversationSummaryDetail].of(await _summaries(db, rows, user.id), total, page, size)

    @staticmethod
    async def unread_count(*, user) -> CountDetail:
        async with async_db_session() as db:
            return CountDetail(count=await conversation_dao.unread_total(db, user.id))

    @staticmethod
    async def messages(*, pk: int, user, before_id: int | None, size: int) -> list[GetMessageDetail]:
        async with async_db_session() as db:
            conversation, _ = await _get_party(db, pk, user)
            rows = await conversation_dao.messages(db, conversation.id, before_id=before_id, size=size)
            return [message_detail(m, user.id) for m in rows]

    @staticmethod
    async def send(*, pk: int, user, obj: CreateMessageParam) -> GetMessageDetail:
        async with transaction() as db:
            conversation, job = await _get_party(db, pk, user, for_update=True)
            candidate = await candidate_dao.get_for(db, job.id, conversation.worker_id)
            if not _can_write(job, candidate.status if candidate else None):
                raise errors.RequestError(msg='Cette conversation est terminée.')
            i_am_owner = job.owner_id == user.id
            other_id = conversation.worker_id if i_am_owner else job.owner_id
            message = Message(conversation_id=conversation.id, sender_id=user.id, body=obj.body)
            db.add(message)
            await db.flush()
            await db.refresh(message)
            conversation.last_message_at = message.created_time
            if i_am_owner:
                first_unread = conversation.worker_unread == 0
                conversation.worker_unread += 1
            else:
                first_unread = conversation.owner_unread == 0
                conversation.owner_unread += 1
            # Une notification par salve : seulement quand l'autre n'avait rien à lire.
            if first_unread:
                await notification_service.notify(
                    db, user_id=other_id, kind=NotificationKind.MESSAGE_NEW, job_id=job.id,
                    conversation_id=conversation.id, title='Nouveau message',
                    body=f'{display_name(user.full_name)} : {obj.body}',
                )
            # L'autre partie, et les autres appareils de l'auteur (is_mine vu de chacun).
            for recipient in (other_id, user.id):
                push_after_commit(db, recipient, 'message_new', {
                    'conversation_id': conversation.id,
                    'message': message_detail(message, recipient).model_dump(mode='json'),
                })
            return message_detail(message, user.id)

    @staticmethod
    async def mark_read(*, pk: int, user) -> GetConversationSummaryDetail:
        async with transaction() as db:
            conversation, job = await _get_party(db, pk, user, for_update=True)
            i_am_owner = job.owner_id == user.id
            had_unread = (conversation.owner_unread if i_am_owner else conversation.worker_unread) > 0
            if had_unread:
                if i_am_owner:
                    conversation.owner_unread = 0
                else:
                    conversation.worker_unread = 0
                await db.flush()
                push_after_commit(
                    db, conversation.worker_id if i_am_owner else job.owner_id,
                    'conversation_read', {'conversation_id': conversation.id},
                )
            # La notification « Nouveau message » de cette conversation n'a plus lieu d'être non lue.
            await notification_dao.mark_conversation_read(db, user.id, conversation.id, timezone.now())
            return (await _summaries(db, [conversation], user.id))[0]


conversation_service: ConversationService = ConversationService()
