"""Référentiels servis aux clients : catégories, catalogue des bara, compétences, communes."""
import unicodedata

from backend.app.client.schema.catalog import GetCategoryDetail, GetCommuneDetail, GetJobTypeDetail, GetSkillDetail
from backend.common.enums import Commune
from backend.crud.crud_job_category import job_category_dao
from backend.crud.crud_job_type import job_type_dao
from backend.crud.crud_skill import skill_dao
from backend.database.db_postgres import async_db_session

# Libellé et centre de chaque commune du Grand Abidjan (CONTRAT §3) : repris tels
# quels par le mobile (carte centrée sur la commune choisie).
COMMUNES: dict[Commune, tuple[str, float, float]] = {
    Commune.ABOBO: ('Abobo', 5.4160, -4.0160),
    Commune.ADJAME: ('Adjamé', 5.3650, -4.0230),
    Commune.ANYAMA: ('Anyama', 5.4940, -4.0520),
    Commune.ATTECOUBE: ('Attécoubé', 5.3360, -4.0410),
    Commune.BINGERVILLE: ('Bingerville', 5.3550, -3.8850),
    Commune.COCODY: ('Cocody', 5.3600, -3.9670),
    Commune.KOUMASSI: ('Koumassi', 5.2970, -3.9480),
    Commune.MARCORY: ('Marcory', 5.3030, -3.9830),
    Commune.PLATEAU: ('Plateau', 5.3230, -4.0180),
    Commune.PORT_BOUET: ('Port-Bouët', 5.2560, -3.9260),
    Commune.SONGON: ('Songon', 5.3170, -4.2560),
    Commune.TREICHVILLE: ('Treichville', 5.2950, -4.0080),
    Commune.YOPOUGON: ('Yopougon', 5.3390, -4.0850),
}


def category_detail(category) -> GetCategoryDetail:
    return GetCategoryDetail(id=category.id, name=category.name, slug=category.slug)


def job_type_detail(job_type) -> GetJobTypeDetail:
    return GetJobTypeDetail(id=job_type.id, name=job_type.name, category_id=job_type.category_id)


def fold(text: str) -> str:
    """Minuscules sans accent : « Décharger » et « decharger » se trouvent l'un l'autre."""
    decomposed = unicodedata.normalize('NFKD', text or '')
    return ''.join(ch for ch in decomposed if not unicodedata.combining(ch)).lower().replace('’', "'").strip()


def matches(name: str, q: str | None) -> bool:
    """Tous les mots saisis figurent dans le nom (sans casse ni accent)."""
    words = fold(q or '').split()
    folded = fold(name)
    return all(word in folded for word in words)


def skill_detail(skill) -> GetSkillDetail:
    return GetSkillDetail(id=skill.id, name=skill.name)


class CatalogService:
    @staticmethod
    async def categories() -> list[GetCategoryDetail]:
        async with async_db_session() as db:
            return [category_detail(c) for c in await job_category_dao.list_all(db, active_only=True)]

    @staticmethod
    async def job_types(*, category_id: int | None, q: str | None) -> list[GetJobTypeDetail]:
        """Le catalogue actif, en un appel : par catégorie puis ordre d'affichage."""
        async with async_db_session() as db:
            rows = await job_type_dao.catalogue(db, active_only=True, category_id=category_id)
            return [job_type_detail(t) for t in rows if matches(t.name, q)]

    @staticmethod
    async def skills() -> list[GetSkillDetail]:
        async with async_db_session() as db:
            return [skill_detail(s) for s in await skill_dao.list_all(db, active_only=True)]

    @staticmethod
    async def communes() -> list[GetCommuneDetail]:
        # L'ordre alphabétique des valeurs est aussi celui des libellés.
        return [
            GetCommuneDetail(value=commune, label=label, latitude=lat, longitude=lng)
            for commune, (label, lat, lng) in sorted(COMMUNES.items(), key=lambda item: item[0].value)
        ]


catalog_service: CatalogService = CatalogService()
