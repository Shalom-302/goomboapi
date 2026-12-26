"""Transaction métier avec effets « après validation ».

``async with transaction() as db`` ouvre une transaction (validée en sortie,
annulée si une erreur remonte). Les événements temps réel enregistrés pendant
la transaction ne partent qu'APRÈS sa validation : un client ne reçoit jamais
l'annonce d'une écriture qui a été annulée. Une erreur d'envoi n'échoue jamais
la requête : le temps réel accélère, il ne remplace pas la lecture.
"""
from collections.abc import Awaitable, Callable
from contextlib import asynccontextmanager

from backend.common.log import log
from backend.database.db_postgres import async_db_session
from backend.utils.realtime import realtime

_KEY = 'goombo_after_commit'


def after_commit(db, callback: Callable[[], Awaitable[None]]) -> None:
    """Enregistre une coroutine à lancer une fois la transaction validée."""
    db.info.setdefault(_KEY, []).append(callback)


def push_after_commit(db, user_id: int | list[int], event: str, data: dict) -> None:
    """Pousse un événement temps réel (``data`` sérialisable JSON) après la validation."""

    async def _push() -> None:
        await realtime.publish(user_id, event, data)

    after_commit(db, _push)


@asynccontextmanager
async def transaction():
    async with async_db_session.begin() as db:
        yield db
    for callback in db.info.pop(_KEY, []):
        try:
            await callback()
        except Exception:  # noqa: BLE001 - l'écriture est validée, l'envoi est accessoire
            log.exception('Effet après validation en échec')
