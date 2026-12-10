"""Test setup.

Tests run against a real PostgreSQL database, so they check the actual SQL and
constraints. They use a separate database (wiremit_test by default), create it
if it doesn't exist, and reload the SQL files before every test so each test
starts from the same known state.
"""

import os
from pathlib import Path

import psycopg
import pytest
from psycopg.rows import dict_row

ROOT = Path(__file__).resolve().parent.parent

# Point the app at the test database before anything connects.
os.environ["DB_NAME"] = os.getenv("TEST_DB_NAME", "wiremit_test")

from app.config import database_settings  # noqa: E402


def _create_test_database() -> None:
    settings = database_settings()
    name = settings["dbname"]
    # Connect to the default "postgres" database to create the test one.
    with psycopg.connect(**{**settings, "dbname": "postgres"}, autocommit=True) as conn:
        exists = conn.execute("SELECT 1 FROM pg_database WHERE datname = %s", (name,)).fetchone()
        if not exists:
            conn.execute(f'CREATE DATABASE "{name}"')


def load_sql(*files: str) -> None:
    """Run SQL files from the repo root against the test database."""
    sql = "\n".join((ROOT / name).read_text() for name in files)
    with psycopg.connect(**database_settings()) as conn:
        conn.execute("SET client_min_messages = warning")
        conn.execute(sql)


@pytest.fixture(scope="session")
def database():
    _create_test_database()
    return database_settings()


@pytest.fixture
def empty_db(database):
    """A connection to a database with the tables but no rows."""
    load_sql("schema.sql")
    with psycopg.connect(**database, row_factory=dict_row, autocommit=True) as conn:
        yield conn


@pytest.fixture
def sample_db(database):
    """A connection to a database loaded with schema.sql and seed.sql."""
    load_sql("schema.sql", "seed.sql")
    with psycopg.connect(**database, row_factory=dict_row, autocommit=True) as conn:
        yield conn


@pytest.fixture
def client(sample_db):
    """An API test client, with the sample data freshly loaded."""
    from fastapi.testclient import TestClient

    from app.main import app

    with TestClient(app) as test_client:
        yield test_client
