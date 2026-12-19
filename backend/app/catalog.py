"""Read-only public catalog access using the Supabase anon/publishable key.

This module intentionally never uses a service-role key. PostgreSQL grants and RLS
remain the authorization boundary for public product reads.
"""
from __future__ import annotations

import os
from typing import Any
from urllib.parse import urlsplit

import httpx


class CatalogUnavailable(RuntimeError):
    """Raised when the public catalog cannot be fetched safely."""


async def fetch_public_products(limit: int = 20) -> list[dict[str, Any]]:
    project_url = os.environ.get("SUPABASE_URL", "").strip().rstrip("/")
    publishable_key = os.environ.get("SUPABASE_PUBLISHABLE_KEY", "").strip()

    try:
        parsed = urlsplit(project_url)
        valid_url = (
            parsed.scheme == "https"
            and bool(parsed.hostname)
            and parsed.username is None
            and parsed.password is None
            and parsed.path in ("", "/")
            and not parsed.query
            and not parsed.fragment
        )
    except ValueError:
        valid_url = False

    if not valid_url or not publishable_key:
        raise CatalogUnavailable("Catalog configuration is incomplete")

    params = [
        ("select", "id,name,price,currency,category,description,image_url,created_at,seller_stores!inner(store_name,slug,country)"),
        ("is_active", "eq.true"),
        ("seller_stores.is_active", "eq.true"),
        ("order", "created_at.desc"),
        ("limit", str(max(1, min(int(limit), 50)))),
    ]
    headers = {
        "apikey": publishable_key,
        "Authorization": f"Bearer {publishable_key}",
        "Accept": "application/json",
    }

    try:
        async with httpx.AsyncClient(timeout=httpx.Timeout(5.0, connect=3.0)) as client:
            response = await client.get(
                f"{project_url}/rest/v1/seller_products",
                params=params,
                headers=headers,
            )
            response.raise_for_status()
            payload = response.json()
    except (httpx.HTTPError, ValueError) as exc:
        raise CatalogUnavailable("Catalog request failed") from exc

    if not isinstance(payload, list) or any(not isinstance(item, dict) for item in payload):
        raise CatalogUnavailable("Catalog returned an invalid response")
    return payload
