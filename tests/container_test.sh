#!/usr/bin/env bash
# Clean-machine test in a throwaway Ubuntu 24.04 container, public-only mode, no GUI.
# Installs the given modules (default: base shell nvim toolchains) twice (the second run must
# change nothing), then runs `setup verify`. Needs docker (with sudo if not in the group).
# Usage: tests/container_test.sh [module...]
set -euo pipefail
cd "$(dirname "$0")/.."
mods=("$@"); [ ${#mods[@]} -gt 0 ] || mods=(base shell nvim toolchains)
docker=(docker); docker info >/dev/null 2>&1 || docker=(sudo -n docker)
name=setup-test-$$
trap '"${docker[@]}" rm -f "$name" >/dev/null 2>&1 || true' EXIT

"${docker[@]}" run -d --name "$name" --hostname setup-test ubuntu:24.04 sleep infinity >/dev/null
# The human's part on a fresh machine: a user who can sudo (bootstrap's first password prompt).
"${docker[@]}" exec "$name" bash -c '
  set -e
  apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq sudo git curl ca-certificates python3 locales >/dev/null
  useradd -m -s /bin/bash tester
  echo "tester ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/tester
'
tar --exclude=.git -cf - . | "${docker[@]}" exec -i "$name" bash -c \
  'mkdir -p /home/tester/setting && tar -xf - -C /home/tester/setting && chown -R tester: /home/tester/setting'  # privacy-scan: allow (container user)

run_in() { "${docker[@]}" exec -u tester -w /home/tester/setting -e HOME=/home/tester "$name" "$@"; }  # privacy-scan: allow (container user)
echo "== install #1: ${mods[*]}"
rc1=0; run_in ./setup install "${mods[@]}" || rc1=$?
echo "== install #2 (must be all '=')"
second=$(run_in ./setup install "${mods[@]}" 2>&1) || true
printf '%s\n' "$second" | tail -n 5
changed=$(printf '%s\n' "$second" | grep -c '^  +  ' || true)
echo "== verify"
rcv=0; run_in ./setup verify "${mods[@]}" || rcv=$?
echo "== result: install#1 exit $rc1, install#2 changed lines $changed, verify exit $rcv"
[ "$rc1" = 0 ] && [ "$changed" = 0 ] && [ "$rcv" = 0 ]
