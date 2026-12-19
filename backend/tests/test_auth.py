from app.auth import TokenVerificationError, verify_supabase_access_token


def test_missing_project_url_fails_closed(monkeypatch) -> None:
    monkeypatch.delenv("SUPABASE_URL", raising=False)
    try:
        verify_supabase_access_token("not-a-token")
    except TokenVerificationError as exc:
        assert "HTTPS Supabase project URL" in str(exc)
    else:
        raise AssertionError("Missing project URL must reject token verification")


def test_non_https_project_url_fails_closed(monkeypatch) -> None:
    monkeypatch.setenv("SUPABASE_URL", "http://example.supabase.co")
    try:
        verify_supabase_access_token("not-a-token")
    except TokenVerificationError:
        pass
    else:
        raise AssertionError("Non-HTTPS project URL must be rejected")


def test_project_url_with_path_fails_closed(monkeypatch) -> None:
    monkeypatch.setenv("SUPABASE_URL", "https://example.supabase.co/untrusted")
    try:
        verify_supabase_access_token("not-a-token")
    except TokenVerificationError:
        pass
    else:
        raise AssertionError("Project URL paths must be rejected")
