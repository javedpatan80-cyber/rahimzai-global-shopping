from fastapi.testclient import TestClient

from app.main import app

client = TestClient(app)


def test_health_endpoint_reports_service_status() -> None:
    response = client.get("/api/v1/health")

    assert response.status_code == 200
    assert response.json() == {
        "status": "ok",
        "service": "rahimzai-global-shopping-api",
        "version": "0.3.0",
    }


def test_unknown_route_is_not_found() -> None:
    response = client.get("/api/v1/not-a-route")

    assert response.status_code == 404
