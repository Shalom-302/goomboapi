"""Référentiels : catégories, catalogue des bara, compétences, communes du Grand Abidjan."""
from typing import Annotated

from fastapi import APIRouter, Query, Request

from backend.app.client.service.catalog_service import catalog_service
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(tags=['Référentiels'])


@router.get('/categories', summary='Catégories actives (public)')
async def catalog_categories(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await catalog_service.categories())


@router.get('/job-types', summary='Le catalogue des bara, en un appel (public)')
async def catalog_job_types(
    request: Request,
    category_id: Annotated[int | None, Query(ge=1)] = None,
    q: Annotated[str | None, Query(max_length=80, description='Filtre sur le nom, sans casse ni accent')] = None,
) -> ResponseModel:
    return response_base.success(request=request, data=await catalog_service.job_types(category_id=category_id, q=q))


@router.get('/skills', summary='Compétences actives', dependencies=[DependsJwtAuth])
async def catalog_skills(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await catalog_service.skills())


@router.get('/communes', summary='Les 13 communes et leur centre (public)')
async def catalog_communes(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await catalog_service.communes())
