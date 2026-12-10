"""Wiremit transfer fee: 3% of the amount, with a minimum fee of USD 2.00.

The original function had three bugs:

    def calculate_fee(amount):
        fee = amount * 0.3      # 1. 0.3 is 30%, not 3%
        if fee < 2:
            fee == 2            # 2. "==" compares and throws the result away; it never sets the fee
        return round(fee)       # 3. round() with no digits drops the cents (7.50 -> 8)

A fourth, hidden problem: floats can't hold most cents exactly (0.1 + 0.2 is
0.30000000000000004). Money is handled with Decimal here, so 66.67 stays 66.67.
"""

from decimal import ROUND_HALF_UP, Decimal

FEE_RATE = Decimal("0.03")      # 3%
MIN_FEE = Decimal("2.00")       # USD
CENTS = Decimal("0.01")


def calculate_fee(amount: Decimal) -> Decimal:
    """Return the fee for a transfer amount, rounded to cents."""
    fee = Decimal(amount) * FEE_RATE
    if fee < MIN_FEE:
        fee = MIN_FEE
    # Round half up (2.345 -> 2.35), the way people expect money to round.
    return fee.quantize(CENTS, rounding=ROUND_HALF_UP)


def calculate_total(amount: Decimal) -> Decimal:
    """The customer pays the amount plus the fee."""
    return (Decimal(amount) + calculate_fee(amount)).quantize(CENTS)
