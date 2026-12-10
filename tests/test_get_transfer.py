def test_get_transfer(client):
    response = client.get("/transfers/1")
    assert response.status_code == 200
    body = response.json()
    assert (body["id"], body["recipientName"], body["total"], body["status"]) == (1, "Nyasha Moyo", "103.00", "PAID")


def test_new_transfer_can_be_read_back(client):
    created = client.post("/transfers", json={"customerId": 1, "recipientId": 2, "amount": 40}).json()
    assert client.get(f"/transfers/{created['id']}").json() == created


def test_get_missing_transfer_returns_404(client):
    response = client.get("/transfers/99999")
    assert response.status_code == 404
    assert response.json()["detail"] == "Transfer 99999 not found"


def test_non_numeric_id_returns_400(client):
    assert client.get("/transfers/abc").status_code == 400
