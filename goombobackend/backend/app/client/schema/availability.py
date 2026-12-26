"""Disponibilité d'un goomboiste et zones de disponibilité (jamais de position exacte)."""
from datetime import datetime
from typing import Literal

from pydantic import Field

from backend.common.schema import SchemaBase


class ActivateAvailabilityParam(SchemaBase):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)


class GetAvailabilityDetail(SchemaBase):
    status: Literal['active', 'off']
    started_at: datetime | None = None
    expires_at: datetime | None = None
    remaining_seconds: int = 0
    duration_minutes: int = Field(description="Durée d'une session (réglage)")
    radius_km: int = Field(description='Rayon initial de diffusion des bara')


class GetAvailabilityZoneDetail(SchemaBase):
    latitude: float = Field(description='Centre de la maille de 0,01°')
    longitude: float
    count: int


class GetAvailabilityZonesDetail(SchemaBase):
    count: int
    zones: list[GetAvailabilityZoneDetail] = Field(default_factory=list)
