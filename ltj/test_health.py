import pytest
from django.db import OperationalError, connection


def test_healthz_does_not_need_database(client):
    assert client.get("/healthz").status_code == 200


@pytest.mark.django_db
def test_readiness_with_database(client):
    response = client.get("/readiness")
    assert response.status_code == 200
    assert response.json()["database"] == "ok"


@pytest.mark.django_db
def test_readiness_without_database(client, monkeypatch):
    def unavailable():
        raise OperationalError("Database unavailable")

    monkeypatch.setattr(connection, "cursor", unavailable)
    response = client.get("/readiness")
    assert response.status_code == 503
    assert response.json()["database"] == "error"
