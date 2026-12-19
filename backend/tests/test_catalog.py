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



def test_catalog_route_returns_public_items(monkeypatch) -> None:
    from fastapi.testclient import TestClient
    from app import main

    async def fake_products(limit: int):
        assert limit == 7
        return [{"id": "product-1", "name": "Sample", "price": 10, "currency": "USD"}]

    monkeypatch.setattr(main, "fetch_public_products", fake_products)
    response = TestClient(main.app).get("/api/v1/catalog/products?limit=7")
    assert response.status_code == 200
    assert response.json() == {
        "items": [{"id": "product-1", "name": "Sample", "price": 10, "currency": "USD"}],
        "count": 1,
    }


def test_catalog_route_caps_invalid_limit(monkeypatch) -> None:
    from fastapi.testclient import TestClient
    from app import main

    response = TestClient(main.app).get("/api/v1/catalog/products?limit=500")
    assert response.status_code == 422
