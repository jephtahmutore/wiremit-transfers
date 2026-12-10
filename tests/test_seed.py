"""The sample data loads cleanly and is realistic enough to demo every feature."""

from decimal import ROUND_HALF_UP, Decimal


def count(db, sql):
    return db.execute(sql).fetchone()["count"]


def test_seed_has_at_least_the_rows_the_brief_asks_for(sample_db):
    assert count(sample_db, "SELECT count(*) FROM customers") >= 3
    assert count(sample_db, "SELECT count(*) FROM recipients") >= 4
    assert count(sample_db, "SELECT count(*) FROM transfers") >= 10


def test_seed_uses_every_status(sample_db):
    statuses = {row["status"] for row in sample_db.execute("SELECT DISTINCT status FROM transfers")}
    assert statuses == {"PENDING", "PAID", "FAILED", "CANCELLED"}


def test_seed_fees_follow_the_fee_rule(sample_db):
    for row in sample_db.execute("SELECT amount, fee FROM transfers"):
        three_percent = (row["amount"] * Decimal("0.03")).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP)
        assert row["fee"] == max(Decimal("2.00"), three_percent)


def test_seed_has_older_transfers_and_a_customer_who_never_sent(sample_db):
    assert count(sample_db, "SELECT count(*) FROM transfers WHERE created_at < now() - interval '30 days'") >= 1
    assert count(sample_db, "SELECT count(*) FROM customers c WHERE NOT EXISTS (SELECT 1 FROM transfers t WHERE t.customer_id = c.id)") == 1
