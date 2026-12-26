"""Messagerie : toute écriture passe ici ; le WebSocket (/ws) ne fait que pousser."""
from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query, Request
from fastapi_limiter.depends import RateLimiter

from backend.app.client.schema.common import PAGE_SIZE_DEFAULT, PAGE_SIZE_MAX
from backend.app.client.schema.conversation import CreateMessageParam
from backend.app.client.service.conversation_service import conversation_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/conversations', tags=['Messagerie'], dependencies=[DependsJwtAuth])

ConversationId = Annotated[int, Path(ge=1)]


@router.get('', summary='Mes conversations, dernier message d’abord')
async def conversations_list(
    request: Request,
    page: Annotated[int, Query(ge=1)] = 1,
    size: Annotated[int, Query(ge=1, le=PAGE_SIZE_MAX)] = PAGE_SIZE_DEFAULT,
) -> ResponseModel:
    data = await conversation_service.list_mine(user=request.user, page=page, size=size)
    return response_base.success(request=request, data=data)


@router.get('/unread-count', summary='Total de mes messages non lus')
async def conversations_unread_count(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await conversation_service.unread_count(user=request.user))


@router.get('/{pk}/messages', summary="Messages d'une conversation, du plus récent au plus ancien")
async def conversations_messages(
    request: Request,
    pk: ConversationId,
    before_id: Annotated[int | None, Query(ge=1)] = None,
    size: Annotated[int, Query(ge=1, le=50)] = 30,
) -> ResponseModel:
    data = await conversation_service.messages(pk=pk, user=request.user, before_id=before_id, size=size)
    return response_base.success(request=request, data=data)


@router.post(
    '/{pk}/messages', summary='Envoyer un message',
    dependencies=[Depends(RateLimiter(times=60, minutes=1))],
)
async def conversations_send(request: Request, pk: ConversationId, obj: CreateMessageParam) -> ResponseModel:
    return response_base.success(request=request, data=await conversation_service.send(pk=pk, user=request.user, obj=obj))


@router.post(
    '/{pk}/read', summary='Marquer la conversation comme lue',
    dependencies=[Depends(RateLimiter(times=120, minutes=1))],
)
async def conversations_read(request: Request, pk: ConversationId) -> ResponseModel:
    return response_base.success(request=request, data=await conversation_service.mark_read(pk=pk, user=request.user))
