"""Settings come from environment variables, so no password lives in the code."""

import os


def database_settings() -> dict:
    """Connection settings for psycopg, read fresh each time so tests can change them."""
    return {
        "host": os.getenv("DB_HOST", "localhost"),
        "port": int(os.getenv("DB_PORT", "5432")),
        "dbname": os.getenv("DB_NAME", "wiremit"),
        "user": os.getenv("DB_USER", "wiremit"),
        "password": os.getenv("DB_PASSWORD", ""),
        "connect_timeout": int(os.getenv("DB_CONNECT_TIMEOUT", "3")),
    }
