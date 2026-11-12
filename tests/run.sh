#!/usr/bin/env bash
# Run every repo test: the setup CLI unit tests, then shellcheck over all shell scripts.
# Usage: tests/run.sh            (from anywhere)
set -euo pipefail
cd "$(dirname "$0")/.."
rc=0
echo "== unit tests"
python3 -m unittest discover -s tests -p 'test_*.py' || rc=1
echo "== shellcheck"
mapfile -t scripts < <(
  { git ls-files -co --exclude-standard -- '*.sh' 'bootstrap.sh' 2>/dev/null || find . -name '*.sh'; } \
    | sort -u
)
if command -v shellcheck >/dev/null; then sc=(shellcheck)
elif command -v uvx >/dev/null; then sc=(uvx --quiet --from shellcheck-py shellcheck)
else echo "shellcheck unavailable (install shellcheck, or uv for uvx)"; exit 1; fi
"${sc[@]}" -x -S warning -e SC1091 "${scripts[@]}" && echo "shellcheck: ${#scripts[@]} scripts clean" || rc=1
echo "== privacy scan"
tests/privacy_scan.sh || rc=1
exit $rc
