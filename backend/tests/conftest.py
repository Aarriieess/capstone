import pytest
from fastapi.testclient import TestClient
from app.main import app
from app.core.rate_limit import limiter

limiter.enabled = False

@pytest.fixture
def client():
    return TestClient(app)
