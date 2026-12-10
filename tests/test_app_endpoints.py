"""Endpoints added for the Flutter app."""


def test_list_customers(client):
    names = [c["fullName"] for c in client.get("/customers").json()]
    assert names == ["Tendai Moyo", "Rutendo Chikwanha", "Farai Ncube", "Chipo Banda"]


def test_list_customer_recipients(client):
    recipients = client.get("/customers/1/recipients").json()
    assert [r["fullName"] for r in recipients] == ["Nyasha Moyo", "Tatenda Moyo"]


def test_recipients_of_unknown_customer_returns_404(client):
    assert client.get("/customers/999/recipients").status_code == 404


def test_fee_quote(client):
    assert client.get("/fees", params={"amount": "100"}).json() == {"amount": "100.00", "fee": "3.00", "total": "103.00"}


def test_fee_quote_applies_minimum(client):
    assert client.get("/fees", params={"amount": "10"}).json()["fee"] == "2.00"


def test_fee_quote_rejects_bad_amount(client):
    response = client.get("/fees", params={"amount": "5"})
    assert response.status_code == 400
    assert response.json()["detail"] == "amount must be between USD 10.00 and USD 1,000.00"


def test_browser_app_is_allowed_by_cors(client):
    response = client.get("/health", headers={"Origin": "http://localhost:5000"})
    assert response.headers["access-control-allow-origin"] == "*"
