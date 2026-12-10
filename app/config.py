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


def cors_origins() -> list[str]:
    """Web origins allowed to call the API from a browser (the Flutter web app)."""
    raw = os.getenv("CORS_ORIGINS", "*")
    return [origin.strip() for origin in raw.split(",") if origin.strip()]
