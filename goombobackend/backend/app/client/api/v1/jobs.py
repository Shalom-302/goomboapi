"""Les bara : recherche, publication, acceptation (premier arrivé, premier pris), conversations."""
from typing import Annotated

from fastapi import APIRouter, Depends, File, Path, Query, Request, UploadFile
from fastapi_limiter.depends import RateLimiter

from backend.app.client.schema.candidate import ApplyJobParam, ReleaseCandidateParam
from backend.app.client.schema.common import PAGE_SIZE_DEFAULT, PAGE_SIZE_MAX
from backend.app.client.schema.conversation import OpenConversationParam
from backend.app.client.schema.job import CancelJobParam, CreateJobParam, UpdateJobParam
from backend.app.client.schema.review import CreateReviewParam
from backend.app.client.service.candidate_service import candidate_service
from backend.app.client.service.conversation_service import conversation_service
from backend.app.client.service.job_service import job_service
from backend.app.client.service.review_service import review_service
from backend.common.enums import Commune, JobSort, JobStatus
from backend.common.exception import errors
from backend.common.response.response_schema import ResponseModel, response_base
from backend.common.security.jwt import DependsJwtAuth

router = APIRouter(prefix='/jobs', tags=['Bara'], dependencies=[DependsJwtAuth])

JobId = Annotated[int, Path(ge=1)]
Page = Annotated[int, Query(ge=1)]
Size = Annotated[int, Query(ge=1, le=PAGE_SIZE_MAX)]
Lat = Annotated[float | None, Query(ge=-90, le=90)]
Lng = Annotated[float | None, Query(ge=-180, le=180)]
WriteLimit = Depends(RateLimiter(times=60, minutes=10))


def _point(lat: float | None, lng: float | None) -> tuple[float, float] | None:
    if (lat is None) != (lng is None):
        raise errors.RequestError(msg='Envoyez lat et lng ensemble.')
    return (lat, lng) if lat is not None else None


# Les chemins fixes sont déclarés avant « /{pk} ».
@router.get('/nearby', summary='Bara aux candidatures ouvertes autour de moi, du plus proche au plus lointain')
async def jobs_nearby(
    request: Request,
    lat: Annotated[float, Query(ge=-90, le=90)],
    lng: Annotated[float, Query(ge=-180, le=180)],
    radius_km: Annotated[int, Query(ge=1, le=50)] = 5,
    category_id: Annotated[int | None, Query(ge=1)] = None,
) -> ResponseModel:
    data = await job_service.nearby(user=request.user, lat=lat, lng=lng, radius_km=radius_km, category_id=category_id)
    return response_base.success(request=request, data=data)


@router.get('/mine', summary="Les bara que j'ai publiés")
async def jobs_mine(
    request: Request,
    status: Annotated[JobStatus | None, Query()] = None,
    page: Page = 1,
    size: Size = PAGE_SIZE_DEFAULT,
) -> ResponseModel:
    data = await job_service.mine(user=request.user, status=status.value if status else None, page=page, size=size)
    return response_base.success(request=request, data=data)


@router.post('/photos', summary="Téléverser une photo de bara", dependencies=[WriteLimit])
async def jobs_upload_photo(request: Request, file: Annotated[UploadFile, File()]) -> ResponseModel:
    return response_base.success(request=request, data=await job_service.upload_photo(user=request.user, file=file))


@router.get('', summary='Explorer les bara aux candidatures ouvertes')
async def jobs_search(
    request: Request,
    q: Annotated[str | None, Query(max_length=100)] = None,
    category_id: Annotated[int | None, Query(ge=1)] = None,
    commune: Annotated[Commune | None, Query()] = None,
    pay_min: Annotated[int | None, Query(ge=0)] = None,
    sort: Annotated[JobSort, Query()] = JobSort.RECENT,
    lat: Lat = None,
    lng: Lng = None,
    page: Page = 1,
    size: Size = PAGE_SIZE_DEFAULT,
) -> ResponseModel:
    data = await job_service.search(
        user=request.user, q=q, category_id=category_id, commune=commune.value if commune else None,
        pay_min=pay_min, sort=sort.value, point=_point(lat, lng), page=page, size=size,
    )
    return response_base.success(request=request, data=data)


@router.post('', summary='Publier un bara (lance le premier cercle de diffusion)', dependencies=[
    Depends(RateLimiter(times=20, minutes=10)),
])
async def jobs_create(request: Request, obj: CreateJobParam) -> ResponseModel:
    return response_base.success(request=request, data=await job_service.create(user=request.user, obj=obj))


@router.get('/{pk}', summary="Fiche d'un bara")
async def jobs_get(request: Request, pk: JobId, lat: Lat = None, lng: Lng = None) -> ResponseModel:
    data = await job_service.get(pk=pk, user=request.user, point=_point(lat, lng))
    return response_base.success(request=request, data=data)


@router.patch('/{pk}', summary='Modifier mon bara', dependencies=[WriteLimit])
async def jobs_update(request: Request, pk: JobId, obj: UpdateJobParam) -> ResponseModel:
    return response_base.success(request=request, data=await job_service.update(pk=pk, user=request.user, obj=obj))


@router.post('/{pk}/cancel', summary='Annuler mon bara', dependencies=[WriteLimit])
async def jobs_cancel(request: Request, pk: JobId, obj: CancelJobParam) -> ResponseModel:
    return response_base.success(request=request, data=await job_service.cancel(pk=pk, user=request.user, obj=obj))


@router.post('/{pk}/start', summary='Démarrer le bara (goombosend)', dependencies=[WriteLimit])
async def jobs_start(request: Request, pk: JobId) -> ResponseModel:
    return response_base.success(request=request, data=await job_service.start(pk=pk, user=request.user))


@router.post('/{pk}/complete', summary='Terminer le bara (goombosend)', dependencies=[WriteLimit])
async def jobs_complete(request: Request, pk: JobId) -> ResponseModel:
    return response_base.success(request=request, data=await job_service.complete(pk=pk, user=request.user))


@router.post('/{pk}/reviews', summary="Donner mon avis sur l'autre partie", dependencies=[WriteLimit])
async def jobs_review(request: Request, pk: JobId, obj: CreateReviewParam) -> ResponseModel:
    data = await review_service.create(job_id=pk, user=request.user, obj=obj)
    return response_base.success(request=request, data=data)


@router.post('/{pk}/apply', summary='« J’accepte ce bara » : pris tout de suite s’il reste une place', dependencies=[
    WriteLimit,
])
async def jobs_apply(request: Request, pk: JobId, obj: ApplyJobParam | None = None) -> ResponseModel:
    data = await candidate_service.apply(pk=pk, user=request.user, obj=obj or ApplyJobParam())
    return response_base.success(request=request, data=data)


@router.post('/{pk}/withdraw', summary='Me désister', dependencies=[WriteLimit])
async def jobs_withdraw(request: Request, pk: JobId) -> ResponseModel:
    return response_base.success(request=request, data=await candidate_service.withdraw(pk=pk, user=request.user))


@router.get('/{pk}/candidates', summary="L'équipe de mon bara")
async def jobs_candidates(request: Request, pk: JobId) -> ResponseModel:
    return response_base.success(request=request, data=await candidate_service.list_for_job(pk=pk, user=request.user))


@router.post('/{pk}/release', summary='Écarter un goomboiste (la place se rouvre)', dependencies=[WriteLimit])
async def jobs_release(request: Request, pk: JobId, obj: ReleaseCandidateParam) -> ResponseModel:
    return response_base.success(request=request, data=await candidate_service.release(pk=pk, user=request.user, obj=obj))


@router.post('/{pk}/conversations', summary='Ouvrir ou retrouver la conversation de ce bara', dependencies=[WriteLimit])
async def jobs_open_conversation(
    request: Request, pk: JobId, obj: OpenConversationParam | None = None
) -> ResponseModel:
    data = await conversation_service.open(job_id=pk, user=request.user, obj=obj or OpenConversationParam())
    return response_base.success(request=request, data=data)
