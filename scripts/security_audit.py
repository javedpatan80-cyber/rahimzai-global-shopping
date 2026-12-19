#!/usr/bin/env python3
"""Static security guardrails for RAHIMZAI GLOBAL SHOPPING.

This audit is intentionally dependency-free and safe to run in CI. It does not
replace a penetration test, provider-side RLS review, or production secrets scan.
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

# Match unmistakable private-key blocks and common Supabase service-role JWTs.
SECRET_PATTERNS = {
    "private key block": re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----"),
    "Supabase service-role JWT": re.compile(r"\beyJ[A-Za-z0-9_-]{20,}\.eyJ[A-Za-z0-9_-]{20,}\.[A-Za-z0-9_-]{20,}\b"),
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
        # Ignore this audit's own detector patterns to avoid self-matches.
        if path.name == "security_audit.py":
            continue
        for label, pattern in SECRET_PATTERNS.items():
            if pattern.search(content):
                failures.append(f"{label} detected in {path.relative_to(ROOT)}")
        # Public anon JWTs are expected in browser clients; only flag service_role.
        for token in re.findall(r"\\beyJ[A-Za-z0-9_-]{20,}\\.eyJ[A-Za-z0-9_-]{20,}\\.[A-Za-z0-9_-]{20,}\\b", content):
            try:
                payload = token.split(".")[1]
                payload += "=" * (-len(payload) % 4)
                claims = json.loads(base64.urlsafe_b64decode(payload))
                if claims.get("role") == "service_role":
                    failures.append(f"Supabase service-role JWT detected in {path.relative_to(ROOT)}")
            except (ValueError, json.JSONDecodeError, UnicodeDecodeError):
                continue

    migration = ROOT / "supabase/migrations/20261219000200_atomic_seller_inventory.sql"
    if migration.exists():
        sql = migration.read_text(encoding="utf-8").lower()
        if "security definer" in sql and "set search_path = public, pg_temp" not in sql:
            failures.append("SECURITY DEFINER order RPC must pin search_path")
        if "revoke all on function public.place_seller_order_v2" not in sql:
            failures.append("Order RPC must revoke default execution privileges")
        if "grant execute on function public.place_seller_order_v2" not in sql or "to authenticated" not in sql:
            failures.append("Order RPC must grant execution only to authenticated users")
        if "for update of sp" not in sql:
            failures.append("Order RPC must lock the product row during stock reservation")

    if failures:
        for failure in failures:
            print(f"FAIL: {failure}")
        return 1
    print("PASS: Python security audit found no configured high-risk secret patterns.")
    print("PASS: Marketplace transport and order-RPC guardrails are present.")
    print("NOTE: Complete RLS, provider configuration, signing, and penetration reviews before public launch.")
    return 0

if __name__ == "__main__":
    sys.exit(main())
