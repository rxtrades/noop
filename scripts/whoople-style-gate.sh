#!/usr/bin/env bash
# Whoople iOS restyle hygiene: fails on legacy chrome outside non-Whoople else branches.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

WHOOP_IOS="$ROOT/Strand/WhoopIOS"

fail=0

echo "== Whoople style gate =="

python3 - "$WHOOP_IOS" <<'PY' || fail=1
import re
import sys
from pathlib import Path

whoop_ios = Path(sys.argv[1])
# Legacy-only shells (never shown when Whoople home is the product surface).
EXEMPT = {
    "WhoopHomeView.swift",
    "WhoopIOSDesign.swift",
    "WhoopFloatingTabBar.swift",
    "WhoopPlusMenuSheet.swift",  # classic quick menu when !whoopHomeEnabled
}

PATTERNS = (
    (r"\.whoopPageBackground\s*\(\s*\)", "whoopPageBackground"),
    (r"\.ultraThinMaterial", "ultraThinMaterial"),
)

def in_whoople_else(lines: list[str], idx: int) -> bool:
    """True when line idx sits inside a `} else {` block tied to `if whoopleRestyleActive`."""
    depth = 0
    else_depth = None
    saw_whoople_if = False
    for i, line in enumerate(lines[: idx + 1]):
        if re.search(r"\bif\s+whoopleRestyleActive\b", line):
            saw_whoople_if = True
        # Track brace depth (rough but enough for our view bodies).
        depth += line.count("{") - line.count("}")
        if saw_whoople_if and re.search(r"}\s*else\s*\{", line):
            else_depth = depth
    if not saw_whoople_if or else_depth is None:
        return False
    return depth >= else_depth


errors: list[str] = []
for path in sorted(whoop_ios.rglob("*.swift")):
    if path.name in EXEMPT:
        continue
    text = path.read_text(encoding="utf-8")
    lines = text.splitlines()
    for i, line in enumerate(lines):
        if line.strip().startswith("//"):
            continue
        for regex, label in PATTERNS:
            if not re.search(regex, line):
                continue
            if not in_whoople_else(lines, i):
                errors.append(f"{path.relative_to(whoop_ios.parent)}:{i + 1}: {label} not in whoopleRestyleActive else branch")

if errors:
    print("FAIL legacy chrome outside non-Whoople else branches:")
    for e in errors:
        print(e)
    sys.exit(1)
PY

# Em dash in WhoopIOS UI strings (reachable Whoop surfaces).
while IFS= read -r f; do
  if rg -n $'[\xE2\x80\x94]' "$f" | rg -v '^\s*//' | rg '"[^"]*[\xE2\x80\x94]' >/dev/null 2>&1; then
    echo "FAIL em dash in string literal: $f"
    rg -n $'[\xE2\x80\x94]' "$f" | rg -v '^\s*//' | rg '"[^"]*[\xE2\x80\x94]' || true
    fail=1
  fi
done < <(find "$WHOOP_IOS" -name '*.swift' ! -name 'WhoopHomeView.swift')

if [[ "$fail" -ne 0 ]]; then
  echo "Whoople style gate: FAILED"
  exit 1
fi

echo "Whoople style gate: OK"
exit 0