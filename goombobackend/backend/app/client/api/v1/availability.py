"""Disponibilité des goomboistes : « Je suis disponible »."""
from typing import Annotated

from fastapi import APIRouter, Depends, Query, Request
from fastapi_limiter.depends import RateLimiter

from backend.app.client.schema.availability import ActivateAvailabilityParam
from backend.app.client.service.availability_service import availability_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/availability', tags=['Disponibilité'], dependencies=[DependsJwtAuth])


@router.get('/me', summary='Ma disponibilité')
async def availability_get_me(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await availability_service.get_me(user=request.user))


@router.post(
    '/activate', summary='Me rendre disponible ou prolonger de 2 h',
    dependencies=[Depends(RateLimiter(times=30, minutes=10))],
)
async def availability_activate(request: Request, obj: ActivateAvailabilityParam) -> ResponseModel:
    return response_base.success(request=request, data=await availability_service.activate(user=request.user, obj=obj))


@router.post(
    '/deactivate', summary='Me rendre indisponible (efface ma position)',
    dependencies=[Depends(RateLimiter(times=30, minutes=10))],
)
async def availability_deactivate(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await availability_service.deactivate(user=request.user))


@router.get('/nearby', summary="Goomboistes disponibles autour d'un point, par mailles")
async def availability_nearby(
    request: Request,
    lat: Annotated[float, Query(ge=-90, le=90)],
    lng: Annotated[float, Query(ge=-180, le=180)],
    radius_km: Annotated[int, Query(ge=1, le=50)] = 5,
) -> ResponseModel:
    data = await availability_service.nearby(user=request.user, lat=lat, lng=lng, radius_km=radius_km)
    return response_base.success(request=request, data=data)
