# Website static checks

This repository uses a lightweight GitHub Actions workflow to catch two classes of regressions before website changes are considered for release:

1. JavaScript syntax errors in inline scripts in `index.html`.
2. Duplicate HTML element IDs, which can cause forms, dialogs, and account controls to target the wrong element.

## Scope and limitations

- These checks do not execute browser code and do not prove that Supabase authentication, RLS, checkout, payment, seller approval, order tracking, or mobile layouts work.
- They do not connect to production services and do not require secrets.
- A green workflow is a basic quality gate, not a production-readiness approval.
- Production changes, database migrations, and deployments remain separate approval steps.

## Run locally

From the repository root:

```bash
python3 - <<'PY'
from pathlib import Path
import re
source = Path("index.html").read_text(encoding="utf-8")
scripts = re.findall(r"<script\\b(?![^>]*\\bsrc=)[^>]*>(.*?)</script\\s*>", source, re.I | re.S)
for index, script in enumerate(scripts, 1):
    Path(f"/tmp/inline-{index}.js").write_text(script, encoding="utf-8")
print(f"Extracted {len(scripts)} inline script block(s)")
PY
for file in /tmp/inline-*.js; do node --check "$file"; done
```

The workflow also checks duplicate IDs using Python's standard-library HTML parser.
