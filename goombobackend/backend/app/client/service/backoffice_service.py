"""Back-office GOOMBO : chiffres, membres, signalements, référentiels, modération des
bara, réglages de diffusion.

L'administrateur lit et arbitre ; il n'agit jamais à la place d'un membre (il ne
publie pas, n'accepte pas de bara). Il voit le téléphone des membres, mais ni
l'adresse ni la position exacte d'un bara, ni aucune position de goomboiste, et
il ne lit pas les conversations.
"""
import re
import unicodedata

from backend.app.client.schema.backoffice import (
    GetAdminCircleDetail,
    GetAdminDiffusionDetail,
    GetAdminJobDetail,
    GetAdminJobFullDetail,
    GetAdminJobOwnerDetail,
    GetAdminUserDetail,
    GetAdminUserFullDetail,
    GetDiffusionSettingDetail,
    GetStatsDetail,
    HideJobParam,
    SuspendUserParam,
    UpdateDiffusionSettingParam,
)
from backend.app.client.schema.catalog import (
    CreateCategoryParam,
    CreateJobTypeParam,
    CreateSkillParam,
    GetAdminCategoryDetail,
    GetAdminJobTypeDetail,
    GetAdminSkillDetail,
    UpdateCategoryParam,
    UpdateJobTypeParam,
    UpdateSkillParam,
)
from backend.app.client.schema.common import Paged
from backend.app.client.schema.report import GetAdminReportDetail, ResolveReportParam
from backend.app.client.service.catalog_service import category_detail, matches, skill_detail
from backend.app.client.service.diffusion_service import diffusion_service, setting_detail
from backend.app.client.service.job_service import photo_urls
from backend.app.client.service.notification_service import notification_service
from backend.app.client.service.profile_service import display_name, photo_url, reputation_map
from backend.app.client.service.report_service import admin_reports
from backend.app.client.service.review_service import review_details
from backend.app.client.service.tx import transaction
from backend.common.enums import AvailabilityStatus, JobStatus, NotificationKind, ReportStatus
from backend.common.exception import errors
from backend.core.conf import settings
from backend.crud.crud_availability import availability_dao
from backend.crud.crud_candidate import candidate_dao
from backend.crud.crud_diffusion import diffusion_dao
from backend.crud.crud_job import job_dao
from backend.crud.crud_job_category import job_category_dao
from backend.crud.crud_job_type import job_type_dao
from backend.crud.crud_profile import profile_dao
from backend.crud.crud_report import report_dao
from backend.crud.crud_review import review_dao
from backend.crud.crud_skill import skill_dao
from backend.crud.paging import fetch_page
from backend.database.db_postgres import async_db_session
from backend.database.db_redis import redis_client
from backend.models.job import Job
from backend.models.job_category import JobCategory
from backend.models.job_type import JobType
from backend.models.profile import UserProfile
from backend.models.skill import Skill
from backend.utils.realtime import realtime
from backend.utils.timezone import timezone

JOB_NOT_FOUND = 'Bara introuvable.'
USER_NOT_FOUND = 'Membre introuvable.'
REPORT_NOT_FOUND = 'Signalement introuvable.'
SUSPENDED_JOB_REASON = 'Compte suspendu'
RECENT = 10
RECENT_REVIEWS = 20
JOB_TYPE_NOT_FOUND = 'Type de bara introuvable.'


def slugify(name: str) -> str:
    ascii_name = unicodedata.normalize('NFKD', name).encode('ascii', 'ignore').decode('ascii')
    return re.sub(r'[^a-z0-9]+', '-', ascii_name.lower()).strip('-') or 'categorie'


def _category(category: JobCategory, jobs_count: int) -> GetAdminCategoryDetail:
    return GetAdminCategoryDetail(
        id=category.id, name=category.name, slug=category.slug, is_active=category.is_active,
        sort_order=category.sort_order, jobs_count=jobs_count,
    )


def _skill(skill: Skill, users_count: int) -> GetAdminSkillDetail:
    return GetAdminSkillDetail(
        id=skill.id, name=skill.name, is_active=skill.is_active, sort_order=skill.sort_order,
        users_count=users_count,
    )


async def _admin_jobs(db, jobs: list[Job]) -> list[GetAdminJobDetail]:
    categories = await job_category_dao.get_map(db, [j.category_id for j in jobs])
    owners = await profile_dao.users_map(db, [j.owner_id for j in jobs])
    result = []
    for job in jobs:
        owner = owners.get(job.owner_id)
        result.append(GetAdminJobDetail(
            id=job.id, title=job.title, category=category_detail(categories[job.category_id]),
            owner=GetAdminJobOwnerDetail(id=job.owner_id, full_name=display_name(owner.full_name if owner else None)),
            commune=job.commune, quartier=job.quartier, pay_amount=job.pay_amount, pay_unit=job.pay_unit,
            workers_needed=job.workers_needed, accepted_count=job.accepted_count,
            candidates_count=job.candidates_count, scheduled_at=job.scheduled_at, status=job.status,
            is_hidden=job.is_hidden, diffusion_circle=job.diffusion_circle, created_time=job.created_time,
        ))
    return result


async def _admin_job_detail(db, job: Job) -> GetAdminJobFullDetail:
    base = (await _admin_jobs(db, [job]))[0]
    counts = await diffusion_dao.circle_counts(db, job.id)
    # Un cercle vide avance quand même : il figure au tableau avec zéro personne notifiée.
    circles = [
        GetAdminCircleDetail(circle=circle, notified=counts.get(circle, 0))
        for circle in range(1, max([job.diffusion_circle, *counts.keys()], default=0) + 1)
    ]
    # Ni adresse ni position exacte : la fiche d'administration ne les contient pas.
    return GetAdminJobFullDetail(
        **base.model_dump(), description=job.description, photo_urls=photo_urls(job),
        hidden_reason=job.hidden_reason, cancel_reason=job.cancel_reason,
        diffusion=GetAdminDiffusionDetail(
            circle=job.diffusion_circle, radius_km=job.diffusion_radius_km,
            next_at=job.next_diffusion_at, circles=circles,
        ),
    )


async def _admin_users(db, user_ids: list[int]) -> list[GetAdminUserDetail]:
    users = await profile_dao.users_map(db, user_ids)
    profiles = await profile_dao.get_map(db, user_ids)
    published = await job_dao.published_count_map(db, user_ids)
    accepted = await candidate_dao.accepted_count_map(db, user_ids)
    reported = await report_dao.against_count_map(db, user_ids)
    available = await availability_dao.available_user_ids(db, user_ids, timezone.now())
    reputation = await reputation_map(db, user_ids)
    result = []
    for user_id in user_ids:
        row = users.get(user_id)
        if row is None:
            continue
        profile = profiles.get(user_id)
        result.append(GetAdminUserDetail(
            id=user_id, full_name=display_name(row.full_name), phone=row.phone,
            photo_url=photo_url(profile.photo_key) if profile else None,
            commune=profile.commune if profile else None, quartier=profile.quartier if profile else None,
            is_active=bool(row.status), **reputation[user_id],
            suspended_reason=profile.suspended_reason if profile else None,
            is_available=user_id in available, jobs_published=published.get(user_id, 0),
            jobs_accepted=accepted.get(user_id, 0), reports_against=reported.get(user_id, 0),
            member_since=row.join_time, last_login_time=row.last_login_time,
        ))
    return result


async def _admin_user_detail(db, user_id: int) -> GetAdminUserFullDetail:
    base = (await _admin_users(db, [user_id]))[0]
    profile = await profile_dao.get(db, user_id)
    skills = (await skill_dao.for_users(db, [user_id]))[user_id]
    published = (await db.execute(job_dao.mine(owner_id=user_id, status=None).limit(RECENT))).scalars().all()
    accepted = (await db.execute(candidate_dao.accepted_jobs_of(user_id, RECENT))).scalars().all()
    reviews = (await db.execute(review_dao.received(user_id).limit(RECENT_REVIEWS))).scalars().all()
    # Jamais de position : ni celle du membre, ni le lieu exact de ses bara.
    return GetAdminUserFullDetail(
        **base.model_dump(), bio=profile.bio if profile else None,
        skills=[skill_detail(s) for s in skills],
        recent_jobs=await _admin_jobs(db, list(published)),
        recent_accepted=await _admin_jobs(db, list(accepted)),
        reports=await admin_reports(db, await report_dao.against(db, user_id)),
        reviews=await review_details(db, list(reviews)),
    )


async def _get_member(db, pk: int):
    """La ligne du compte, pour un membre seulement : les administrateurs ne se gèrent pas ici."""
    row = (await profile_dao.users_map(db, [pk])).get(pk)
    if row is None or await profile_dao.is_admin(db, pk):
        raise errors.NotFoundError(msg=USER_NOT_FOUND)
    return row


async def _ensure_profile(db, user_id: int) -> UserProfile:
    profile = await profile_dao.get(db, user_id)
    if profile is None:
        profile = UserProfile(user_id=user_id)
        db.add(profile)
        await db.flush()
    return profile


async def _close_sessions(user_id: int, x_id: str) -> None:
    """Ferme toutes les sessions d'un compte : jetons d'accès, de rafraîchissement, cache,
    et connexions temps réel ouvertes."""
    await redis_client.delete_prefix(f'{settings.TOKEN_REDIS_PREFIX}:{x_id}:')
    await redis_client.delete_prefix(f'{settings.TOKEN_REFRESH_REDIS_PREFIX}:{x_id}:')
    await redis_client.delete(f'{settings.JWT_USER_REDIS_PREFIX}:{x_id}')
    # Le socle temps réel ferme les sockets du compte sur toutes les instances s'il sait le
    # faire (méthode ``disconnect``) ; sinon elles tombent à la prochaine reconnexion, que le
    # jeton révoqué fera échouer.
    disconnect = getattr(realtime, 'disconnect', None)
    if disconnect is not None:
        try:
            await disconnect(user_id)
        except Exception:  # noqa: BLE001 - la suspension ne dépend pas du temps réel
            pass


async def _admin_job_types(db, job_types: list[JobType]) -> list[GetAdminJobTypeDetail]:
    categories = await job_category_dao.get_map(db, [t.category_id for t in job_types])
    counts = await job_type_dao.jobs_count_map(db)
    return [
        GetAdminJobTypeDetail(
            id=t.id, name=t.name, category=category_detail(categories[t.category_id]),
            is_active=t.is_active, sort_order=t.sort_order, jobs_count=counts.get(t.id, 0),
        )
        for t in job_types
    ]


async def _next_sort_order(rows: list) -> int:
    return max((row.sort_order for row in rows), default=0) + 1


class BackofficeService:
    # --- Chiffres ------------------------------------------------------------
    @staticmethod
    async def stats() -> GetStatsDetail:
        async with async_db_session() as db:
            now = timezone.now()
            by_status = await job_dao.count_by_status(db)
            jobs_total = sum(by_status.values())
            assigned = by_status.get(JobStatus.ASSIGNED.value, 0)
            cancelled = by_status.get(JobStatus.CANCELLED.value, 0)
            completed = by_status.get(JobStatus.COMPLETED.value, 0)
            first_seconds = await candidate_dao.avg_first_candidate_seconds(db)
            not_cancelled = jobs_total - cancelled
            past = await job_dao.count_past_not_cancelled(db, now)
            rating_avg, reviews_total = await review_dao.global_stats(db)
            return GetStatsDetail(
                users_total=await profile_dao.count_members(db),
                users_suspended=await profile_dao.count_members(db, suspended_only=True),
                reports_open=await report_dao.count_open(db),
                available_now=await availability_dao.count_available(db, now),
                jobs_total=jobs_total,
                jobs_open=by_status.get(JobStatus.BROADCASTING.value, 0) + by_status.get(JobStatus.OPEN.value, 0),
                jobs_in_progress=by_status.get(JobStatus.IN_PROGRESS.value, 0),
                jobs_completed=completed,
                completion_rate_percent=min(100, round(completed * 100 / past)) if past else 0,
                reviews_total=reviews_total,
                rating_avg_global=round(rating_avg, 1) if rating_avg is not None else None,
                jobs_assigned=assigned,
                jobs_cancelled=cancelled,
                jobs_expired=by_status.get(JobStatus.EXPIRED.value, 0),
                candidates_total=await candidate_dao.count_all(db),
                # Bara dont toutes les places ont été prises : complets, en cours ou terminés.
                fill_rate_percent=round(
                    (assigned + by_status.get(JobStatus.IN_PROGRESS.value, 0) + completed) * 100 / not_cancelled
                ) if not_cancelled else 0,
                avg_first_candidate_minutes=(
                    max(0, round(first_seconds / 60)) if first_seconds is not None else None
                ),
            )

    # --- Membres -------------------------------------------------------------
    @staticmethod
    async def users(
        *, q: str | None, suspended: bool | None, role: str | None, page: int, size: int
    ) -> Paged[GetAdminUserDetail]:
        async with async_db_session() as db:
            ids, total = await fetch_page(db, profile_dao.members(q=q, suspended=suspended, role=role), page, size)
            return Paged[GetAdminUserDetail].of(await _admin_users(db, ids), total, page, size)

    @staticmethod
    async def user(*, pk: int) -> GetAdminUserFullDetail:
        async with async_db_session() as db:
            await _get_member(db, pk)
            return await _admin_user_detail(db, pk)

    @staticmethod
    async def suspend_user(*, pk: int, obj: SuspendUserParam) -> GetAdminUserFullDetail:
        """Suspend un compte : connexion refusée, disponibilité terminée et position effacée,
        bara encore ouverts masqués, sessions fermées. Idempotent."""
        async with transaction() as db:
            await profile_dao.lock_user(db, pk)
            if await profile_dao.is_admin(db, pk):
                raise errors.RequestError(msg='Un compte administrateur ne peut pas être suspendu.')
            row = await _get_member(db, pk)
            x_id = row.x_id
            if row.status:
                now = timezone.now()
                await profile_dao.set_status(db, pk, False)
                profile = await _ensure_profile(db, pk)
                profile.suspended_reason = obj.reason
                profile.suspended_at = now
                session = await availability_dao.get_active(db, pk, for_update=True)
                if session is not None:
                    session.status = AvailabilityStatus.DEACTIVATED.value
                    session.ended_at = now
                    session.latitude = None
                    session.longitude = None
                    session.position_at = None
                for job_id in await job_dao.open_ids_of(db, pk):
                    job = await job_dao.get(db, job_id, for_update=True)
                    if job is not None and not job.is_hidden:
                        job.is_hidden = True
                        job.hidden_reason = SUSPENDED_JOB_REASON
                await db.flush()
                await notification_service.notify(
                    db, user_id=pk, kind=NotificationKind.ACCOUNT_SUSPENDED, title='Compte suspendu',
                    body=f'Votre compte a été suspendu par l\'équipe GOOMBO. Motif : {obj.reason}',
                )
            detail = await _admin_user_detail(db, pk)
        await _close_sessions(pk, x_id)
        return detail

    @staticmethod
    async def reactivate_user(*, pk: int) -> GetAdminUserFullDetail:
        """Rétablit seulement la connexion : les bara masqués le restent jusqu'à décision."""
        async with transaction() as db:
            await profile_dao.lock_user(db, pk)
            row = await _get_member(db, pk)
            x_id = row.x_id
            if not row.status:
                await profile_dao.set_status(db, pk, True)
            profile = await profile_dao.get(db, pk)
            if profile is not None and (profile.suspended_reason or profile.suspended_at):
                profile.suspended_reason = None
                profile.suspended_at = None
            await db.flush()
            detail = await _admin_user_detail(db, pk)
        await redis_client.delete(f'{settings.JWT_USER_REDIS_PREFIX}:{x_id}')
        return detail

    # --- Signalements --------------------------------------------------------
    @staticmethod
    async def reports(
        *, status: str | None, reason: str | None, page: int, size: int
    ) -> Paged[GetAdminReportDetail]:
        async with async_db_session() as db:
            rows, total = await fetch_page(db, report_dao.search(status=status, reason=reason), page, size)
            return Paged[GetAdminReportDetail].of(await admin_reports(db, rows), total, page, size)

    @staticmethod
    async def report(*, pk: int) -> GetAdminReportDetail:
        async with async_db_session() as db:
            report = await report_dao.get(db, pk)
            if report is None:
                raise errors.NotFoundError(msg=REPORT_NOT_FOUND)
            return (await admin_reports(db, [report]))[0]

    @staticmethod
    async def resolve_report(*, pk: int, admin, obj: ResolveReportParam) -> GetAdminReportDetail:
        async with transaction() as db:
            report = await report_dao.get(db, pk, for_update=True)
            if report is None:
                raise errors.NotFoundError(msg=REPORT_NOT_FOUND)
            if report.status != ReportStatus.OPEN.value:
                raise errors.RequestError(msg='Ce signalement a déjà été traité.')
            report.status = obj.status
            report.admin_note = obj.admin_note
            report.resolved_at = timezone.now()
            report.resolved_by = admin.id
            await db.flush()
            return (await admin_reports(db, [report]))[0]

    # --- Catégories ----------------------------------------------------------
    @staticmethod
    async def categories() -> list[GetAdminCategoryDetail]:
        async with async_db_session() as db:
            counts = await job_category_dao.jobs_count_map(db)
            return [_category(c, counts.get(c.id, 0)) for c in await job_category_dao.list_all(db, active_only=False)]

    @staticmethod
    async def create_category(*, obj: CreateCategoryParam) -> GetAdminCategoryDetail:
        async with transaction() as db:
            if await job_category_dao.get_by_name(db, obj.name) is not None:
                raise errors.RequestError(msg='Une catégorie porte déjà ce nom.')
            base = slugify(obj.name)
            slug, suffix = base, 2
            while await job_category_dao.get_by_slug(db, slug) is not None:
                slug, suffix = f'{base}-{suffix}', suffix + 1
            sort_order = obj.sort_order
            if sort_order is None:
                sort_order = await _next_sort_order(await job_category_dao.list_all(db, active_only=False))
            category = JobCategory(name=obj.name, slug=slug, sort_order=sort_order)
            db.add(category)
            await db.flush()
            return _category(category, 0)

    @staticmethod
    async def update_category(*, pk: int, obj: UpdateCategoryParam) -> GetAdminCategoryDetail:
        async with transaction() as db:
            category = await job_category_dao.get(db, pk)
            if category is None:
                raise errors.NotFoundError(msg='Catégorie introuvable.')
            if obj.name is not None and obj.name != category.name:
                taken = await job_category_dao.get_by_name(db, obj.name)
                if taken is not None and taken.id != category.id:
                    raise errors.RequestError(msg='Une catégorie porte déjà ce nom.')
                category.name = obj.name  # le slug, lui, ne change jamais
            if obj.sort_order is not None:
                category.sort_order = obj.sort_order
            if obj.is_active is not None:
                category.is_active = obj.is_active
            await db.flush()
            return _category(category, (await job_category_dao.jobs_count_map(db)).get(category.id, 0))

    # --- Catalogue des bara --------------------------------------------------
    @staticmethod
    async def job_types(
        *, category_id: int | None, q: str | None, page: int, size: int
    ) -> Paged[GetAdminJobTypeDetail]:
        """Tout le catalogue, actif ou non. Filtré en mémoire (quelques centaines de lignes) :
        la recherche ignore la casse et les accents, comme côté client."""
        async with async_db_session() as db:
            rows = [
                t for t in await job_type_dao.catalogue(db, active_only=False, category_id=category_id)
                if matches(t.name, q)
            ]
            window = rows[(page - 1) * size: page * size]
            return Paged[GetAdminJobTypeDetail].of(await _admin_job_types(db, window), len(rows), page, size)

    @staticmethod
    async def create_job_type(*, obj: CreateJobTypeParam) -> GetAdminJobTypeDetail:
        async with transaction() as db:
            if await job_category_dao.get(db, obj.category_id) is None:
                raise errors.RequestError(msg='Catégorie introuvable.')
            if await job_type_dao.get_in_category(db, obj.category_id, obj.name) is not None:
                raise errors.RequestError(msg='Ce type de bara existe déjà dans cette catégorie.')
            sort_order = obj.sort_order
            if sort_order is None:
                sort_order = await job_type_dao.max_sort_order(db, obj.category_id) + 1
            job_type = JobType(category_id=obj.category_id, name=obj.name, sort_order=sort_order)
            db.add(job_type)
            await db.flush()
            return (await _admin_job_types(db, [job_type]))[0]

    @staticmethod
    async def update_job_type(*, pk: int, obj: UpdateJobTypeParam) -> GetAdminJobTypeDetail:
        async with transaction() as db:
            job_type = await job_type_dao.get(db, pk)
            if job_type is None:
                raise errors.NotFoundError(msg=JOB_TYPE_NOT_FOUND)
            category_id = obj.category_id if obj.category_id is not None else job_type.category_id
            name = obj.name if obj.name is not None else job_type.name
            if category_id != job_type.category_id and await job_category_dao.get(db, category_id) is None:
                raise errors.RequestError(msg='Catégorie introuvable.')
            if (category_id, name.lower()) != (job_type.category_id, job_type.name.lower()):
                taken = await job_type_dao.get_in_category(db, category_id, name)
                if taken is not None and taken.id != job_type.id:
                    raise errors.RequestError(msg='Ce type de bara existe déjà dans cette catégorie.')
            job_type.category_id = category_id
            job_type.name = name
            if obj.sort_order is not None:
                job_type.sort_order = obj.sort_order
            if obj.is_active is not None:
                job_type.is_active = obj.is_active
            await db.flush()
            return (await _admin_job_types(db, [job_type]))[0]

    # --- Compétences ---------------------------------------------------------
    @staticmethod
    async def skills() -> list[GetAdminSkillDetail]:
        async with async_db_session() as db:
            counts = await skill_dao.users_count_map(db)
            return [_skill(s, counts.get(s.id, 0)) for s in await skill_dao.list_all(db, active_only=False)]

    @staticmethod
    async def create_skill(*, obj: CreateSkillParam) -> GetAdminSkillDetail:
        async with transaction() as db:
            if await skill_dao.get_by_name(db, obj.name) is not None:
                raise errors.RequestError(msg='Une compétence porte déjà ce nom.')
            sort_order = obj.sort_order
            if sort_order is None:
                sort_order = await _next_sort_order(await skill_dao.list_all(db, active_only=False))
            skill = Skill(name=obj.name, sort_order=sort_order)
            db.add(skill)
            await db.flush()
            return _skill(skill, 0)

    @staticmethod
    async def update_skill(*, pk: int, obj: UpdateSkillParam) -> GetAdminSkillDetail:
        async with transaction() as db:
            skill = await skill_dao.get(db, pk)
            if skill is None:
                raise errors.NotFoundError(msg='Compétence introuvable.')
            if obj.name is not None and obj.name != skill.name:
                taken = await skill_dao.get_by_name(db, obj.name)
                if taken is not None and taken.id != skill.id:
                    raise errors.RequestError(msg='Une compétence porte déjà ce nom.')
                skill.name = obj.name
            if obj.sort_order is not None:
                skill.sort_order = obj.sort_order
            if obj.is_active is not None:
                skill.is_active = obj.is_active
            await db.flush()
            return _skill(skill, (await skill_dao.users_count_map(db)).get(skill.id, 0))

    # --- Bara ----------------------------------------------------------------
    @staticmethod
    async def jobs(
        *, status: str | None, hidden: bool | None, q: str | None, page: int, size: int
    ) -> Paged[GetAdminJobDetail]:
        async with async_db_session() as db:
            rows, total = await fetch_page(db, job_dao.admin_search(status=status, hidden=hidden, q=q), page, size)
            return Paged[GetAdminJobDetail].of(await _admin_jobs(db, rows), total, page, size)

    @staticmethod
    async def job(*, pk: int) -> GetAdminJobFullDetail:
        async with async_db_session() as db:
            job = await job_dao.get(db, pk)
            if job is None:
                raise errors.NotFoundError(msg=JOB_NOT_FOUND)
            return await _admin_job_detail(db, job)

    @staticmethod
    async def hide_job(*, pk: int, obj: HideJobParam) -> GetAdminJobFullDetail:
        async with transaction() as db:
            job = await job_dao.get(db, pk, for_update=True)
            if job is None:
                raise errors.NotFoundError(msg=JOB_NOT_FOUND)
            if not job.is_hidden:  # idempotent : le donneur n'est prévenu qu'une fois
                job.is_hidden = True
                job.hidden_reason = obj.reason
                await db.flush()
                await notification_service.notify(
                    db, user_id=job.owner_id, kind=NotificationKind.JOB_HIDDEN, job_id=job.id,
                    title='Bara masqué par la modération',
                    body=f'« {job.title} » n\'est plus visible des goomboistes. Motif : {obj.reason}',
                )
                for user_id in await candidate_dao.accepted_user_ids(db, job.id):
                    await notification_service.notify(
                        db, user_id=user_id, kind=NotificationKind.JOB_HIDDEN, job_id=job.id,
                        title='Bara masqué par la modération',
                        body=f'« {job.title} », que vous avez pris, a été masqué par la modération.',
                    )
            return await _admin_job_detail(db, job)

    @staticmethod
    async def unhide_job(*, pk: int) -> GetAdminJobFullDetail:
        async with transaction() as db:
            job = await job_dao.get(db, pk, for_update=True)
            if job is None:
                raise errors.NotFoundError(msg=JOB_NOT_FOUND)
            if job.is_hidden:
                owner = (await profile_dao.users_map(db, [job.owner_id])).get(job.owner_id)
                if owner is None or not owner.status:
                    raise errors.RequestError(
                        msg='Le goombosend de ce bara est suspendu : réactivez son compte avant de réafficher le bara.'
                    )
                job.is_hidden = False
                job.hidden_reason = None
                await db.flush()
            return await _admin_job_detail(db, job)

    @staticmethod
    async def diffuse_next(*, pk: int) -> GetAdminJobFullDetail:
        await diffusion_service.advance(job_id=pk, force=True)
        return await BackofficeService.job(pk=pk)

    # --- Réglages de diffusion -----------------------------------------------
    @staticmethod
    async def diffusion_settings() -> GetDiffusionSettingDetail:
        async with transaction() as db:
            return setting_detail(await diffusion_service.get_setting(db))

    @staticmethod
    async def update_diffusion_settings(*, obj: UpdateDiffusionSettingParam) -> GetDiffusionSettingDetail:
        async with transaction() as db:
            setting = await diffusion_service.get_setting(db)
            setting.first_circle_size = obj.first_circle_size
            setting.initial_radius_km = obj.initial_radius_km
            setting.circle_delay_seconds = obj.circle_delay_seconds
            setting.radius_steps_km = list(obj.radius_steps_km)
            await db.flush()
            return setting_detail(setting)


backoffice_service: BackofficeService = BackofficeService()
