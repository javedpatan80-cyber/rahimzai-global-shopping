"""API foundation for RAHIMZAI GLOBAL SHOPPING."""
from typing import Any

from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.authorization import is_admin_user
from app.auth import TokenVerificationError, verify_supabase_access_token
from app.catalog import CatalogUnavailable, fetch_public_products

app = FastAPI(
    title="RAHIMZAI GLOBAL SHOPPING API",
    version="0.3.0",
    description="Backend foundation for the RAHIMZAI GLOBAL SHOPPING marketplace.",
    docs_url="/api/docs",
    redoc_url=None,
    openapi_url="/api/openapi.json",
)
bearer_scheme = HTTPBearer(auto_error=False)


def verified_claims(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
) -> dict[str, Any]:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(status_code=401, detail="Authentication required")
    try:
        return verify_supabase_access_token(credentials.credentials)
    except TokenVerificationError:
        raise HTTPException(status_code=401, detail="Invalid or expired access token") from None


@app.get("/api/v1/health", tags=["operations"])
def health_check() -> dict[str, str]:
    """Report that the API process is responding; this is not a DB readiness check."""
    return {"status": "ok", "service": "rahimzai-global-shopping-api", "version": app.version}


@app.get("/api/v1/catalog/products", tags=["catalog"])
async def list_public_products(
    limit: int = Query(default=20, ge=1, le=50),
) -> dict[str, Any]:
    """Read active products from active stores through public Supabase RLS policies."""
    try:
        products = await fetch_public_products(limit=limit)
    except CatalogUnavailable:
        raise HTTPException(status_code=503, detail="Product catalog is temporarily unavailable") from None
    return {"items": products, "count": len(products)}


@app.get("/api/v1/me", tags=["authentication"])
def read_current_user(claims: dict[str, Any] = Depends(verified_claims)) -> dict[str, str]:
    """Return the authenticated user's stable Supabase subject only."""
    return {"user_id": claims["sub"], "role": "authenticated"}


@app.get("/api/v1/admin/me", tags=["administration"])
def read_admin_access(claims: dict[str, Any] = Depends(verified_claims)) -> dict[str, str]:
    """Confirm server-managed administrator role; never trusts user_metadata."""
    if not is_admin_user(claims):
        raise HTTPException(status_code=403, detail="Administrator access required")
    return {"user_id": claims["sub"], "role": "admin"}
