"""Pagination SQL partagée par les DAO du domaine (page, size) -> (lignes, total)."""
from sqlalchemy import Select, func, select
from sqlalchemy.ext.asyncio import AsyncSession


def like(value: str) -> str:
    """Motif ILIKE avec échappement des jokers saisis par l'utilisateur."""
    escaped = value.strip().replace('\\', '\\\\').replace('%', '\\%').replace('_', '\\_')
    return f'%{escaped}%'


async def fetch_page(db: AsyncSession, stmt: Select, page: int, size: int) -> tuple[list, int]:
    total = int(await db.scalar(select(func.count()).select_from(stmt.order_by(None).subquery())) or 0)
    rows = (await db.execute(stmt.limit(size).offset((page - 1) * size))).scalars().all()
    return list(rows), total
