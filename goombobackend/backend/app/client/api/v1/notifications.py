"""Notifications dans l'application."""
from typing import Annotated

from fastapi import APIRouter, Depends, Path, Query, Request
from fastapi_limiter.depends import RateLimiter

from backend.app.client.schema.common import PAGE_SIZE_DEFAULT, PAGE_SIZE_MAX
from backend.app.client.service.notification_service import notification_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/notifications', tags=['Notifications'], dependencies=[DependsJwtAuth])

WriteLimit = Depends(RateLimiter(times=120, minutes=1))


@router.get('', summary='Mes notifications, récentes d’abord')
async def notifications_list(
    request: Request,
    unread_only: Annotated[bool, Query()] = False,
    page: Annotated[int, Query(ge=1)] = 1,
    size: Annotated[int, Query(ge=1, le=PAGE_SIZE_MAX)] = PAGE_SIZE_DEFAULT,
) -> ResponseModel:
    data = await notification_service.list_mine(user=request.user, unread_only=unread_only, page=page, size=size)
    return response_base.success(request=request, data=data)


@router.get('/unread-count', summary='Nombre de notifications non lues')
async def notifications_unread_count(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await notification_service.unread_count(user=request.user))


@router.post('/read-all', summary='Tout marquer comme lu', dependencies=[WriteLimit])
async def notifications_read_all(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await notification_service.mark_all_read(user=request.user))


@router.post('/{pk}/read', summary='Marquer une notification comme lue', dependencies=[WriteLimit])
async def notifications_read(request: Request, pk: Annotated[int, Path(ge=1)]) -> ResponseModel:
    return response_base.success(request=request, data=await notification_service.mark_read(pk=pk, user=request.user))
