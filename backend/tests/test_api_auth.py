from fastapi.testclient import TestClient

from app import main
from app.auth import TokenVerificationError


client = TestClient(main.app)


def test_me_requires_bearer_token() -> None:
    response = client.get("/api/v1/me")
    assert response.status_code == 401


def test_me_returns_only_verified_subject(monkeypatch) -> None:
    monkeypatch.setattr(
        main,
        "verify_supabase_access_token",
        lambda token: {"sub": "user-123", "role": "authenticated"},
    )
    response = client.get("/api/v1/me", headers={"Authorization": "Bearer test-token"})
    assert response.status_code == 200
    assert response.json() == {"user_id": "user-123", "role": "authenticated"}


def test_admin_route_rejects_customer(monkeypatch) -> None:
    monkeypatch.setattr(
        main,
        "verify_supabase_access_token",
        lambda token: {"sub": "user-123", "role": "authenticated", "app_metadata": {"role": "customer"}},
    )
    response = client.get("/api/v1/admin/me", headers={"Authorization": "Bearer test-token"})
    assert response.status_code == 403


def test_admin_route_accepts_server_managed_admin_claim(monkeypatch) -> None:
    monkeypatch.setattr(
        main,
        "verify_supabase_access_token",
        lambda token: {"sub": "admin-123", "role": "authenticated", "app_metadata": {"role": "admin"}},
    )
    response = client.get("/api/v1/admin/me", headers={"Authorization": "Bearer test-token"})
    assert response.status_code == 200
    assert response.json() == {"user_id": "admin-123", "role": "admin"}


def test_admin_route_rejects_user_metadata_spoof(monkeypatch) -> None:
    monkeypatch.setattr(
        main,
        "verify_supabase_access_token",
        lambda token: {"sub": "user-123", "role": "authenticated", "user_metadata": {"role": "admin"}},
    )
    response = client.get("/api/v1/admin/me", headers={"Authorization": "Bearer test-token"})
    assert response.status_code == 403


def test_invalid_token_returns_generic_401(monkeypatch) -> None:
    def reject(_token: str):
        raise TokenVerificationError("private verifier detail")

    monkeypatch.setattr(main, "verify_supabase_access_token", reject)
    response = client.get("/api/v1/me", headers={"Authorization": "Bearer invalid"})
    assert response.status_code == 401
    assert response.json() == {"detail": "Invalid or expired access token"}
