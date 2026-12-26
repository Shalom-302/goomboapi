"""Les bara que j'ai acceptés."""
from typing import Annotated

from fastapi import APIRouter, Query, Request

from backend.app.client.schema.common import PAGE_SIZE_DEFAULT, PAGE_SIZE_MAX
from backend.app.client.service.candidate_service import candidate_service
from backend.common.enums import CandidateStatus
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/candidates', tags=['Candidatures'], dependencies=[DependsJwtAuth])


@router.get('/mine', summary='Les bara que j’ai acceptés (et ceux dont je me suis désisté ou écarté)')
async def candidates_mine(
    request: Request,
    status: Annotated[CandidateStatus | None, Query()] = None,
    page: Annotated[int, Query(ge=1)] = 1,
    size: Annotated[int, Query(ge=1, le=PAGE_SIZE_MAX)] = PAGE_SIZE_DEFAULT,
) -> ResponseModel:
    data = await candidate_service.mine(
        user=request.user, status=status.value if status else None, page=page, size=size
    )
    return response_base.success(request=request, data=data)
