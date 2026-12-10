"""Shapes of the JSON going in and out of the API.

The API speaks camelCase (customerId) while the database uses snake_case
(customer_id). Pydantic's alias generator maps between the two.
Money goes out as strings ("103.00") so no client turns it into a rounded float.
"""

from datetime import datetime
from decimal import Decimal
from enum import Enum

from pydantic import BaseModel, ConfigDict, Field, StrictInt, field_validator
from pydantic.alias_generators import to_camel

MIN_AMOUNT = Decimal("10")
MAX_AMOUNT = Decimal("1000")


class TransferStatus(str, Enum):
    PENDING = "PENDING"
    PAID = "PAID"
    FAILED = "FAILED"
    CANCELLED = "CANCELLED"


class CamelModel(BaseModel):
    model_config = ConfigDict(alias_generator=to_camel, populate_by_name=True)


class AmountIn(CamelModel):
    """An amount checked against Wiremit's limits. Used by transfers and fee quotes."""

    amount: Decimal

    @field_validator("amount", mode="before")
    @classmethod
    def amount_is_a_number(cls, value):
        # Accept 100, 100.5 or "100.50"; refuse true/false, which Python treats as 1/0.
        if isinstance(value, bool) or not isinstance(value, (int, float, str)):
            raise ValueError("amount must be a number, like 100 or 100.50")
        return value

    @field_validator("amount")
    @classmethod
    def amount_in_range(cls, value: Decimal) -> Decimal:
        if not value.is_finite():
            raise ValueError("amount must be a number, like 100 or 100.50")
        if value.as_tuple().exponent < -2:
            raise ValueError("amount can't have more than 2 decimal places")
        if not MIN_AMOUNT <= value <= MAX_AMOUNT:
            raise ValueError("amount must be between USD 10.00 and USD 1,000.00")
        return value


class TransferCreate(AmountIn):
    # StrictInt refuses "1", 1.5 and true, so only real whole numbers get through.
    customer_id: StrictInt = Field(gt=0)
    recipient_id: StrictInt = Field(gt=0)


class TransferOut(CamelModel):
    id: int
    customer_id: int
    recipient_id: int
    recipient_name: str | None = None
    amount: Decimal
    fee: Decimal
    total: Decimal
    status: TransferStatus
    created_at: datetime
    updated_at: datetime


class CustomerOut(CamelModel):
    id: int
    full_name: str
    email: str


class RecipientOut(CamelModel):
    id: int
    customer_id: int
    full_name: str
    phone: str
    country: str


class FeeQuote(CamelModel):
    amount: Decimal
    fee: Decimal
    total: Decimal
