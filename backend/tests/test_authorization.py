from app.authorization import is_admin_user, is_authenticated_user


def test_authenticated_customer_is_not_admin() -> None:
    claims = {"sub": "customer-123", "role": "authenticated", "app_metadata": {"role": "customer"}}

    assert is_authenticated_user(claims)
    assert not is_admin_user(claims)


def test_server_managed_app_metadata_can_grant_admin_role() -> None:
    claims = {"sub": "admin-123", "role": "authenticated", "app_metadata": {"role": "admin"}}

    assert is_admin_user(claims)


def test_user_metadata_cannot_grant_admin_role() -> None:
    claims = {"sub": "customer-123", "role": "authenticated", "user_metadata": {"role": "admin"}}

    assert not is_admin_user(claims)


def test_anonymous_or_missing_subject_cannot_be_admin() -> None:
    assert not is_admin_user({"role": "anon", "app_metadata": {"role": "admin"}})
    assert not is_admin_user({"role": "authenticated", "app_metadata": {"role": "admin"}})


def test_malformed_app_metadata_cannot_be_admin() -> None:
    assert not is_admin_user({"sub": "user-1", "role": "authenticated", "app_metadata": "admin"})
