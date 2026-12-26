"""Signalements.

- Signaler un bara : tout membre qui peut le voir.
- Signaler une personne : seulement si l'on a partagé un bara avec elle (donneur
  et goomboiste ``accepted``, ``rejected`` ou ``withdrawn`` de ce bara).
- On ne se signale pas soi-même ; un seul signalement ouvert par (auteur,
  personne visée, bara).
"""
from backend.app.client.schema.report import (
    CreateReportParam,
    GetAdminReportDetail,
    GetReportDetail,
    GetReportJobDetail,
    GetReportPartyDetail,
    GetReportTargetDetail,
)
from backend.app.client.service.job_service import get_visible
from backend.app.client.service.profile_service import display_name
from backend.app.client.service.tx import transaction
from backend.common.enums import CandidateStatus
from backend.common.exception import errors
from backend.crud.crud_candidate import candidate_dao
from backend.crud.crud_job import job_dao
from backend.crud.crud_profile import profile_dao
from backend.crud.crud_report import report_dao
from backend.models.report import Report

_SHARED = (CandidateStatus.ACCEPTED.value, CandidateStatus.REJECTED.value, CandidateStatus.WITHDRAWN.value)


def report_detail(report: Report) -> GetReportDetail:
    return GetReportDetail(
        id=report.id, reason=report.reason, details=report.details, status=report.status,
        job_id=report.job_id, target_user_id=report.target_user_id, created_time=report.created_time,
    )


async def admin_reports(db, reports: list[Report]) -> list[GetAdminReportDetail]:
    """Signalements tels que le back-office les lit (auteur, personne visée, bara)."""
    user_ids = [r.reporter_id for r in reports] + [r.target_user_id for r in reports if r.target_user_id]
    users = await profile_dao.users_map(db, user_ids)
    jobs = await job_dao.get_map(db, [r.job_id for r in reports if r.job_id])
    result = []
    for r in reports:
        reporter = users.get(r.reporter_id)
        target = users.get(r.target_user_id) if r.target_user_id else None
        job = jobs.get(r.job_id) if r.job_id else None
        result.append(GetAdminReportDetail(
            id=r.id, reason=r.reason, details=r.details, status=r.status,
            reporter=GetReportPartyDetail(
                id=r.reporter_id, full_name=display_name(reporter.full_name if reporter else None)
            ),
            target_user=GetReportTargetDetail(
                id=target.id, full_name=display_name(target.full_name), is_active=bool(target.status)
            ) if target else None,
            job=GetReportJobDetail(
                id=job.id, title=job.title, status=job.status, is_hidden=job.is_hidden
            ) if job else None,
            admin_note=r.admin_note, resolved_at=r.resolved_at, created_time=r.created_time,
        ))
    return result


class ReportService:
    @staticmethod
    async def create(*, user, obj: CreateReportParam) -> GetReportDetail:
        if obj.target_user_id == user.id:
            raise errors.RequestError(msg='Vous ne pouvez pas vous signaler vous-même.')
        async with transaction() as db:
            await profile_dao.lock_user(db, user.id)  # deux envois simultanés : un seul signalement
            job = await get_visible(db, obj.job_id, user) if obj.job_id is not None else None
            if obj.target_user_id is None:
                if job.owner_id == user.id:
                    raise errors.RequestError(msg='Vous ne pouvez pas signaler votre propre bara.')
            else:
                if job is None:
                    raise errors.RequestError(msg='Précisez le bara que vous avez partagé avec cette personne.')
                if not (await profile_dao.users_map(db, [obj.target_user_id])):
                    raise errors.NotFoundError(msg='Membre introuvable.')
                # Qui est le goomboiste de ce couple ? L'autre doit être le donneur du bara.
                if job.owner_id == user.id:
                    worker_id = obj.target_user_id
                elif job.owner_id == obj.target_user_id:
                    worker_id = user.id
                else:
                    worker_id = None
                candidate = await candidate_dao.get_for(db, job.id, worker_id) if worker_id else None
                if candidate is None or candidate.status not in _SHARED:
                    raise errors.RequestError(
                        msg="Vous ne pouvez signaler qu'une personne avec qui vous avez partagé ce bara."
                    )
            if await report_dao.get_open_same(
                db, reporter_id=user.id, target_user_id=obj.target_user_id, job_id=obj.job_id
            ) is not None:
                raise errors.RequestError(msg="Vous avez déjà signalé ceci, notre équipe s'en occupe.")
            report = Report(
                reporter_id=user.id, reason=obj.reason, details=obj.details,
                target_user_id=obj.target_user_id, job_id=obj.job_id,
            )
            db.add(report)
            await db.flush()
            await db.refresh(report)
            return report_detail(report)


report_service: ReportService = ReportService()
