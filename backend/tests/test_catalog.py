import asyncio
from urllib.parse import parse_qs, urlsplit

import httpx
import pytest

from app import catalog
from app.catalog import CatalogUnavailable


def test_catalog_requires_https_and_public_key(monkeypatch) -> None:
    monkeypatch.setenv("SUPABASE_URL", "http://example.supabase.co")
    monkeypatch.setenv("SUPABASE_PUBLISHABLE_KEY", "public-test-key")
    with pytest.raises(CatalogUnavailable):
        asyncio.run(catalog.fetch_public_products())


def test_catalog_requires_publishable_key(monkeypatch) -> None:
    monkeypatch.setenv("SUPABASE_URL", "https://example.supabase.co")
    monkeypatch.delenv("SUPABASE_PUBLISHABLE_KEY", raising=False)
    with pytest.raises(CatalogUnavailable):
        asyncio.run(catalog.fetch_public_products())


@pytest.mark.parametrize(
    "url",
    [
        "https://user:password@example.supabase.co",
        "https://example.supabase.co/path",
        "https://example.supabase.co?query=1",
        "https://example.supabase.co#fragment",
        "not-a-url",
    ],
)
def test_catalog_rejects_unsafe_project_urls(monkeypatch, url: str) -> None:
    monkeypatch.setenv("SUPABASE_URL", url)
    monkeypatch.setenv("SUPABASE_PUBLISHABLE_KEY", "public-test-key")
    with pytest.raises(CatalogUnavailable):
        asyncio.run(catalog.fetch_public_products())


def test_catalog_requests_only_active_public_fields_and_caps_limit(monkeypatch) -> None:
    captured = {}

    class FakeResponse:
        def raise_for_status(self):
            return None

        def json(self):
            return [{"id": "p1", "name": "Sample"}]

    class FakeClient:
        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return None

        async def get(self, url, *, params, headers):
            captured.update(url=url, params=params, headers=headers)
            return FakeResponse()

    def fake_client(**kwargs):
        captured["timeout"] = kwargs["timeout"]
        return FakeClient()

    monkeypatch.setenv("SUPABASE_URL", "https://example.supabase.co")
    monkeypatch.setenv("SUPABASE_PUBLISHABLE_KEY", "publishable-test-key")
    monkeypatch.setattr(catalog.httpx, "AsyncClient", fake_client)

    result = asyncio.run(catalog.fetch_public_products(limit=500))

    assert result == [{"id": "p1", "name": "Sample"}]
    assert captured["url"] == "https://example.supabase.co/rest/v1/seller_products"
    assert dict(captured["params"])["is_active"] == "eq.true"
    assert dict(captured["params"])["seller_stores.is_active"] == "eq.true"
    assert dict(captured["params"])["limit"] == "50"
    assert "service_role" not in captured["headers"]["apikey"]
    assert captured["headers"]["apikey"] == "publishable-test-key"
    assert captured["timeout"].connect == 3.0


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

    monkeypatch.setenv("SUPABASE_URL", "https://example.supabase.co")
    monkeypatch.setenv("SUPABASE_PUBLISHABLE_KEY", "public-test-key")
    monkeypatch.setattr(catalog.httpx, "AsyncClient", lambda **kwargs: FakeClient())
    with pytest.raises(CatalogUnavailable):
        asyncio.run(catalog.fetch_public_products())


def test_catalog_maps_upstream_http_errors_to_generic_error(monkeypatch) -> None:
    class FakeClient:
        async def __aenter__(self):
            return self

        async def __aexit__(self, *args):
            return None

        async def get(self, *args, **kwargs):
            request = httpx.Request("GET", "https://example.supabase.co/rest/v1/seller_products")
            response = httpx.Response(403, request=request)
            raise httpx.HTTPStatusError("sensitive upstream detail", request=request, response=response)

    monkeypatch.setenv("SUPABASE_URL", "https://example.supabase.co")
    monkeypatch.setenv("SUPABASE_PUBLISHABLE_KEY", "public-test-key")
    monkeypatch.setattr(catalog.httpx, "AsyncClient", lambda **kwargs: FakeClient())

    with pytest.raises(CatalogUnavailable) as error:
        asyncio.run(catalog.fetch_public_products())
    assert str(error.value) == "Catalog request failed"
    assert "sensitive" not in str(error.value)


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
