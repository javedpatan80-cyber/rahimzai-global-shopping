"""Authorization helpers for cryptographically verified Supabase JWT claims.

Call these helpers only after signature, issuer, audience, expiry, and subject
verification. Never pass raw, unverified request data into this module.
"""

from collections.abc import Mapping
from typing import Any


def is_authenticated_user(verified_claims: Mapping[str, Any]) -> bool:
    """Accept only a verified, non-anonymous Supabase authenticated-role token."""
    subject = verified_claims.get("sub")
    return (
        isinstance(subject, str)
        and bool(subject.strip())
        and verified_claims.get("role") == "authenticated"
    )


def is_admin_user(verified_claims: Mapping[str, Any]) -> bool:
    """Read admin role only from server-controlled app_metadata, never user_metadata."""
    if not is_authenticated_user(verified_claims):
        return False

    app_metadata = verified_claims.get("app_metadata")
    if not isinstance(app_metadata, Mapping):
        return False

    return app_metadata.get("role") == "admin"
