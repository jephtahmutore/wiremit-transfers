"""Wiremit transfers API.

Run locally:  uvicorn app.main:app --reload
Interactive docs: http://localhost:8000/docs
"""

import psycopg
from fastapi import FastAPI
from fastapi.responses import JSONResponse

from app.db import connect

app = FastAPI(title="Wiremit Transfers API", version="1.0.0")


@app.get("/health")
def health():
    """ok if the database answers, 503 if it can't be reached."""
    try:
        with connect() as conn:
            conn.execute("SELECT 1")
    except psycopg.Error:
        return JSONResponse(status_code=503, content={"status": "error", "detail": "Database unreachable"})
    return {"status": "ok"}
