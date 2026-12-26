"""Disponibilité des goomboistes (« Je suis disponible »).

- Une seule session ``active`` par membre ; activer de nouveau la renouvelle.
- « Disponible » = statut actif ET échéance à venir : la règle est juste à la
  lecture, sans attendre la tâche périodique.
- La position n'existe que pendant la session : elle est effacée à la fin
  (désactivation ou expiration). Elle ne sort jamais telle quelle du serveur.
"""
from collections import Counter
from datetime import timedelta

from backend.app.client.schema.availability import (
    ActivateAvailabilityParam,
    GetAvailabilityDetail,
    GetAvailabilityZoneDetail,
    GetAvailabilityZonesDetail,
)
from backend.app.client.service import geo_service
from backend.app.client.service.diffusion_service import diffusion_service
from backend.app.client.service.notification_service import notification_service
from backend.app.client.service.tx import transaction
from backend.common.enums import AvailabilityStatus, NotificationKind
from backend.common.exception import errors
from backend.common.security.permissions import is_admin
from backend.core.conf import settings
from backend.crud.crud_availability import availability_dao
from backend.crud.crud_profile import profile_dao
from backend.database.db_postgres import async_db_session
from backend.models.availability import AvailabilitySession
from backend.utils.timezone import timezone

ADMIN_REFUSAL = "Les comptes administrateurs n'utilisent pas cette fonction."


def _end(session: AvailabilitySession, status: AvailabilityStatus, now) -> None:
    """Fin de session : la position est effacée (règle d'or 2)."""
    session.status = status.value
    session.ended_at = now
    session.latitude = None
    session.longitude = None
    session.position_at = None


async def _detail(db, session: AvailabilitySession | None, now) -> GetAvailabilityDetail:
    radius_km = (await diffusion_service.get_setting(db)).initial_radius_km
    if session is None or session.status != AvailabilityStatus.ACTIVE.value or session.expires_at <= now:
        return GetAvailabilityDetail(
            status='off', duration_minutes=settings.GOOMBO_AVAILABILITY_MINUTES, radius_km=radius_km
        )
    return GetAvailabilityDetail(
        status='active', started_at=session.started_at, expires_at=session.expires_at,
        remaining_seconds=max(0, int((session.expires_at - now).total_seconds())),
        duration_minutes=settings.GOOMBO_AVAILABILITY_MINUTES, radius_km=radius_km,
    )


class AvailabilityService:
    @staticmethod
    async def get_me(*, user) -> GetAvailabilityDetail:
        async with transaction() as db:
            return await _detail(db, await availability_dao.get_active(db, user.id), timezone.now())

    @staticmethod
    async def activate(*, user, obj: ActivateAvailabilityParam) -> GetAvailabilityDetail:
        if is_admin(user):
            raise errors.ForbiddenError(msg=ADMIN_REFUSAL)
        async with transaction() as db:
            now = timezone.now()
            await profile_dao.lock_user(db, user.id)  # deux activations simultanées : une seule ligne
            session = await availability_dao.get_active(db, user.id, for_update=True)
            expires_at = now + timedelta(minutes=settings.GOOMBO_AVAILABILITY_MINUTES)
            if session is None:
                session = AvailabilitySession(user_id=user.id, started_at=now, expires_at=expires_at)
                db.add(session)
            else:
                # Renouvellement : même ligne. Si elle était échue sans avoir encore été
                # fermée par la tâche périodique, une nouvelle période commence.
                if session.expires_at <= now:
                    session.started_at = now
                session.expires_at = expires_at
            session.latitude = obj.latitude
            session.longitude = obj.longitude
            session.position_at = now
            session.warned = False
            await db.flush()
            return await _detail(db, session, now)

    @staticmethod
    async def deactivate(*, user) -> GetAvailabilityDetail:
        async with transaction() as db:
            now = timezone.now()
            session = await availability_dao.get_active(db, user.id, for_update=True)
            if session is not None:
                lapsed = session.expires_at <= now
                _end(session, AvailabilityStatus.EXPIRED if lapsed else AvailabilityStatus.DEACTIVATED, now)
                await db.flush()
            return await _detail(db, None, now)

    @staticmethod
    async def nearby(*, user, lat: float, lng: float, radius_km: int) -> GetAvailabilityZonesDetail:
        """Goomboistes disponibles autour d'un point, par mailles : un compte, aucun identifiant."""
        async with async_db_session() as db:
            # Boîte élargie : le centre d'une maille est à moins de 800 m de la position qu'elle contient.
            positions = await availability_dao.positions_in_box(
                db, now=timezone.now(), box=geo_service.bounding_box(lat, lng, radius_km + 1),
                exclude_user_id=user.id,
            )
        limit_m = radius_km * 1000
        # Règle d'or 1 : la position exacte ne sert qu'à trouver la maille. Le rayon se mesure
        # depuis le CENTRE de la maille, jamais depuis la position : déplacer le point de la
        # requête fait entrer ou sortir une maille entière, pas une personne.
        cells: Counter = Counter(geo_service.zone(p_lat, p_lng) for p_lat, p_lng in positions)
        cells = Counter({
            cell: count for cell, count in cells.items()
            if geo_service.haversine_m(lat, lng, cell[0], cell[1]) <= limit_m
        })
        zones = [
            GetAvailabilityZoneDetail(latitude=cell[0], longitude=cell[1], count=count)
            for cell, count in sorted(cells.items())
        ]
        return GetAvailabilityZonesDetail(count=sum(cells.values()), zones=zones)

    @staticmethod
    async def tick() -> None:
        """Tâche périodique : ferme les sessions échues et prévient de celles qui vont finir.
        Idempotente : chaque session est relue sous verrou avant d'être touchée."""
        async with async_db_session() as db:
            now = timezone.now()
            lapsed = await availability_dao.lapsed_ids(db, now)
            expiring = await availability_dao.expiring_ids(
                db, now, now + timedelta(minutes=settings.GOOMBO_AVAILABILITY_WARN_MINUTES)
            )
        for pk in lapsed:
            async with transaction() as db:
                now = timezone.now()
                session = await availability_dao.get(db, pk, for_update=True)
                if session is None or session.status != AvailabilityStatus.ACTIVE.value or session.expires_at > now:
                    continue  # renouvelée ou désactivée entre-temps
                _end(session, AvailabilityStatus.EXPIRED, now)
                await notification_service.notify(
                    db, user_id=session.user_id, kind=NotificationKind.AVAILABILITY_EXPIRED,
                    title='Disponibilité terminée',
                    body='Vous ne recevez plus les bara proches. Réactivez « Je suis disponible » quand vous voulez.',
                )
        for pk in expiring:
            async with transaction() as db:
                now = timezone.now()
                session = await availability_dao.get(db, pk, for_update=True)
                if (
                    session is None or session.status != AvailabilityStatus.ACTIVE.value
                    or session.warned or session.expires_at <= now
                ):
                    continue
                session.warned = True
                minutes = max(1, int((session.expires_at - now).total_seconds() // 60))
                await notification_service.notify(
                    db, user_id=session.user_id, kind=NotificationKind.AVAILABILITY_EXPIRING,
                    title='Disponibilité bientôt terminée',
                    body=f'Votre disponibilité se termine dans {minutes} min. Prolongez-la pour rester visible.',
                )


availability_service: AvailabilityService = AvailabilityService()
