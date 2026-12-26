"""WebSocket unique du client : `/api/v1/ws` (socle hérité, ne pas modifier).

Protocole (JSON texte) :
    client → {"type": "auth", "token": "<jeton d'accès>"}     dans les 10 secondes
    serveur → {"type": "ready"}
    serveur → {"type": "event", "event": "<nom>", "data": {...}}   (voir backend/utils/realtime.py)
    client → {"type": "ping"}   serveur → {"type": "pong"}
Fermeture 4401 : jeton absent, invalide ou expiré (le client rafraîchit sa
session puis se reconnecte). Le jeton voyage dans un message, jamais dans l'URL.
"""
import asyncio
import json

from fastapi import APIRouter, WebSocket, WebSocketDisconnect

from backend.common.security import jwt
from backend.database.db_postgres import async_db_session
from backend.utils.realtime import realtime

router = APIRouter()

_AUTH_TIMEOUT_SECONDS = 10
_MAX_FRAME_CHARS = 4096


@router.websocket('/ws')
async def realtime_socket(ws: WebSocket) -> None:
    await ws.accept()
    try:
        raw = await asyncio.wait_for(ws.receive_text(), timeout=_AUTH_TIMEOUT_SECONDS)
        hello = json.loads(raw) if len(raw) <= _MAX_FRAME_CHARS else {}
        if not isinstance(hello, dict) or hello.get('type') != 'auth':
            raise ValueError('auth attendu')
        # Le `sub` du jeton est l'identifiant public (x_id) : on le résout vers l'id entier,
        # et un compte désactivé est refusé comme sur les routes REST.
        sub = await jwt.jwt_authentication(str(hello.get('token') or ''))
        async with async_db_session() as db:
            user_id = int((await jwt.get_current_user(db, sub)).id)
    except WebSocketDisconnect:
        return
    except Exception:  # noqa: BLE001 - délai, JSON invalide, jeton refusé
        await ws.close(code=4401)
        return

    realtime.attach(user_id, ws)
    try:
        await ws.send_text('{"type":"ready"}')
        while True:
            raw = await ws.receive_text()
            if len(raw) <= _MAX_FRAME_CHARS and '"ping"' in raw:
                await ws.send_text('{"type":"pong"}')
    except WebSocketDisconnect:
        pass
    except Exception:  # noqa: BLE001
        pass
    finally:
        realtime.detach(user_id, ws)
