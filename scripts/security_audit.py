#!/usr/bin/env python3
"""Static security guardrails for RAHIMZAI GLOBAL SHOPPING.

This audit is dependency-free and safe to run in CI. It does not replace a
penetration test, provider-side authorization tests, or a production secrets scan.
"""
from __future__ import annotations

import base64
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TEXT_SUFFIXES = {".html", ".js", ".ts", ".tsx", ".json", ".yml", ".yaml", ".sql", ".md", ".toml"}
SKIP_PARTS = {".git", "node_modules", "dist", "build", ".next", ".venv", "__pycache__"}

SECRET_PATTERNS = {
    "private key block": re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    "hard-coded credential assignment": re.compile(
        r"(?i)\b(?:password|passwd|client_secret|service_role_key)\s*[:=]\s*['\"][^'\"]{8,}['\"]"
    ),
}


def files_to_scan():
    for path in ROOT.rglob("*"):
        if not path.is_file() or any(part in SKIP_PARTS for part in path.parts):
            continue
        if path.suffix.lower() in TEXT_SUFFIXES:
            yield path


def main() -> int:
    failures: list[str] = []
    warnings: list[str] = []
    html_path = ROOT / "index.html"
    if not html_path.is_file():
        failures.append("Marketplace entrypoint index.html is missing")
        html = ""
    else:
        html = html_path.read_text(encoding="utf-8")

    if "https://" not in html:
        failures.append("Marketplace entrypoint does not declare an HTTPS service URL")
    if re.search(r"(?i)http://(?!localhost|127\.0\.0\.1)", html):
        failures.append("Non-local HTTP URL found in marketplace entrypoint")

    for path in files_to_scan():
        try:
            content = path.read_text(encoding="utf-8")
        except (UnicodeDecodeError, OSError):
            continue
        if path.name == "security_audit.py":
            continue
        for label, pattern in SECRET_PATTERNS.items():
            if pattern.search(content):
                failures.append(f"{label} detected in {path.relative_to(ROOT)}")
        # Public anon JWTs are expected in browser clients; only flag service_role.
        for token in re.findall(r"\beyJ[A-Za-z0-9_-]{20,}\.eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}\b", content):
            try:
                payload = token.split(".")[1]
                payload += "=" * (-len(payload) % 4)
                claims = json.loads(base64.urlsafe_b64decode(payload))
                if claims.get("role") == "service_role":
                    failures.append(f"Supabase service-role JWT detected in {path.relative_to(ROOT)}")
            except (ValueError, json.JSONDecodeError, UnicodeDecodeError):
                continue

    dashboard = ROOT / "supabase/seller-dashboard.sql"
    if dashboard.exists():
        sql = re.sub(r"\s+", " ", dashboard.read_text(encoding="utf-8").lower())
        checks = {
            "seller products have RLS enabled": "alter table public.seller_products enable row level security" in sql,
            "anonymous product access is read-only": "grant select on public.seller_products to anon, authenticated" in sql,
            "seller product writes require authenticated role": "grant insert, update, delete on public.seller_products to authenticated" in sql,
        }
        for name, passed in checks.items():
            print(("PASS: " if passed else "FAIL: ") + name)
            if not passed:
                failures.append(name)
        if re.search(r"grant\s+(?:all|insert|update|delete)[^;]*\bon\s+public\.seller_products\s+to\s+anon\b", sql):
            failures.append("Anonymous role has seller product write privileges")

    migration = ROOT / "supabase/migrations/20261219000200_atomic_seller_inventory.sql"
    if migration.exists():
        sql = re.sub(r"\s+", " ", migration.read_text(encoding="utf-8").lower())
        checks = {
            "order RPC pins SECURITY DEFINER search_path": "security definer set search_path = public, pg_temp" in sql,
            "order RPC revokes default privileges": "revoke all on function public.place_seller_order_v2" in sql,
            "order RPC grants only authenticated execution": "grant execute on function public.place_seller_order_v2" in sql and "to authenticated" in sql,
            "order RPC locks product row": "for update of sp" in sql,
            "order RPC requires signed-in customer": "if auth.uid() is null" in sql,
        }
        for name, passed in checks.items():
            print(("PASS: " if passed else "FAIL: ") + name)
            if not passed:
                failures.append(name)

    if re.search(r"(?im)^\\s*const\\s+ADMIN_EMAIL\\s*=\\s*['\\\"][^'\\\"]+['\\\"]\\s*;", html):
        warnings.append("Administrator email is hard-coded in the browser; client-side allowlists are not an authorization boundary. Move admin authorization to protected server/database roles.")

    legacy_orders = ROOT / "supabase/seller-orders.sql"
    if legacy_orders.exists():
        sql = re.sub(r"\s+", " ", legacy_orders.read_text(encoding="utf-8").lower())
        if "grant execute on function public.track_seller_order(text,text) to anon,authenticated" in sql:
            warnings.append("Legacy order-tracking RPC is public; add server-side rate limiting and abuse monitoring before broad launch.")
    for path in (ROOT / "supabase").rglob("*.sql") if (ROOT / "supabase").exists() else []:
        sql = path.read_text(encoding="utf-8", errors="ignore").lower()
        if "javedpatan80@gmail.com" in sql:
            warnings.append("Administrator authorization still depends on a hard-coded email in SQL; migrate to protected role membership before launch.")
            break

    if failures:
        for failure in failures:
            print(f"FAIL: {failure}")
        for warning in warnings:
            print(f"WARN: {warning}")
        return 1
    print("PASS: Python security audit found no configured high-risk secret patterns.")
    print("PASS: Marketplace transport, product grants/RLS, and order-RPC guardrails are present.")
    for warning in warnings:
        print(f"WARN: {warning}")
    print("NOTE: Static checks are not a penetration test. Complete provider configuration, role tests, signing, and operational reviews before public launch.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
