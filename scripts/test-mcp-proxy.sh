#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
image="$(awk '/image: nginx:/ {print $2; exit}' docker-compose.prod.yml)"
test -n "$image"
tmp="$(mktemp -d)"
net="luca-mcp-ci-$$"
cleanup() {
  docker rm -f "$net-proxy" "$net-backend" "$net-frontend" >/dev/null 2>&1 || true
  docker network rm "$net" >/dev/null 2>&1 || true
  rm -rf "$tmp"
  rm -f .env
}
test ! -e .env
trap cleanup EXIT
cat > .env <<'EOF'
DOMAIN_NAME=shop.example.test
SERVER_IP=127.0.0.1
CERTBOT_EMAIL=ci@example.test
BACKEND_IMAGE_TAG=ci-only
FRONTEND_IMAGE_TAG=ci-only
EOF
docker compose -p luca-mcp-ci -f docker-compose.prod.yml config --quiet
openssl req -x509 -nodes -newkey rsa:2048 -days 1 -subj /CN=shop.example.test \
  -addext subjectAltName=DNS:shop.example.test -keyout "$tmp/privkey.pem" -out "$tmp/fullchain.pem" >/dev/null 2>&1
cp "$tmp/fullchain.pem" "$tmp/chain.pem"
cat > "$tmp/backend.conf" <<'EOF'
events {}
http {
  server {
    listen 8080;
    location / {
      return 200 "backend:$request_uri|$http_authorization|$http_origin|$http_x_forwarded_proto";
    }
  }
}
EOF
cat > "$tmp/frontend.conf" <<'EOF'
events {}
http {
  server {
    listen 3000;
    location / { return 200 "frontend:$request_uri"; }
  }
}
EOF
mkdir "$tmp/proxy-logs"
touch "$tmp/proxy-logs/access.log"
docker network create "$net" >/dev/null
docker run -d --name "$net-backend" --network "$net" --network-alias backend \
  -v "$tmp/backend.conf:/etc/nginx/nginx.conf:ro" "$image" >/dev/null
docker run -d --name "$net-frontend" --network "$net" --network-alias frontend \
  -v "$tmp/frontend.conf:/etc/nginx/nginx.conf:ro" "$image" >/dev/null
docker run -d --name "$net-proxy" --network "$net" -p 127.0.0.1::443 \
  -e DOMAIN_NAME=shop.example.test -e SERVER_IP=127.0.0.1 -e SSL_CERT_DIR=/test-certs \
  -v "$PWD/docker/nginx/nginx.conf:/etc/nginx/nginx.conf:ro" \
  -v "$PWD/docker/nginx/conf.d/production.conf:/etc/nginx/templates/default.conf.template:ro" \
  -v "$PWD/nginx_configs/ssl-dhparams.pem:/etc/nginx/ssl-dhparams.pem:ro" \
  -v "$tmp:/test-certs:ro" \
  -v "$tmp/proxy-logs:/var/log/nginx" "$image" >/dev/null
port="$(docker port "$net-proxy" 443/tcp | cut -d: -f2)"
req() {
  curl -sS --cacert "$tmp/fullchain.pem" --connect-to "shop.example.test:443:127.0.0.1:$port" "$@"
}
for _ in $(seq 1 20); do
  if req https://shop.example.test/fa >/dev/null 2>&1; then break; fi
  sleep 1
done
docker exec "$net-proxy" nginx -t
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }
echo "Checking MCP and OAuth upstream routing..."
for path in /mcp /mcp/service /mcp/customer \
  /.well-known/oauth-protected-resource/mcp/service \
  /.well-known/oauth-protected-resource/mcp/customer \
  /.well-known/oauth-authorization-server/api/service-identity/ \
  /api/service-identity/.well-known/openid-configuration \
  /api/service-identity/jwks /api/service-identity/token /api/service-identity/authorize; do
  test "$(req -f "https://shop.example.test$path")" = "backend:$path|||https" || fail "backend route $path"
done
test "$(req -f -X POST -H 'Authorization: Bearer synthetic-ci' -H 'Origin: https://shop.example.test' https://shop.example.test/mcp/service)" = "backend:/mcp/service|Bearer synthetic-ci|https://shop.example.test|https" || fail "MCP forwarded headers"
for path in /.env /.git/config /.well-known/unregistered /api/.env; do
  test "$(req -o /dev/null -w '%{http_code}' "https://shop.example.test$path")" = 403 || fail "dot-file denial $path"
done
test "$(req -f https://shop.example.test/fa)" = "frontend:/fa" || fail "storefront route"
test "$(req -f https://shop.example.test/api/ordinary)" = "backend:/api/ordinary|||https" || fail "ordinary API route"
echo "Existing routes passed; checking synthetic OAuth query and Referer..."
# Synthetic values only. Verify edge routing still preserves the query for
# the application while the access log omits both query and Referer.
marker="synthetic-consent-query-only"
refmarker="synthetic-consent-referer-only"
test "$(req -f -H "Referer: https://shop.example.test/?state=$refmarker" "https://shop.example.test/auth/agent-consent?state=$marker")" = "frontend:/auth/agent-consent?state=$marker" || fail "consent query forwarding"
test "$(req -f -H "Referer: https://shop.example.test/?state=$refmarker" "https://shop.example.test/api/service-identity/authorize?state=$marker")" = "backend:/api/service-identity/authorize?state=$marker|||https" || fail "authorization query forwarding"
# The official container normally points access.log to stdout. Docker's log
# driver can lag behind a completed HTTP request. Read a dedicated disposable
# file after graceful shutdown, which also flushes the inherited main buffer.
docker exec "$net-proxy" nginx -s quit || fail "graceful proxy shutdown"
test "$(timeout 20s docker wait "$net-proxy")" = 0 || fail "proxy exit status"
proxylog="$(cat "$tmp/proxy-logs/access.log")" || fail "read isolated access log"
grep -Eq '"GET /auth/agent-consent HTTP/[0-9.]+" 200 ' <<< "$proxylog" || fail "consent access-log entry missing"
grep -Eq '"GET /api/service-identity/authorize HTTP/[0-9.]+" 200 ' <<< "$proxylog" || fail "authorization access-log entry missing"
if grep -Fq "$marker" <<< "$proxylog" || grep -Fq "$refmarker" <<< "$proxylog"; then
  echo "Sensitive synthetic OAuth access-log marker leaked" >&2
  exit 1
fi
echo "MCP proxy routing, forwarded headers, OAuth access-log minimization, dot-file denial and existing routes passed."
