"""Database access with plain SQL through psycopg.

Each request opens one connection. Rows come back as dicts, e.g. {"id": 1, ...}.
Leaving the "with" block commits the transaction, or rolls it back on an error.
"""

from collections.abc import Iterator

import psycopg
from psycopg.rows import dict_row

from app.config import database_settings


def connect() -> psycopg.Connection:
    return psycopg.connect(**database_settings(), row_factory=dict_row)


def get_db() -> Iterator[psycopg.Connection]:
    """FastAPI dependency: one connection per request, closed afterwards."""
    with connect() as conn:
        yield conn
