#!/bin/sh
# Runs tests/tree.html in headless Chrome against the local preview server.
# Usage: tests/run.sh [base_url]   (default http://localhost:8791)
BASE="${1:-http://localhost:8791}"
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
OUT=$("$CHROME" --headless=new --disable-gpu --force-prefers-reduced-motion --no-first-run --user-data-dir="$(mktemp -d)" \
  --virtual-time-budget=30000 --dump-dom "$BASE/tests/tree.html" 2>/dev/null \
  | sed -n '/<pre id="out">/,/<\/pre>/p' | sed -e 's/<[^>]*>//g')
echo "$OUT"
echo "$OUT" | grep -q "DONE [0-9]* passed, 0 failed" || exit 1
