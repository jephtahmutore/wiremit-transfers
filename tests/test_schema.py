"""The database itself refuses bad data, whatever code is talking to it."""

from decimal import Decimal

import psycopg
import pytest
from psycopg import errors


@pytest.fixture
def db(empty_db):
    empty_db.execute(
        """
        INSERT INTO customers (id, full_name, email) VALUES (1, 'Ann', 'ann@example.com'),
                                                           (2, 'Ben', 'ben@example.com');
        INSERT INTO recipients (id, customer_id, full_name, phone) VALUES (1, 1, 'Ann''s sister', '+263770000001'),
                                                                          (2, 2, 'Ben''s brother', '+263770000002');
        """
    )
    return empty_db


def insert_transfer(db, customer_id=1, recipient_id=1, amount="100.00", fee="3.00", total="103.00", status="PENDING"):
    db.execute(
        "INSERT INTO transfers (customer_id, recipient_id, amount, fee, total, status) VALUES (%s, %s, %s, %s, %s, %s)",
        (customer_id, recipient_id, amount, fee, total, status),
    )


def test_valid_transfer_is_saved_as_pending_with_a_time(db):
    insert_transfer(db)
    row = db.execute("SELECT status, created_at FROM transfers").fetchone()
    assert row["status"] == "PENDING"
    assert row["created_at"] is not None


def test_transfer_to_another_customers_recipient_is_refused(db):
    with pytest.raises(errors.ForeignKeyViolation, match="transfers_recipient_belongs_to_customer"):
        insert_transfer(db, customer_id=1, recipient_id=2)


def test_transfer_for_unknown_customer_is_refused(db):
    with pytest.raises(errors.ForeignKeyViolation):
        insert_transfer(db, customer_id=99, recipient_id=1)


@pytest.mark.parametrize("amount", ["9.99", "1000.01"])
def test_amount_outside_limits_is_refused(db, amount):
    with pytest.raises(errors.CheckViolation, match="transfers_amount_check"):
        insert_transfer(db, amount=amount, total=str(Decimal(amount) + Decimal("3.00")))


def test_fee_under_minimum_is_refused(db):
    with pytest.raises(errors.CheckViolation, match="transfers_fee_check"):
        insert_transfer(db, amount="10.00", fee="1.00", total="11.00")


def test_total_must_equal_amount_plus_fee(db):
    with pytest.raises(errors.CheckViolation, match="transfers_total_check"):
        insert_transfer(db, total="999.99")


def test_unknown_status_is_refused(db):
    with pytest.raises(errors.CheckViolation, match="transfers_status_check"):
        insert_transfer(db, status="DONE")


def test_text_in_money_column_is_refused(db):
    with pytest.raises(psycopg.DataError):
        insert_transfer(db, amount="lots")


def test_duplicate_customer_email_is_refused(db):
    with pytest.raises(errors.UniqueViolation):
        db.execute("INSERT INTO customers (full_name, email) VALUES ('Ann 2', 'ann@example.com')")
