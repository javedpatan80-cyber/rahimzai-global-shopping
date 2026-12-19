"""Cryptographic verification for Supabase Auth access tokens.

Only asymmetric Supabase Auth signing keys are accepted here. Configure
SUPABASE_URL in the backend environment; never put a signing secret or
service-role key in a client application.
"""
from __future__ import annotations

import os
from functools import lru_cache
from typing import Any

import jwt
from jwt import InvalidTokenError, PyJWKClient


class TokenVerificationError(ValueError):
    """Raised when a bearer token cannot be trusted."""


@lru_cache(maxsize=4)
def _jwks_client(jwks_url: str) -> PyJWKClient:
    return PyJWKClient(jwks_url, cache_keys=True, timeout=5)


def verify_supabase_access_token(token: str) -> dict[str, Any]:
    """Verify signature and standard claims against this project's Auth JWKS."""
    project_url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
    if not project_url or not project_url.startswith("https://"):
        raise TokenVerificationError("Supabase URL is not configured")

    issuer = f"{project_url}/auth/v1"
    jwks_url = f"{issuer}/.well-known/jwks.json"
    try:
        signing_key = _jwks_client(jwks_url).get_signing_key_from_jwt(token)
        claims = jwt.decode(
            token,
            signing_key.key,
            algorithms=["ES256", "RS256"],
            audience="authenticated",
            issuer=issuer,
            options={"require": ["exp", "iat", "iss", "aud", "sub"]},
            leeway=30,
        )
    except (InvalidTokenError, Exception) as exc:
        # Do not include token contents or remote response details in logs/errors.
        raise TokenVerificationError("Invalid or expired access token") from exc

    if not isinstance(claims, dict):
        raise TokenVerificationError("Invalid access token claims")
    subject = claims.get("sub")
    if not isinstance(subject, str) or not subject.strip():
        raise TokenVerificationError("Access token subject is missing")
    if claims.get("role") != "authenticated":
        raise TokenVerificationError("A signed-in user token is required")
    return claims
