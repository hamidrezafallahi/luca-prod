#!/usr/bin/env bash
# Operator-only first customer OAuth registration. No activation or secret generation.
set -euo pipefail
set +x
export LC_ALL=C

die() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }
usage() {
  printf '%s\n' 'Usage: bash scripts/provision-customer-mcp.sh --validate|--create CLIENT_ID HTTPS_CALLBACK APPROVED_BACKEND_SHA' \
    'First pilot only: customer.profile.read. --validate is offline; --create writes one client to the identity store.'
}

if [[ $# == 1 && $1 == --help ]]; then usage; exit 0; fi
[[ $# == 4 ]] || { usage >&2; exit 2; }
mode=$1
client=$2
callback=$3
approved_sha=$4
[[ $mode == --validate || $mode == --create ]] || die 'Unknown operation.'
[[ $client =~ ^customer-client-[a-z0-9._-]{1,48}$ ]] || die 'Invalid dedicated customer client ID.'
[[ $approved_sha =~ ^[0-9a-f]{40}$ ]] || die 'An approved immutable backend commit SHA is required.'
# Conservative preflight only. CustomerOAuth.CreateDescriptor performs exact URI validation.
[[ ${#callback} -le 500 && $callback =~ ^https://[a-z0-9.-]+\.[a-z]{2,}(:[0-9]{1,5})?/[^[:space:]]*$ ]] || die 'An exact HTTPS callback on a DNS hostname is required.'
[[ $callback != *\?* && $callback != *\#* && $callback != *@* && $callback != *\\* ]] || die 'Callback must not contain query, fragment, userinfo or backslash.'
if [[ $mode == --validate ]]; then
  printf '%s\n' 'CUSTOMER_PROVISION_INPUTS_VALID (offline; no client registered)'
  exit 0
fi

cd "$(dirname "$0")/.."
for envfile in .env .env.mcp; do
  [[ -f $envfile ]] || die "Required operator file missing: $envfile"
  # Do not silently combine array entries or persisted provisioning options.
  if grep -Eiq '^[[:space:]]*(export[[:space:]]+)?(CustomerOAuth(__|:)Provision(__|:)|luca-customer-client[[:space:]]*=)' "$envfile"; then
    die "Remove existing provisioning inputs from $envfile before using the one-shot tool."
  fi
done
compose=(docker compose -p shop -f docker-compose.prod.yml)
"${compose[@]}" config --quiet || die 'Compose validation failed.'
running_ref=$(docker inspect --format '{{.Config.Image}}' shop-backend-prod)
running_id=$(docker inspect --format '{{.Image}}' shop-backend-prod)
[[ $running_ref == *":$approved_sha" ]] || die 'Running backend tag is not the approved SHA.'
[[ $(docker inspect --format '{{.State.Health.Status}}' shop-backend-prod) == healthy ]] || die 'Backend is not healthy.'
[[ $(docker inspect --format '{{.State.Health.Status}}' shop-postgres-prod) == healthy ]] || die 'PostgreSQL is not healthy.'
[[ $(docker exec shop-backend-prod printenv AgentInterface__CustomerEnabled) == false ]] || die 'Customer MCP must remain explicitly disabled in the running backend.'
[[ $(docker exec shop-backend-prod printenv ServiceIdentity__Enabled) == true ]] || die 'Existing service identity is not enabled.'
[[ $(docker exec shop-backend-prod printenv ServiceIdentity__Issuer) == https://lucaloupe.ir/api/service-identity/ ]] || die 'Unexpected running OAuth issuer.'
[[ $("${compose[@]}" config --images backend) == "$running_ref" ]] || die 'Compose backend image differs from the running backend.'
[[ $(docker image inspect --format '{{.Id}}' "$running_ref") == "$running_id" ]] || die 'Local image tag does not resolve to the running image.'

# Use the existing exec-form entrypoint. CLI configuration overrides apply only
# to this container. In particular, do not export a hyphenated environment key
# through a shell, persist a client marker, expose ports, or start dependencies.
# The reviewed API exits before shop database initialization or web serving.
"${compose[@]}" run --rm --no-deps --pull never backend \
  --luca-customer-client=create \
  --AgentInterface:CustomerEnabled=true \
  --CustomerOAuth:ConsentOrigin=https://lucaloupe.ir/ \
  "--CustomerOAuth:Clients:$client=true" \
  "--CustomerOAuth:Provision:ClientId=$client" \
  "--CustomerOAuth:Provision:RedirectUri=$callback" \
  --CustomerOAuth:Provision:Scopes:0=customer.profile.read
printf '%s\n' 'CUSTOMER_CLIENT_PROVISIONED (customer MCP remains disabled in the running backend)'
