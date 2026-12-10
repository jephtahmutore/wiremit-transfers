import psycopg

import app.main


def test_health_ok(client):
    response = client.get("/health")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}


def test_health_reports_database_down(client, monkeypatch):
    def broken_connect():
        raise psycopg.OperationalError("connection refused")

    monkeypatch.setattr(app.main, "connect", broken_connect)
    response = client.get("/health")
    assert response.status_code == 503
    assert response.json() == {"status": "error", "detail": "Database unreachable"}
