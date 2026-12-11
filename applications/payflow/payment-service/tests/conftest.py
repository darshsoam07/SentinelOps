import pytest
from app.api.dependencies import current_user
from app.api.routers import payments as routes
from app.main import app
from app.services.payments import PaymentStore
from fastapi.testclient import TestClient


@pytest.fixture
def client(monkeypatch):
    monkeypatch.setattr(routes, "store", PaymentStore())
    app.dependency_overrides[current_user] = lambda: "test-operator"
    with TestClient(app) as client:
        yield client
    app.dependency_overrides.pop(current_user, None)
