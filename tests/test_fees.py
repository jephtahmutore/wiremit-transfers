from decimal import Decimal

import pytest

from app.fees import calculate_fee, calculate_total


# The five cases from the brief.
@pytest.mark.parametrize(
    "amount, expected_fee",
    [
        ("10.00", "2.00"),
        ("50.00", "2.00"),
        ("66.67", "2.00"),
        ("100.00", "3.00"),
        ("1000.00", "30.00"),
    ],
)
def test_fee_matches_brief(amount, expected_fee):
    assert calculate_fee(Decimal(amount)) == Decimal(expected_fee)


def test_minimum_fee_applies_below_66_67():
    # 3% of 66.66 is 1.9998, under the minimum, so the fee is 2.00.
    assert calculate_fee(Decimal("66.66")) == Decimal("2.00")


def test_fee_keeps_cents():
    # The old round(fee) turned 7.50 into 8.
    assert calculate_fee(Decimal("250.00")) == Decimal("7.50")


def test_fee_rounds_half_up_to_cents():
    # 3% of 78.25 is 2.3475, which rounds to 2.35.
    assert calculate_fee(Decimal("78.25")) == Decimal("2.35")


def test_fee_is_always_two_decimal_places():
    assert calculate_fee(Decimal("100")).as_tuple().exponent == -2


def test_total_is_amount_plus_fee():
    assert calculate_total(Decimal("100.00")) == Decimal("103.00")
    assert calculate_total(Decimal("10.00")) == Decimal("12.00")
