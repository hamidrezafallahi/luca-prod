#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
script=scripts/provision-customer-mcp.sh
sha=0123456789abcdef0123456789abcdef01234567
bash -n "$script"
bash "$script" --validate customer-client-fixture https://example.com/oauth/callback "$sha"
reject() {
  if bash "$script" --validate "$1" "$2" "$3" >/dev/null 2>&1; then
    echo "Unexpected acceptance of invalid fixture" >&2
    exit 1
  fi
}
reject studio_mcp https://example.com/oauth/callback "$sha"
reject customer-client-fixture http://example.com/oauth/callback "$sha"
reject customer-client-fixture https://localhost/oauth/callback "$sha"
reject customer-client-fixture 'https://example.com/oauth/callback?x=1' "$sha"
reject customer-client-fixture 'https://example.com/oauth/callback#fragment' "$sha"
reject customer-client-fixture 'https://user@example.com/oauth/callback' "$sha"
reject customer-client-fixture https://example.com/oauth/callback latest
# --validate cannot invoke Docker; place a failing marker executable on PATH.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '#!/bin/sh\ntouch "$DOCKER_CALLED"\nexit 99\n' > "$tmp/docker"
chmod +x "$tmp/docker"
export DOCKER_CALLED="$tmp/called"
PATH="$tmp:$PATH" bash "$script" --validate customer-client-fixture https://example.com/oauth/callback "$sha"
test ! -e "$DOCKER_CALLED"
echo "Customer provisioning offline input validation passed."
