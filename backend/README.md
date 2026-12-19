# Python API foundation

This FastAPI service is an incremental backend foundation for RAHIMZAI GLOBAL SHOPPING. It is not deployed and is not yet connected to the production database.

## Run locally

```bash
python -m venv .venv
source .venv/bin/activate
python -m pip install -r requirements.txt
export SUPABASE_URL="https://YOUR_PROJECT_REF.supabase.co"
uvicorn app.main:app --reload
```

On Windows PowerShell, set the environment variable with:
```powershell
$env:SUPABASE_URL = "https://YOUR_PROJECT_REF.supabase.co"
```

- Health: `GET /api/v1/health` (process health only; not database readiness)
- Current user: `GET /api/v1/me` (requires a Supabase Auth access token)
- Admin guard: `GET /api/v1/admin/me` (requires server-managed `app_metadata.role = "admin"`)
- OpenAPI docs: `/api/docs`

## Authentication and security

The API verifies Supabase access-token signatures using the project's Auth JWKS endpoint and checks issuer, `authenticated` audience, expiry, issued-at, subject, and role. Only ES256 and RS256 asymmetric signing algorithms are accepted. If a project still signs user access tokens with a legacy HS256 secret, this verifier intentionally rejects them; configure an asymmetric signing key before enabling these endpoints, or implement a separately reviewed legacy-key path that never exposes the signing secret.

Set `SUPABASE_URL` only in the backend environment. Never commit signing secrets, the service-role key, or user tokens. Verification errors return a generic 401 and do not echo token contents.

The admin route trusts only `app_metadata`, which must be assigned through a trusted server-side/admin process. It never trusts user-editable `user_metadata`. This API does not create or grant admin roles.

## Current scope and limitations

- No database connection, checkout, seller onboarding, order management, or production writes.
- Admin endpoint currently demonstrates authorization only; it does not expose privileged data.
- The health endpoint does not prove Supabase connectivity.
- Run tests with `python -m pytest -q`.
