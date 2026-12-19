# Python backend foundation

This directory contains the first isolated FastAPI service for RAHIMZAI GLOBAL SHOPPING.

## Run locally

From this directory:

```bash
python -m venv .venv
source .venv/bin/activate  # Windows: .venv\\Scripts\\activate
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Health check: `http://127.0.0.1:8000/api/v1/health`  
API documentation: `http://127.0.0.1:8000/api/docs`

## Scope and safety

- This is an API process health check only; it does not claim that PostgreSQL or Supabase is reachable.
- No database credentials, service-role keys, payment secrets, or production configuration are included.
- No marketplace writes or order operations are exposed yet.\n- A small authorization helper accepts only already-verified JWT claims and reads the admin role from server-managed `app_metadata`; it deliberately ignores user-editable `user_metadata`.\n- The helper does not verify JWT signatures itself and is not wired to an API route yet. A cryptographic Supabase JWT verifier must run before it is used.
- Do not deploy or connect this service to production until authentication verification, authorization, environment configuration, rate limiting, logging, and integration tests are implemented.

The existing live website and Supabase flows remain the current application. Future API routes must be introduced incrementally and must not trust client-supplied roles or prices.
