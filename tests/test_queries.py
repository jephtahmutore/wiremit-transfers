"""The three reports in queries.sql return the right rows from the sample data."""

from decimal import Decimal

import pytest

from tests.conftest import ROOT


def report(letter: str) -> str:
    """Pick report (a), (b) or (c) out of queries.sql, so the test runs the real file."""
    statements = [s for s in (ROOT / "queries.sql").read_text().split(";") if "SELECT" in s]
    return dict(zip("abc", statements))[letter]


@pytest.fixture
def run(sample_db):
    return lambda letter: sample_db.execute(report(letter)).fetchall()


def test_report_a_lists_pending_transfers_older_than_an_hour_with_names(run):
    rows = run("a")
    # Seed: transfer 3 (3 hours) and 8 (2 hours). Transfers 4 and 11 are PENDING but recent.
    assert [r["transfer_id"] for r in rows] == [3, 8]
    assert (rows[0]["customer_name"], rows[0]["recipient_name"]) == ("Tendai Moyo", "Nyasha Moyo")


def test_report_b_totals_this_month_highest_first_without_failed_or_cancelled(run, sample_db):
    early = sample_db.execute("SELECT now() - date_trunc('month', now()) < interval '9 hours' AS early").fetchone()
    if early["early"]:
        pytest.skip("sample transfers from the last 8 hours may fall in last month")
    rows = run("b")
    assert [r["customer_name"] for r in rows] == ["Rutendo Chikwanha", "Tendai Moyo", "Farai Ncube"]
    # Rutendo: 1000 PAID + 500 PENDING. The FAILED 66.67 and CANCELLED 10.00 are left out.
    assert (rows[0]["total_amount"], rows[0]["total_fees"]) == (Decimal("1500.00"), Decimal("45.00"))


def test_report_c_lists_customers_who_never_sent(run):
    assert [r["full_name"] for r in run("c")] == ["Chipo Banda"]
