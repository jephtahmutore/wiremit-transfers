"""Wiremit transfers API.

Run locally:  uvicorn app.main:app --reload
Interactive docs: http://localhost:8000/docs
"""

from typing import Annotated

import psycopg
from fastapi import Depends, FastAPI, HTTPException, Query, Request
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse

from app.config import cors_origins
from app.db import connect, get_db
from app.fees import CENTS, calculate_fee, calculate_total
from app.schemas import (
    AmountIn,
    CustomerOut,
    FeeQuote,
    RecipientOut,
    TransferCreate,
    TransferOut,
    TransferStatus,
)

app = FastAPI(title="Wiremit Transfers API", version="1.0.0")

# Lets the Flutter web app, served from another origin, call the API from a browser.
app.add_middleware(
    CORSMiddleware,
    allow_origins=cors_origins(),
    allow_methods=["GET", "POST", "PATCH"],
    allow_headers=["Content-Type"],
)

Db = Annotated[psycopg.Connection, Depends(get_db)]

# One query, reused, so every endpoint returns a transfer in the same shape.
TRANSFER_SELECT = """
    SELECT t.id, t.customer_id, t.recipient_id, r.full_name AS recipient_name,
           t.amount, t.fee, t.total, t.status, t.created_at, t.updated_at
    FROM transfers t
    JOIN recipients r ON r.id = t.recipient_id
"""


# ---------------------------------------------------------------------------
# Error handling
# ---------------------------------------------------------------------------

@app.exception_handler(RequestValidationError)
async def invalid_input(request: Request, exc: RequestValidationError):
    """Bad input gets 400 (FastAPI's default is 422) with a message a person can read."""
    errors = []
    for error in exc.errors():
        if error["type"] == "json_invalid":
            errors.append({"field": "body", "message": "Request body must be valid JSON"})
            continue
        field = str(error["loc"][-1]) if error["loc"] else "body"
        message = error["msg"].removeprefix("Value error, ")
        if error["type"] == "missing":
            message = f"{field} is required"
        errors.append({"field": field, "message": message})
    summary = "; ".join(e["message"] for e in errors)
    return JSONResponse(status_code=400, content={"detail": summary, "errors": errors})


@app.exception_handler(psycopg.OperationalError)
async def database_down(request: Request, exc: psycopg.OperationalError):
    return JSONResponse(status_code=503, content={"detail": "Database unavailable, try again shortly"})


def fetch_transfer(db: psycopg.Connection, transfer_id: int) -> dict | None:
    return db.execute(TRANSFER_SELECT + " WHERE t.id = %s", (transfer_id,)).fetchone()


def require_customer(db: psycopg.Connection, customer_id: int) -> None:
    if db.execute("SELECT 1 FROM customers WHERE id = %s", (customer_id,)).fetchone() is None:
        raise HTTPException(status_code=404, detail=f"Customer {customer_id} not found")


# ---------------------------------------------------------------------------
# Endpoints
# ---------------------------------------------------------------------------

@app.get("/health")
def health():
    """ok if the database answers, 503 if it can't be reached."""
    try:
        with connect() as conn:
            conn.execute("SELECT 1")
    except psycopg.Error:
        return JSONResponse(status_code=503, content={"status": "error", "detail": "Database unreachable"})
    return {"status": "ok"}


@app.post("/transfers", status_code=201, response_model=TransferOut)
def create_transfer(body: TransferCreate, db: Db):
    """Create a PENDING transfer. The server works out the fee; the client never sends it."""
    customer = db.execute("SELECT id FROM customers WHERE id = %s", (body.customer_id,)).fetchone()
    if customer is None:
        raise HTTPException(status_code=400, detail=f"Customer {body.customer_id} does not exist")

    recipient = db.execute(
        "SELECT id FROM recipients WHERE id = %s AND customer_id = %s",
        (body.recipient_id, body.customer_id),
    ).fetchone()
    if recipient is None:
        raise HTTPException(
            status_code=400,
            detail=f"Recipient {body.recipient_id} is not one of customer {body.customer_id}'s recipients",
        )

    row = db.execute(
        """
        INSERT INTO transfers (customer_id, recipient_id, amount, fee, total, status)
        VALUES (%s, %s, %s, %s, %s, 'PENDING')
        RETURNING id
        """,
        (body.customer_id, body.recipient_id, body.amount,
         calculate_fee(body.amount), calculate_total(body.amount)),
    ).fetchone()
    return fetch_transfer(db, row["id"])


@app.get("/transfers/{transfer_id}", response_model=TransferOut)
def get_transfer(transfer_id: int, db: Db):
    transfer = fetch_transfer(db, transfer_id)
    if transfer is None:
        raise HTTPException(status_code=404, detail=f"Transfer {transfer_id} not found")
    return transfer


@app.patch("/transfers/{transfer_id}/cancel", response_model=TransferOut)
def cancel_transfer(transfer_id: int, db: Db):
    """Cancel a PENDING transfer.

    The status check and the update happen in one statement, so if two cancel
    requests (or a cancel and a payment) arrive at the same moment, only one wins.
    """
    updated = db.execute(
        """
        UPDATE transfers SET status = 'CANCELLED', updated_at = now()
        WHERE id = %s AND status = 'PENDING'
        RETURNING id
        """,
        (transfer_id,),
    ).fetchone()
    if updated is None:
        transfer = fetch_transfer(db, transfer_id)
        if transfer is None:
            raise HTTPException(status_code=404, detail=f"Transfer {transfer_id} not found")
        raise HTTPException(
            status_code=409,
            detail=f"Transfer {transfer_id} is {transfer['status']}; only PENDING transfers can be cancelled",
        )
    return fetch_transfer(db, transfer_id)


@app.get("/customers/{customer_id}/transfers", response_model=list[TransferOut])
def list_customer_transfers(customer_id: int, db: Db, status: str | None = None):
    """A customer's transfers, newest first. ?status=PENDING filters (any letter case)."""
    require_customer(db, customer_id)

    sql = TRANSFER_SELECT + " WHERE t.customer_id = %s"
    params: list = [customer_id]
    if status is not None:
        allowed = [s.value for s in TransferStatus]
        if status.upper() not in allowed:
            raise HTTPException(status_code=400, detail=f"status must be one of {', '.join(allowed)}")
        sql += " AND t.status = %s"
        params.append(status.upper())
    sql += " ORDER BY t.created_at DESC, t.id DESC"
    return db.execute(sql, params).fetchall()


# ---------------------------------------------------------------------------
# Extra endpoints for the Flutter app
# ---------------------------------------------------------------------------

@app.get("/customers", response_model=list[CustomerOut])
def list_customers(db: Db):
    return db.execute("SELECT id, full_name, email FROM customers ORDER BY id").fetchall()


@app.get("/customers/{customer_id}/recipients", response_model=list[RecipientOut])
def list_customer_recipients(customer_id: int, db: Db):
    require_customer(db, customer_id)
    return db.execute(
        "SELECT id, customer_id, full_name, phone, country FROM recipients"
        " WHERE customer_id = %s ORDER BY full_name",
        (customer_id,),
    ).fetchall()


@app.get("/fees", response_model=FeeQuote)
def quote_fee(query: Annotated[AmountIn, Query()]):
    """Fee and total for an amount, so the app shows the same numbers the server will charge."""
    amount = query.amount.quantize(CENTS)
    return {"amount": amount, "fee": calculate_fee(amount), "total": calculate_total(amount)}
