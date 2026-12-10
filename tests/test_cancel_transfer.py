"""PATCH /transfers/{id}/cancel. Sample data: 3 and 4 are PENDING, 1 PAID, 7 FAILED, 9 CANCELLED."""

import pytest


def test_cancel_pending_transfer(client):
    response = client.patch("/transfers/3/cancel")
    assert response.status_code == 200
    assert response.json()["status"] == "CANCELLED"
    assert client.get("/transfers/3").json()["status"] == "CANCELLED"


@pytest.mark.parametrize("transfer_id, status", [(1, "PAID"), (7, "FAILED"), (9, "CANCELLED")])
def test_cancel_non_pending_transfer_returns_409(client, transfer_id, status):
    response = client.patch(f"/transfers/{transfer_id}/cancel")
    assert response.status_code == 409
    assert response.json()["detail"] == f"Transfer {transfer_id} is {status}; only PENDING transfers can be cancelled"
    # Nothing changed.
    assert client.get(f"/transfers/{transfer_id}").json()["status"] == status


def test_cancel_twice_returns_409_the_second_time(client):
    assert client.patch("/transfers/4/cancel").status_code == 200
    assert client.patch("/transfers/4/cancel").status_code == 409


def test_cancel_missing_transfer_returns_404(client):
    assert client.patch("/transfers/99999/cancel").status_code == 404
