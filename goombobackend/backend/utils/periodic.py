"""Tâches périodiques : boucle asyncio lancée au démarrage de l'API.

Le métier déclare ses tâches dans ``backend/app/client/tasks.py`` (liste
``PERIODIC_TASKS``). Ce module les fait tourner ; il n'y a rien à y changer.

- Une tâche est une coroutine sans argument, IDEMPOTENTE : elle relit l'état
  en base et fait avancer ce qui doit l'être (expirations, relances, diffusion).
- Un verrou Redis par tâche garantit une seule exécution par période, même si
  plusieurs instances de l'API tournent (remplacement sans coupure).
- Une erreur est journalisée et n'arrête pas la boucle.
"""
import asyncio

from backend.common.log import log
from backend.database.db_redis import redis_client

_LOCK_PREFIX = 'goombo:periodic'


async def _loop(task) -> None:
    every = max(int(task.every_seconds), 2)
    while True:
        await asyncio.sleep(every)
        try:
            if await redis_client.set(f'{_LOCK_PREFIX}:{task.name}', '1', nx=True, ex=every - 1):
                await task.run()
        except asyncio.CancelledError:
            raise
        except Exception:  # noqa: BLE001 - la boucle doit survivre à tout
            log.exception(f'Tâche périodique « {task.name} » en échec')


def start_periodic_tasks() -> list[asyncio.Task]:
    from backend.app.client.tasks import PERIODIC_TASKS

    names = [t.name for t in PERIODIC_TASKS]
    if len(names) != len(set(names)):
        raise RuntimeError('PERIODIC_TASKS : deux tâches portent le même nom')
    return [asyncio.create_task(_loop(t), name=f'periodic:{t.name}') for t in PERIODIC_TASKS]


async def stop_periodic_tasks(tasks: list[asyncio.Task]) -> None:
    for t in tasks:
        t.cancel()
    await asyncio.gather(*tasks, return_exceptions=True)
