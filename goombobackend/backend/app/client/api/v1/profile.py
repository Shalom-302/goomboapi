"""Mon profil et la fiche publique des autres membres."""
from typing import Annotated

from fastapi import APIRouter, Depends, File, Path, Query, Request, UploadFile
from fastapi_limiter.depends import RateLimiter

from backend.app.client.schema.profile import UpdateMyProfileParam
from backend.app.client.schema.common import PAGE_SIZE_DEFAULT, PAGE_SIZE_MAX
from backend.app.client.service.profile_service import profile_service
from backend.app.client.service.review_service import review_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(tags=['Profils'], dependencies=[DependsJwtAuth])


@router.get('/profile/me', summary='Mon profil (créé à la première lecture)')
async def profile_get_me(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await profile_service.get_me(user=request.user))


@router.put(
    '/profile/me', summary='Modifier mon profil et mes compétences',
    dependencies=[Depends(RateLimiter(times=30, minutes=10))],
)
async def profile_update_me(request: Request, obj: UpdateMyProfileParam) -> ResponseModel:
    return response_base.success(request=request, data=await profile_service.update_me(user=request.user, obj=obj))


@router.post(
    '/profile/me/photo', summary='Remplacer ma photo de profil',
    dependencies=[Depends(RateLimiter(times=10, minutes=10))],
)
async def profile_set_photo(request: Request, file: Annotated[UploadFile, File()]) -> ResponseModel:
    return response_base.success(request=request, data=await profile_service.set_photo(user=request.user, file=file))


@router.get('/profiles/{user_id}', summary="Fiche publique d'un membre (jamais de téléphone)")
async def profile_get_public(request: Request, user_id: Annotated[int, Path(ge=1)]) -> ResponseModel:
    return response_base.success(request=request, data=await profile_service.get_public(user_id=user_id))


@router.get('/profiles/{user_id}/reviews', summary="Avis reçus par un membre, récents d'abord")
async def profile_reviews(
    request: Request,
    user_id: Annotated[int, Path(ge=1)],
    page: Annotated[int, Query(ge=1)] = 1,
    size: Annotated[int, Query(ge=1, le=PAGE_SIZE_MAX)] = PAGE_SIZE_DEFAULT,
) -> ResponseModel:
    data = await review_service.received(user_id=user_id, page=page, size=size)
    return response_base.success(request=request, data=data)
