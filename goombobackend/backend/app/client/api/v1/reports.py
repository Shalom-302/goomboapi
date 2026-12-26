"""Signaler un bara ou un membre."""
from fastapi import APIRouter, Depends, Request
from fastapi_limiter.depends import RateLimiter

from backend.app.client.schema.report import CreateReportParam
from backend.app.client.service.report_service import report_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/reports', tags=['Signalements'], dependencies=[DependsJwtAuth])


@router.post('', summary='Envoyer un signalement', dependencies=[Depends(RateLimiter(times=10, minutes=10))])
async def reports_create(request: Request, obj: CreateReportParam) -> ResponseModel:
    return response_base.success(request=request, data=await report_service.create(user=request.user, obj=obj))
