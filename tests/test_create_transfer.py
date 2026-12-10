"""POST /transfers. Sample data: customer 1 owns recipients 1 and 2; recipient 3 belongs to customer 2."""

import pytest


def new_transfer(**overrides):
    return {"customerId": 1, "recipientId": 1, "amount": 100, **overrides}


def test_create_transfer_calculates_fee_and_saves_as_pending(client, sample_db):
    response = client.post("/transfers", json=new_transfer(amount=250))

    assert response.status_code == 201
    body = response.json()
    assert body["customerId"] == 1
    assert body["recipientId"] == 1
    assert body["recipientName"] == "Nyasha Moyo"
    assert (body["amount"], body["fee"], body["total"]) == ("250.00", "7.50", "257.50")
    assert body["status"] == "PENDING"

    # It was really saved.
    saved = sample_db.execute("SELECT status, total FROM transfers WHERE id = %s", (body["id"],)).fetchone()
    assert (saved["status"], str(saved["total"])) == ("PENDING", "257.50")


def test_create_transfer_applies_minimum_fee(client):
    body = client.post("/transfers", json=new_transfer(amount="66.67")).json()
    assert (body["fee"], body["total"]) == ("2.00", "68.67")


@pytest.mark.parametrize("amount", [10, 1000, "10.00", 999.99])
def test_amount_limits_are_inclusive(client, amount):
    assert client.post("/transfers", json=new_transfer(amount=amount)).status_code == 201


@pytest.mark.parametrize("amount", [9.99, 1000.01, 0, -50, "abc", True, None, 100.555])
def test_invalid_amount_is_rejected(client, amount):
    response = client.post("/transfers", json=new_transfer(amount=amount))
    assert response.status_code == 400
    assert response.json()["errors"][0]["field"] == "amount"


def test_amount_out_of_range_has_clear_message(client):
    response = client.post("/transfers", json=new_transfer(amount=5))
    assert response.status_code == 400
    assert response.json()["detail"] == "amount must be between USD 10.00 and USD 1,000.00"


def test_missing_fields_are_listed(client):
    response = client.post("/transfers", json={"amount": 50})
    assert response.status_code == 400
    assert response.json()["detail"] == "customerId is required; recipientId is required"


@pytest.mark.parametrize("customer_id", ["1", 1.5, 0, -1])
def test_customer_id_must_be_a_positive_whole_number(client, customer_id):
    assert client.post("/transfers", json=new_transfer(customerId=customer_id)).status_code == 400


def test_malformed_json_is_rejected(client):
    response = client.post("/transfers", content="{not json", headers={"Content-Type": "application/json"})
    assert response.status_code == 400
    assert response.json()["detail"] == "Request body must be valid JSON"


def test_unknown_customer_is_rejected(client):
    response = client.post("/transfers", json=new_transfer(customerId=999))
    assert response.status_code == 400
    assert response.json()["detail"] == "Customer 999 does not exist"


def test_recipient_of_another_customer_is_rejected(client):
    response = client.post("/transfers", json=new_transfer(recipientId=3))
    assert response.status_code == 400
    assert response.json()["detail"] == "Recipient 3 is not one of customer 1's recipients"


def test_client_cannot_set_its_own_fee_or_status(client):
    body = client.post("/transfers", json=new_transfer(fee=0, total=100, status="PAID")).json()
    assert (body["fee"], body["status"]) == ("3.00", "PENDING")
