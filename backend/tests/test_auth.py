from app.auth import TokenVerificationError, verify_supabase_access_token


def test_missing_project_url_fails_closed(monkeypatch) -> None:
    monkeypatch.delenv("SUPABASE_URL", raising=False)
    try:
        verify_supabase_access_token("not-a-token")
    except TokenVerificationError as exc:
        assert "not configured" in str(exc)
    else:
        raise AssertionError("Missing project URL must reject token verification")
