"""Avis : ceux que je dois encore donner."""
from fastapi import APIRouter, Request

from backend.app.client.service.review_service import review_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/reviews', tags=['Avis'], dependencies=[DependsJwtAuth])


@router.get('/pending', summary='Les avis que je dois encore donner (bara finis depuis moins de 30 jours)')
async def reviews_pending(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await review_service.pending(user=request.user))
