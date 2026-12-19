"""Cryptographic verification for Supabase Auth access tokens.

Only asymmetric Supabase Auth signing keys are accepted here. Configure
SUPABASE_URL in the backend environment; never put a signing secret or
service-role key in a client application.
"""
from __future__ import annotations

import os
from functools import lru_cache
from typing import Any
from urllib.parse import urlsplit

import jwt
from jwt import PyJWKClient


class TokenVerificationError(ValueError):
    """Raised when a bearer token cannot be trusted."""


@lru_cache(maxsize=4)
def _jwks_client(jwks_url: str) -> PyJWKClient:
    return PyJWKClient(jwks_url, cache_keys=True, timeout=5)


def verify_supabase_access_token(token: str) -> dict[str, Any]:
    """Verify signature and standard claims against this project's Auth JWKS."""
    project_url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
    try:
        parsed_url = urlsplit(project_url)
        valid_project_url = (
            parsed_url.scheme == "https"
            and bool(parsed_url.hostname)
            and parsed_url.username is None
            and parsed_url.password is None
            and parsed_url.path in ("", "/")
            and not parsed_url.query
            and not parsed_url.fragment
        )
    except ValueError:
        valid_project_url = False

    if not valid_project_url:
        raise TokenVerificationError("A valid HTTPS Supabase project URL is required")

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
    except Exception as exc:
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
