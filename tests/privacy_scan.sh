#!/usr/bin/env bash
# Fail if a file in this public repo looks private: IPv4 addresses, email addresses, UUIDs,
# private keys, token prefixes, absolute home paths, plus every pattern listed (one extended
# regex per line) in $SETUP_PRIVATE/privacy-patterns.txt (host names, accounts, projects).
# Usage: tests/privacy_scan.sh   (scans tracked + untracked, non-ignored files)
set -euo pipefail
cd "$(dirname "$0")/.."
priv=${SETUP_PRIVATE:-$HOME/setting-private}

patterns=(
  '([0-9]{1,3}\.){3}[0-9]{1,3}'                                     # IPv4
  '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}'                  # email
  '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'  # UUID
  'BEGIN [A-Z ]*PRIVATE KEY'
  '(ghp|gho|ghu|ghs|github_pat)_[A-Za-z0-9_]{20,}'
  'sk-[A-Za-z0-9_-]{20,}'
  '/home/[a-z_][a-z0-9_-]*'
)
if [ -f "$priv/privacy-patterns.txt" ]; then
  while IFS= read -r l; do
    [ -n "$l" ] && [ "${l#\#}" = "$l" ] && patterns+=("$l")
  done < "$priv/privacy-patterns.txt"
fi
# allowed: lines carrying this marker (e.g. a documented example address)
allow='privacy-scan: allow'

mapfile -t files < <(git ls-files -co --exclude-standard | grep -v -E '^tests/privacy_scan\.sh$')
hits=0
for f in "${files[@]}"; do
  [ -f "$f" ] || continue
  grep -Iq . "$f" 2>/dev/null || continue   # skip binary files
  for p in "${patterns[@]}"; do
    while IFS= read -r m; do
      case "$m" in *"$allow"*) continue ;; esac
      printf 'PRIVATE? %s: %s\n' "$f" "$m"
      hits=$((hits + 1))
    done < <(grep -n -E -- "$p" "$f" 2>/dev/null || true)
  done
done
if [ "$hits" -gt 0 ]; then echo "privacy scan: $hits suspicious line(s)"; exit 1; fi
echo "privacy scan: ${#files[@]} files clean (${#patterns[@]} patterns)"
