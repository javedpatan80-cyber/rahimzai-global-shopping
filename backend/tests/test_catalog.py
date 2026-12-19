import asyncio

from app import catalog
from app.catalog import CatalogUnavailable


def test_catalog_requires_https_and_public_key(monkeypatch) -> None:
    monkeypatch.setenv("SUPABASE_URL", "http://example.supabase.co")
    monkeypatch.setenv("SUPABASE_PUBLISHABLE_KEY", "public-test-key")
    try:
        asyncio.run(catalog.fetch_public_products())
    except CatalogUnavailable:
        pass
    else:
        raise AssertionError("Non-HTTPS Supabase URL must fail closed")


def test_catalog_requires_publishable_key(monkeypatch) -> None:
    monkeypatch.setenv("SUPABASE_URL", "https://example.supabase.co")
    monkeypatch.delenv("SUPABASE_PUBLISHABLE_KEY", raising=False)
    try:
        asyncio.run(catalog.fetch_public_products())
    except CatalogUnavailable:
        pass
    else:
        raise AssertionError("Missing public key must fail closed")


def test_catalog_rejects_invalid_payload(monkeypatch) -> None:
    class FakeResponse:
        def raise_for_status(self):
            return None

        def json(self):
            return {"unexpected": "object"}

    class FakeClient:
        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return None

        async def get(self, *args, **kwargs):
            return FakeResponse()

    class FakeHTTPX:
        class Timeout:
            def __init__(self, *args, **kwargs):
                pass

        def AsyncClient(self, **kwargs):
            return FakeClient()

    monkeypatch.setenv("SUPABASE_URL", "https://example.supabase.co")
    monkeypatch.setenv("SUPABASE_PUBLISHABLE_KEY", "public-test-key")
    monkeypatch.setattr(catalog, "httpx", FakeHTTPX())
    try:
        asyncio.run(catalog.fetch_public_products())
    except CatalogUnavailable:
        pass
    else:
        raise AssertionError("Non-list catalog response must be rejected")
