"""Tâches périodiques du domaine GOOMBO.

Tout ce qui doit arriver « tout seul » avec le temps (expiration, relance,
diffusion par étapes) se déclare ici ; ``backend/utils/periodic.py`` les lance
au démarrage de l'API. Une tâche appelle un service, ne contient aucune règle
métier et doit être idempotente : elle peut tourner deux fois sans dégât.

Exemple :

    from backend.app.client.service.order_service import order_service

    PERIODIC_TASKS = [
        PeriodicTask('expire_orders', 60, order_service.expire_overdue),
    ]

Une règle de délai ne doit JAMAIS dépendre de la tâche pour être juste : le
service compare les dates au moment de la lecture (« expirée si expires_at est
passée »). La tâche ne fait que les effets de bord (notifications, statuts).
"""
from collections.abc import Awaitable, Callable
from dataclasses import dataclass


@dataclass(frozen=True)
class PeriodicTask:
    name: str  # unique, minuscules_snake_case
    every_seconds: int  # 2 au minimum
    run: Callable[[], Awaitable[None]]


# --- Domaine GOOMBO -------------------------------------------------------
def _periodic_tasks() -> list[PeriodicTask]:
    # Importés ici : les services chargent les modèles et la configuration.
    from backend.app.client.service.availability_service import availability_service
    from backend.app.client.service.diffusion_service import diffusion_service
    from backend.app.client.service.job_service import job_service

    return [
        # Un cercle de plus pour chaque bara dont l'échéance de diffusion est passée.
        PeriodicTask('diffusion_tick', 30, diffusion_service.tick),
        # Sessions échues fermées (position effacée) ; préavis des sessions qui vont finir.
        PeriodicTask('availability_tick', 60, availability_service.tick),
        # Bara encore ouverts dont la date est passée : expirés, donneur prévenu.
        PeriodicTask('job_expiry_tick', 60, job_service.expiry_tick),
    ]


PERIODIC_TASKS: list[PeriodicTask] = _periodic_tasks()
