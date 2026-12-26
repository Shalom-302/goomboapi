"""Géographie et confidentialité des positions : LA seule implémentation (CONTRAT §4).

- distance : haversine en mètres, après un pré-filtre SQL par boîte englobante ;
- distance servie : arrondie à la centaine de mètres (100 au minimum) ;
- position floutée d'un bara : centre de la maille de 0,005° (environ 550 m) ;
- zones de disponibilité : maille de 0,01° (environ 1,1 km).

Aucune position exacte ne doit sortir du serveur sans passer par ce module.
"""
import math

from datetime import datetime, timedelta

EARTH_RADIUS_M = 6_371_000
JOB_CELL_DEG = 0.005
ZONE_CELL_DEG = 0.01
_KM_PER_DEG_LAT = 111.32


def haversine_m(lat1: float, lng1: float, lat2: float, lng2: float) -> float:
    phi1, phi2 = math.radians(lat1), math.radians(lat2)
    d_phi = phi2 - phi1
    d_lambda = math.radians(lng2 - lng1)
    a = math.sin(d_phi / 2) ** 2 + math.cos(phi1) * math.cos(phi2) * math.sin(d_lambda / 2) ** 2
    return 2 * EARTH_RADIUS_M * math.asin(min(1.0, math.sqrt(a)))


def bounding_box(lat: float, lng: float, radius_km: float) -> tuple[float, float, float, float]:
    """(lat min, lat max, lng min, lng max) : un peu plus large que le cercle, jamais plus étroite."""
    d_lat = radius_km / _KM_PER_DEG_LAT * 1.01
    cos_lat = max(math.cos(math.radians(lat)), 0.01)
    d_lng = radius_km / (_KM_PER_DEG_LAT * cos_lat) * 1.01
    return lat - d_lat, lat + d_lat, lng - d_lng, lng + d_lng


def served_distance(meters: float | None) -> int | None:
    """Distance telle qu'elle sort du serveur : centaine de mètres la plus proche, 100 au minimum."""
    if meters is None:
        return None
    return max(100, int(round(meters / 100.0)) * 100)


def _cell_center(value: float, cell: float) -> float:
    return round((math.floor(value / cell) + 0.5) * cell, 6)


def blur(lat: float, lng: float) -> tuple[float, float]:
    """Position floutée d'un bara. Déterministe : même bara, même point."""
    return _cell_center(lat, JOB_CELL_DEG), _cell_center(lng, JOB_CELL_DEG)


def zone(lat: float, lng: float) -> tuple[float, float]:
    """Centre de la maille de disponibilité qui contient le point."""
    return _cell_center(lat, ZONE_CELL_DEG), _cell_center(lng, ZONE_CELL_DEG)


def format_distance(meters: float) -> str:
    """« 800 m », « 2,3 km » (à partir de la distance servie)."""
    served = served_distance(meters) or 100
    if served < 1000:
        return f'{served} m'
    return f'{served / 1000:.1f}'.replace('.', ',') + ' km'


def format_amount(amount: int) -> str:
    """« 5 000 FCFA »."""
    return f'{amount:,}'.replace(',', ' ') + ' FCFA'


def overlaps(start_a: datetime, minutes_a: int, start_b: datetime, minutes_b: int) -> bool:
    """Deux créneaux [début, début + durée] se coupent."""
    return start_a < start_b + timedelta(minutes=minutes_b) and start_b < start_a + timedelta(minutes=minutes_a)
