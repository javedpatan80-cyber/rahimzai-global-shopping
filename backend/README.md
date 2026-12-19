# Python API foundation

This FastAPI service is an incremental backend foundation for RAHIMZAI GLOBAL SHOPPING. It is not deployed.

## Run locally

```bash
python -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
export SUPABASE_URL="https://YOUR_PROJECT_REF.supabase.co"
export SUPABASE_PUBLISHABLE_KEY="YOUR_PUBLIC_PUBLISHABLE_KEY"
uvicorn app.main:app --reload
```

On Windows PowerShell:
```powershell
$env:SUPABASE_URL = "https://YOUR_PROJECT_REF.supabase.co"
$env:SUPABASE_PUBLISHABLE_KEY = "YOUR_PUBLIC_PUBLISHABLE_KEY"
```

## Routes

- `GET /api/v1/health`: process health only; not database readiness.
- `GET /api/v1/catalog/products?limit=20`: read-only active product list, filtered to active stores by Supabase RLS; limit is 1–50.
- `GET /api/v1/me`: requires a verified Supabase Auth access token.
- `GET /api/v1/admin/me`: requires server-managed `app_metadata.role = "admin"`.
- OpenAPI docs: `/api/docs`.

## Security

The API verifies Supabase access-token signatures using the project's Auth JWKS endpoint and checks issuer, `authenticated` audience, expiry, issued-at, subject, and role. Only ES256 and RS256 asymmetric signing algorithms are accepted. Legacy HS256 tokens are intentionally rejected.

The catalog client uses only the public anon/publishable key and never uses the service-role key. Database grants and RLS remain the access boundary; the query requests only public product/store fields and only active products in active stores. The API validates its HTTPS project URL, uses a bounded timeout, caps page size, and returns a generic 503 if the upstream catalog is unavailable.

Set configuration only in the backend environment. Never commit signing secrets, the service-role key, or user tokens. Verification errors return a generic 401 and do not echo token contents.

The admin route trusts only `app_metadata`, assigned through a trusted server-side/admin process. It never trusts user-editable `user_metadata`. This API does not create or grant admin roles.

## Current scope and limitations

- The API is not deployed and does not perform production writes.
- Catalog read is the first read-only Supabase integration; checkout, seller onboarding, order management, payments, and admin data routes are not implemented here.
- Health does not prove Supabase connectivity.
- Run tests with `python -m pytest -q`.
