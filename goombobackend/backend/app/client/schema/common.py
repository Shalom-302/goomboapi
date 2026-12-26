"""Formes partagées par les schémas du domaine."""
import math

from typing import Generic, TypeVar

from backend.common.schema import SchemaBase

T = TypeVar('T')

PAGE_SIZE_DEFAULT = 20
PAGE_SIZE_MAX = 50


class Paged(SchemaBase, Generic[T]):
    """Liste paginée (CONTRAT §5) : ``{items, total, page, size, total_pages}``."""

    items: list[T]
    total: int
    page: int
    size: int
    total_pages: int

    @classmethod
    def of(cls, items: list, total: int, page: int, size: int) -> 'Paged':
        return cls(items=items, total=total, page=page, size=size, total_pages=math.ceil(total / size) if size else 0)


class CountDetail(SchemaBase):
    count: int
