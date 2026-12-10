"""GET /customers/{id}/transfers. Sample data: customer 1 has 5 transfers (3 PAID, 2 PENDING), customer 4 has none."""


def test_customer_transfers_newest_first(client):
    response = client.get("/customers/1/transfers")
    assert response.status_code == 200
    transfers = response.json()
    assert len(transfers) == 5
    assert all(t["customerId"] == 1 for t in transfers)
    times = [t["createdAt"] for t in transfers]
    assert times == sorted(times, reverse=True)


def test_customer_transfers_status_filter(client):
    transfers = client.get("/customers/1/transfers", params={"status": "PENDING"}).json()
    assert {t["id"] for t in transfers} == {3, 4}


def test_status_filter_ignores_letter_case(client):
    assert len(client.get("/customers/1/transfers", params={"status": "paid"}).json()) == 3


def test_invalid_status_filter_returns_400(client):
    response = client.get("/customers/1/transfers", params={"status": "DONE"})
    assert response.status_code == 400
    assert response.json()["detail"] == "status must be one of PENDING, PAID, FAILED, CANCELLED"


def test_customer_with_no_transfers_gets_empty_list(client):
    response = client.get("/customers/4/transfers")
    assert (response.status_code, response.json()) == (200, [])


def test_unknown_customer_returns_404(client):
    response = client.get("/customers/999/transfers")
    assert response.status_code == 404
    assert response.json()["detail"] == "Customer 999 not found"


def test_new_transfer_appears_first(client):
    created = client.post("/transfers", json={"customerId": 1, "recipientId": 2, "amount": 40}).json()
    assert client.get("/customers/1/transfers").json()[0]["id"] == created["id"]
