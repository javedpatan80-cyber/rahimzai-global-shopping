"""Minimal API foundation; marketplace operations are added in later phases."""
from fastapi import FastAPI

app = FastAPI(
    title="RAHIMZAI GLOBAL SHOPPING API",
    version="0.1.0",
    description="Backend foundation for the RAHIMZAI GLOBAL SHOPPING marketplace.",
    docs_url="/api/docs",
    redoc_url=None,
    openapi_url="/api/openapi.json",
)


@app.get("/api/v1/health", tags=["operations"])
def health_check() -> dict[str, str]:
    """Report that the API process is responding; this is not a DB readiness check."""
    return {"status": "ok", "service": "rahimzai-global-shopping-api", "version": app.version}
