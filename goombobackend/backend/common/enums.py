from enum import Enum
from enum import IntEnum as SourceIntEnum
from typing import Type


class _EnumBase:
    @classmethod
    def get_member_keys(cls: Type[Enum]) -> list[str]:
        return [name for name in cls.__members__.keys()]

    @classmethod
    def get_member_values(cls: Type[Enum]) -> list:
        return [item.value for item in cls.__members__.values()]


class IntEnum(_EnumBase, SourceIntEnum):
    """Integer Enum"""

    pass


class StrEnum(_EnumBase, str, Enum):
    """String Enum"""

    pass



class LoginLogStatusType(IntEnum):
    """Login Log Status"""

    fail = 0
    success = 1



class StatusType(IntEnum):
    """Status Type"""

    disable = 0
    enable = 1


class MethodType(StrEnum):
    """Request method"""

    GET = 'GET'
    POST = 'POST'
    PUT = 'PUT'
    DELETE = 'DELETE'
    PATCH = 'PATCH'
    OPTIONS = 'OPTIONS'


class OperaLogCipherType(IntEnum):
    """Operation log encryption type"""

    aes = 0
    md5 = 1
    itsdangerous = 2
    plan = 3

class RoleDataScopeType(IntEnum):
    """Data range"""

    all = 1
    custom = 2


class Role(Enum):
    """Rôles applicatifs. `user` est le rôle par défaut de tout nouveau compte,
    `admin` ouvre le back-office. AgentSys ajoute ici les rôles du cahier des
    charges (valeurs en snake_case, sans accent)."""

    USER = "user"
    ADMIN = "admin"


class Secure_token_type(Enum):
    RESET_PWD = "reset_pwd"
    VERIFY_ACCOUNT = "verif_account"
    UPDATE_EMAIL = "update_email"


# --- Domaine GOOMBO -------------------------------------------------------
# Un StrEnum par liste de valeurs fermée du contrat (CONTRAT.md §3).
# Les valeurs sont celles stockées en base ET échangées avec les clients :
# minuscules, snake_case, sans accent.


class JobStatus(StrEnum):
    """Statut d'un bara. DRAFT, PUBLISHED et DISPUTED sont réservées : présentes,
    jamais produites."""

    BROADCASTING = 'broadcasting'
    OPEN = 'open'
    ASSIGNED = 'assigned'
    CANCELLED = 'cancelled'
    EXPIRED = 'expired'
    DRAFT = 'draft'
    PUBLISHED = 'published'
    IN_PROGRESS = 'in_progress'
    COMPLETED = 'completed'
    DISPUTED = 'disputed'


class PayUnit(StrEnum):
    FORFAIT = 'forfait'
    HEURE = 'heure'
    JOUR = 'jour'


class CandidateStatus(StrEnum):
    """Premier arrivé, premier pris : accepter un bara donne ``accepted`` tout de suite.
    PENDING est réservée : présente, jamais produite."""

    ACCEPTED = 'accepted'
    REJECTED = 'rejected'
    WITHDRAWN = 'withdrawn'
    PENDING = 'pending'


class ReviewIssue(StrEnum):
    """« Ce qui n'a pas marché ». Deux familles : sur un goomboiste, sur un goombosend
    (``rude`` appartient aux deux). Voir ``WORKER_ISSUES`` / ``OWNER_ISSUES``."""

    LATE = 'late'
    NO_SHOW = 'no_show'
    POOR_WORK = 'poor_work'
    LEFT_EARLY = 'left_early'
    RUDE = 'rude'
    UNPAID = 'unpaid'
    PAID_LESS = 'paid_less'
    JOB_DIFFERS = 'job_differs'
    UNSAFE = 'unsafe'


WORKER_ISSUES = frozenset({'late', 'no_show', 'poor_work', 'left_early', 'rude'})
OWNER_ISSUES = frozenset({'unpaid', 'paid_less', 'job_differs', 'unsafe', 'rude'})


class ReportReason(StrEnum):
    NO_SHOW = 'no_show'
    UNPAID = 'unpaid'
    FAKE_JOB = 'fake_job'
    INAPPROPRIATE = 'inappropriate'
    UNSAFE = 'unsafe'
    OTHER = 'other'


class ReportStatus(StrEnum):
    OPEN = 'open'
    RESOLVED = 'resolved'
    DISMISSED = 'dismissed'


class AvailabilityStatus(StrEnum):
    ACTIVE = 'active'
    EXPIRED = 'expired'
    DEACTIVATED = 'deactivated'


class NotificationKind(StrEnum):
    JOB_NEARBY = 'job_nearby'
    CANDIDATE_RECEIVED = 'candidate_received'
    CANDIDATE_ACCEPTED = 'candidate_accepted'
    CANDIDATE_REJECTED = 'candidate_rejected'
    CANDIDATE_WITHDRAWN = 'candidate_withdrawn'
    JOB_FULL = 'job_full'
    ACCOUNT_SUSPENDED = 'account_suspended'
    JOB_STARTED = 'job_started'
    JOB_COMPLETED = 'job_completed'
    REVIEW_RECEIVED = 'review_received'
    JOB_UPDATED = 'job_updated'
    JOB_CANCELLED = 'job_cancelled'
    JOB_EXPIRED = 'job_expired'
    JOB_HIDDEN = 'job_hidden'
    AVAILABILITY_EXPIRING = 'availability_expiring'
    AVAILABILITY_EXPIRED = 'availability_expired'
    MESSAGE_NEW = 'message_new'


class Commune(StrEnum):
    """Les 13 communes du Grand Abidjan."""

    ABOBO = 'abobo'
    ADJAME = 'adjame'
    ANYAMA = 'anyama'
    ATTECOUBE = 'attecoube'
    BINGERVILLE = 'bingerville'
    COCODY = 'cocody'
    KOUMASSI = 'koumassi'
    MARCORY = 'marcory'
    PLATEAU = 'plateau'
    PORT_BOUET = 'port_bouet'
    SONGON = 'songon'
    TREICHVILLE = 'treichville'
    YOPOUGON = 'yopougon'


class JobSort(StrEnum):
    RECENT = 'recent'
    SOONEST = 'soonest'
    PAY_DESC = 'pay_desc'
