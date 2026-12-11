import pytest
from app.api.dependencies import current_user
from app.api.routers import incidents as routes
from app.main import app
from app.services.incidents import IncidentStore
from fastapi.testclient import TestClient


@pytest.fixture
def client(monkeypatch):
    new_store = IncidentStore()
    monkeypatch.setattr(routes, "store", new_store)
    app.dependency_overrides[current_user] = lambda: "test-operator"
    with TestClient(app) as client:
        yield client
    app.dependency_overrides.pop(current_user, None)
