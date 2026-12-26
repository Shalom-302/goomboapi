"""Back-office GOOMBO : chiffres, membres (goomboistes et goombosends), signalements,
référentiels, modération des bara, réglages de diffusion."""
from typing import Annotated, Literal

from fastapi import APIRouter, Path, Query, Request

from backend.app.client.schema.backoffice import HideJobParam, SuspendUserParam, UpdateDiffusionSettingParam
from backend.app.client.schema.catalog import (
    CreateCategoryParam,
    CreateJobTypeParam,
    CreateSkillParam,
    UpdateCategoryParam,
    UpdateJobTypeParam,
    UpdateSkillParam,
)
from backend.app.client.schema.common import PAGE_SIZE_DEFAULT, PAGE_SIZE_MAX
from backend.app.client.schema.report import ResolveReportParam
from backend.app.client.service.backoffice_service import backoffice_service
from backend.common.enums import JobStatus, ReportReason, ReportStatus
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.permissions import DependsAdmin

router = APIRouter(prefix='/backoffice', tags=['Back-office'], dependencies=[DependsAdmin])

Pk = Annotated[int, Path(ge=1)]
PageQuery = Annotated[int, Query(ge=1)]
SizeQuery = Annotated[int, Query(ge=1, le=PAGE_SIZE_MAX)]


@router.get('/stats', summary='Chiffres du tableau de bord')
async def backoffice_stats(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.stats())


@router.get('/users', summary='Membres : goomboistes et donneurs de bara')
async def backoffice_users(
    request: Request,
    q: Annotated[str | None, Query(max_length=100, description='Nom ou téléphone')] = None,
    suspended: Annotated[bool | None, Query()] = None,
    role: Annotated[Literal['goomboiste', 'goombosend'] | None, Query()] = None,
    page: PageQuery = 1,
    size: SizeQuery = PAGE_SIZE_DEFAULT,
) -> ResponseModel:
    data = await backoffice_service.users(q=q, suspended=suspended, role=role, page=page, size=size)
    return response_base.success(request=request, data=data)


@router.get('/users/{pk}', summary="Fiche d'un membre (jamais de position)")
async def backoffice_user(request: Request, pk: Pk) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.user(pk=pk))


@router.post('/users/{pk}/suspend', summary='Suspendre un compte (motif obligatoire)')
async def backoffice_suspend_user(request: Request, pk: Pk, obj: SuspendUserParam) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.suspend_user(pk=pk, obj=obj))


@router.post('/users/{pk}/reactivate', summary='Réactiver un compte')
async def backoffice_reactivate_user(request: Request, pk: Pk) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.reactivate_user(pk=pk))


@router.get('/reports', summary='Signalements, ceux à traiter d’abord')
async def backoffice_reports(
    request: Request,
    status: Annotated[ReportStatus | None, Query()] = None,
    reason: Annotated[ReportReason | None, Query()] = None,
    page: PageQuery = 1,
    size: SizeQuery = PAGE_SIZE_DEFAULT,
) -> ResponseModel:
    data = await backoffice_service.reports(
        status=status.value if status else None, reason=reason.value if reason else None, page=page, size=size
    )
    return response_base.success(request=request, data=data)


@router.get('/reports/{pk}', summary="Fiche d'un signalement")
async def backoffice_report(request: Request, pk: Pk) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.report(pk=pk))


@router.post('/reports/{pk}/resolve', summary='Traiter ou classer un signalement')
async def backoffice_resolve_report(request: Request, pk: Pk, obj: ResolveReportParam) -> ResponseModel:
    data = await backoffice_service.resolve_report(pk=pk, admin=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.get('/categories', summary='Toutes les catégories, actives ou non')
async def backoffice_categories(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.categories())


@router.post('/categories', summary='Créer une catégorie')
async def backoffice_create_category(request: Request, obj: CreateCategoryParam) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.create_category(obj=obj))


@router.patch('/categories/{pk}', summary='Renommer, ordonner, activer ou désactiver une catégorie')
async def backoffice_update_category(request: Request, pk: Pk, obj: UpdateCategoryParam) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.update_category(pk=pk, obj=obj))


@router.get('/job-types', summary='Le catalogue des bara, actifs ou non')
async def backoffice_job_types(
    request: Request,
    category_id: Annotated[int | None, Query(ge=1)] = None,
    q: Annotated[str | None, Query(max_length=80)] = None,
    page: PageQuery = 1,
    size: SizeQuery = PAGE_SIZE_MAX,
) -> ResponseModel:
    data = await backoffice_service.job_types(category_id=category_id, q=q, page=page, size=size)
    return response_base.success(request=request, data=data)


@router.post('/job-types', summary='Ajouter un type de bara au catalogue')
async def backoffice_create_job_type(request: Request, obj: CreateJobTypeParam) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.create_job_type(obj=obj))


@router.patch('/job-types/{pk}', summary='Renommer, déplacer, ordonner, activer ou désactiver un type de bara')
async def backoffice_update_job_type(request: Request, pk: Pk, obj: UpdateJobTypeParam) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.update_job_type(pk=pk, obj=obj))


@router.get('/skills', summary='Toutes les compétences, actives ou non')
async def backoffice_skills(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.skills())


@router.post('/skills', summary='Créer une compétence')
async def backoffice_create_skill(request: Request, obj: CreateSkillParam) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.create_skill(obj=obj))


@router.patch('/skills/{pk}', summary='Renommer, ordonner, activer ou désactiver une compétence')
async def backoffice_update_skill(request: Request, pk: Pk, obj: UpdateSkillParam) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.update_skill(pk=pk, obj=obj))


@router.get('/jobs', summary='Tous les bara')
async def backoffice_jobs(
    request: Request,
    status: Annotated[JobStatus | None, Query()] = None,
    hidden: Annotated[bool | None, Query()] = None,
    q: Annotated[str | None, Query(max_length=100)] = None,
    page: Annotated[int, Query(ge=1)] = 1,
    size: Annotated[int, Query(ge=1, le=PAGE_SIZE_MAX)] = PAGE_SIZE_DEFAULT,
) -> ResponseModel:
    data = await backoffice_service.jobs(
        status=status.value if status else None, hidden=hidden, q=q, page=page, size=size
    )
    return response_base.success(request=request, data=data)


@router.get('/jobs/{pk}', summary="Fiche d'un bara (sans adresse ni position exacte)")
async def backoffice_job(request: Request, pk: Pk) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.job(pk=pk))


@router.post('/jobs/{pk}/hide', summary='Masquer un bara (motif obligatoire)')
async def backoffice_hide_job(request: Request, pk: Pk, obj: HideJobParam) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.hide_job(pk=pk, obj=obj))


@router.post('/jobs/{pk}/unhide', summary='Réafficher un bara')
async def backoffice_unhide_job(request: Request, pk: Pk) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.unhide_job(pk=pk))


@router.post('/jobs/{pk}/diffuse-next', summary='Forcer le cercle de diffusion suivant')
async def backoffice_diffuse_next(request: Request, pk: Pk) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.diffuse_next(pk=pk))


@router.get('/diffusion-settings', summary='Réglages du moteur de diffusion')
async def backoffice_diffusion_settings(request: Request) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.diffusion_settings())


@router.put('/diffusion-settings', summary='Modifier les réglages (appliqués aux prochains cercles)')
async def backoffice_update_diffusion_settings(request: Request, obj: UpdateDiffusionSettingParam) -> ResponseModel:
    return response_base.success(request=request, data=await backoffice_service.update_diffusion_settings(obj=obj))
