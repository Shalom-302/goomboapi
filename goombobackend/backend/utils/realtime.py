"""Temps réel : pousser un événement vers les appareils connectés d'un utilisateur.

Usage, depuis un service, APRÈS la validation de la transaction :

    from backend.utils.realtime import realtime
    await realtime.publish(user_id, 'message_new', {'conversation_id': 3, ...})

- Sens unique serveur → client. Toute écriture passe par les routes REST : le
  WebSocket (`/api/v1/ws`, voir `app/client/api/v1/realtime.py`) ne fait que livrer.
- Passe par Redis (publication / abonnement) : un événement publié par une
  instance de l'API atteint les sockets ouvertes sur une autre.
- `publish` n'échoue jamais : une panne du temps réel ne doit pas faire
  échouer l'action métier. Le client relit l'état à la reconnexion.
"""
import asyncio
import json

from fastapi import WebSocket

from backend.common.log import log
from backend.database.db_redis import redis_client

_CHANNEL = 'goombo:realtime'


class RealtimeHub:
    def __init__(self) -> None:
        self._sockets: dict[int, set[WebSocket]] = {}
        self._listener: asyncio.Task | None = None

    # --- sockets locales -----------------------------------------------------
    def attach(self, user_id: int, ws: WebSocket) -> None:
        self._sockets.setdefault(user_id, set()).add(ws)

    def detach(self, user_id: int, ws: WebSocket) -> None:
        sockets = self._sockets.get(user_id)
        if sockets:
            sockets.discard(ws)
            if not sockets:
                self._sockets.pop(user_id, None)

    async def _deliver(self, user_ids: list[int], frame: str) -> None:
        for uid in user_ids:
            for ws in list(self._sockets.get(uid, ())):
                try:
                    await ws.send_text(frame)
                except Exception:  # noqa: BLE001 - socket morte : on l'oublie
                    self.detach(uid, ws)

    # --- publication -----------------------------------------------------------
    async def publish(self, user_id: int | list[int], event: str, data: dict) -> None:
        user_ids = [user_id] if isinstance(user_id, int) else list(dict.fromkeys(user_id))
        if not user_ids:
            return
        try:
            frame = json.dumps({'type': 'event', 'event': event, 'data': data}, default=str, ensure_ascii=False)
            await redis_client.publish(_CHANNEL, json.dumps({'users': user_ids, 'frame': frame}))
        except Exception:  # noqa: BLE001
            log.exception(f'Temps réel : publication de « {event} » impossible')

    async def disconnect(self, user_id: int | list[int], code: int = 4403) -> None:
        """Ferme toutes les sockets d'un compte, sur toutes les instances (suspension, déconnexion forcée)."""
        user_ids = [user_id] if isinstance(user_id, int) else list(dict.fromkeys(user_id))
        if not user_ids:
            return
        try:
            await redis_client.publish(_CHANNEL, json.dumps({'users': user_ids, 'close': code}))
        except Exception:  # noqa: BLE001
            log.exception('Temps réel : fermeture des sockets impossible')

    async def _close(self, user_ids: list[int], code: int) -> None:
        for uid in user_ids:
            for ws in list(self._sockets.get(uid, ())):
                self.detach(uid, ws)
                try:
                    await ws.close(code=code)
                except Exception:  # noqa: BLE001
                    pass

    # --- écoute Redis ------------------------------------------------------------
    async def _listen(self) -> None:
        while True:
            pubsub = redis_client.pubsub()
            try:
                await pubsub.subscribe(_CHANNEL)
                while True:
                    msg = await pubsub.get_message(ignore_subscribe_messages=True, timeout=1.0)
                    if msg is None:
                        continue
                    payload = json.loads(msg['data'])
                    if 'close' in payload:
                        await self._close(payload['users'], int(payload['close']))
                    else:
                        await self._deliver(payload['users'], payload['frame'])
            except asyncio.CancelledError:
                raise
            except Exception:  # noqa: BLE001 - Redis coupé : on se réabonne
                log.exception('Temps réel : écoute Redis interrompue, nouvel essai')
                await asyncio.sleep(2)
            finally:
                try:
                    await pubsub.aclose()
                except Exception:  # noqa: BLE001
                    pass

    def start(self) -> None:
        if self._listener is None:
            self._listener = asyncio.create_task(self._listen(), name='realtime:listen')

    async def stop(self) -> None:
        if self._listener is not None:
            self._listener.cancel()
            await asyncio.gather(self._listener, return_exceptions=True)
            self._listener = None
        for uid, sockets in list(self._sockets.items()):
            for ws in list(sockets):
                try:
                    await ws.close(code=1001)
                except Exception:  # noqa: BLE001
                    pass
        self._sockets.clear()


realtime = RealtimeHub()
