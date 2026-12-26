"""Référentiels : catégories, compétences, communes."""
from pydantic import Field, field_validator

from backend.common.enums import Commune
from backend.common.schema import SchemaBase


def clean_name(value: str | None) -> str | None:
    """Espaces superflus retirés ; les bornes de longueur s'appliquent au résultat."""
    return ' '.join(value.split()) if value is not None else None


class GetCategoryDetail(SchemaBase):
    id: int
    name: str
    slug: str


class GetSkillDetail(SchemaBase):
    id: int
    name: str


class GetJobTypeDetail(SchemaBase):
    """Un type de bara du catalogue."""

    id: int
    name: str
    category_id: int


class GetCommuneDetail(SchemaBase):
    value: Commune
    label: str
    latitude: float
    longitude: float


# --- Back-office -------------------------------------------------------------
class CreateCategoryParam(SchemaBase):
    name: str = Field(min_length=2, max_length=60)
    sort_order: int | None = Field(default=None, ge=0, le=10_000)

    _name = field_validator('name', mode='before')(clean_name)


class UpdateCategoryParam(SchemaBase):
    name: str | None = Field(default=None, min_length=2, max_length=60)
    sort_order: int | None = Field(default=None, ge=0, le=10_000)
    is_active: bool | None = None

    _name = field_validator('name', mode='before')(clean_name)


class CreateSkillParam(CreateCategoryParam):
    pass


class UpdateSkillParam(UpdateCategoryParam):
    pass


class GetAdminCategoryDetail(SchemaBase):
    id: int
    name: str
    slug: str
    is_active: bool
    sort_order: int
    jobs_count: int = 0


class GetAdminSkillDetail(SchemaBase):
    id: int
    name: str
    is_active: bool
    sort_order: int
    users_count: int = 0


class CreateJobTypeParam(SchemaBase):
    category_id: int
    name: str = Field(min_length=3, max_length=80)
    sort_order: int | None = Field(default=None, ge=0, le=10_000)

    _name = field_validator('name', mode='before')(clean_name)


class UpdateJobTypeParam(SchemaBase):
    name: str | None = Field(default=None, min_length=3, max_length=80)
    category_id: int | None = None
    sort_order: int | None = Field(default=None, ge=0, le=10_000)
    is_active: bool | None = None

    _name = field_validator('name', mode='before')(clean_name)


class GetAdminJobTypeDetail(SchemaBase):
    id: int
    name: str
    category: GetCategoryDetail
    is_active: bool
    sort_order: int
    jobs_count: int = 0
