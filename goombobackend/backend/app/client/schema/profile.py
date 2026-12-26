"""Profils : le mien (avec téléphone) et la fiche publique (jamais de téléphone)."""
from datetime import datetime

from pydantic import Field, field_validator

from backend.app.client.schema.catalog import GetSkillDetail, clean_name
from backend.common.enums import Commune
from backend.common.schema import SchemaBase

MAX_SKILLS = 8


def _blank_to_none(value):
    if isinstance(value, str):
        value = value.strip()
        return value or None
    return value


class UpdateMyProfileParam(SchemaBase):
    full_name: str = Field(min_length=2, max_length=40, description='Nom ou pseudo affiché')
    commune: Commune | None = None
    quartier: str | None = Field(default=None, max_length=80)
    bio: str | None = Field(default=None, max_length=500)
    skill_ids: list[int] = Field(default_factory=list)

    _name = field_validator('full_name', mode='before')(clean_name)
    _blank = field_validator('commune', 'quartier', 'bio', mode='before')(_blank_to_none)

    @field_validator('skill_ids')
    @classmethod
    def _skills(cls, value: list[int]) -> list[int]:
        unique = list(dict.fromkeys(value))
        if len(unique) > MAX_SKILLS:
            raise ValueError(f'Choisissez {MAX_SKILLS} compétences au plus.')
        return unique


class ProfileBase(SchemaBase):
    id: int
    full_name: str
    photo_url: str | None = Field(default=None, description="Chemin à préfixer par l'origine de l'API")
    commune: Commune | None = None
    quartier: str | None = None
    bio: str | None = None
    skills: list[GetSkillDetail] = Field(default_factory=list)
    member_since: datetime
    jobs_published: int = 0
    candidatures_accepted: int = 0
    # Réputation. Sans avis : rating_avg null, à afficher « Nouveau », jamais « 0 ».
    rating_avg: float | None = None
    rating_count: int = 0
    jobs_done: int = 0


class GetMyProfileDetail(ProfileBase):
    phone: str | None = None


class GetPublicProfileDetail(ProfileBase):
    is_available: bool = False


class GetOwnerCardDetail(SchemaBase):
    """Le donneur, tel qu'il apparaît sur la fiche d'un bara."""

    id: int
    full_name: str
    photo_url: str | None = None
    commune: Commune | None = None
    member_since: datetime
    jobs_published: int = 0
    rating_avg: float | None = None
    rating_count: int = 0
