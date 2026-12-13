# Luca MCP — server migration, disaster recovery and fresh bootstrap

Operational runbook for Luca Production. Read [PROD-01](LUC-MCP-PROD-01.md) and [application operations](https://github.com/hamidrezafallahi/luca-dev/blob/43a4426de65e7af8c0730318c329ff1a38f15cee/.docs/LUC-MCP-OPERATIONS.md) together with this guide.

## 1. Baseline and authority (2026-12-13)

- Application reference candidate: 0dc5e84db4134216e356b795d4a941e95d485611. Deployed master merge and backend/frontend image tag: 43a4426de65e7af8c0730318c329ff1a38f15cee. [App deployment](https://github.com/hamidrezafallahi/luca-dev/actions/runs/49071203861) successful.
- Infrastructure PR #1 merged at 3bcf5f2ae6d120b0cc423a1e25d2c4cf41b1a6ff; [isolated proxy CI](https://github.com/hamidrezafallahi/luca-prod/actions/runs/49071450555) green. Current production clone was confirmed at that merge before later repository changes; check actual current SHA on each restore.
- Canonical origin https://lucaloupe.ir/; /mcp, /mcp/service, /mcp/customer. TLS terminates at nginx; backend loopback 8080, postgres private. Compose project shop; working directory /opt/luca-prod; PostgreSQL 16, Compose v5.6.0; image nonroot UID/GID 1654:1654 (recheck on any new image).
- Public MCP: confirmed initialize 200, 14 read-only tools, live search_products returned real products IDs 2, 3, 4 from outside VPS. ServiceIdentityDb already created, migrated and permissions applied; signing/encryption PFX generated and readable. Operator approved temporary ImageSharp advisory risk only for public and authenticated articles.read. On 2026-12-13 at 06:14 UTC, both public OAuth metadata endpoints returned HTTP 200 from Windows, with the exact canonical resource and issuer, client_credentials and RS256. At 06:15:55 UTC an external unauthenticated POST /mcp/service returned HTTP 401 with Bearer and exact resource_metadata challenge; anonymous denial verified. Post-activation public regression, backend health status and authenticated client acceptance remain pending. Customer, draft and publishing are NOT approved or verified.
- Keep payment capabilities deferred, legacy REST retained pending consumer/unknown operation reconciliation, and Studio thumbnail end-to-end integration separate. No automatic widening of permissions or publication.
- ImageSharp 3.1.11 advisory GHSA-v76p-62qx-wwq2 (CVE-2026-106118) unresolved. Patched dependency licensing/build or supported replacement must be addressed before write access unless explicitly separately approved. Track temporary read-only risk; no blanket risk acceptance.

## 2. What Git does NOT contain

A git clone is not a full server backup. Preserve separately, encrypted at rest and in transit, with access limited to operators:
- /opt/luca-prod/.env (shop DB, JWT, image tags, all existing app configuration); .env.mcp (MCP flags, identity connection, cert passwords, client markers, author mappings, approval PUBLIC keys); .env.mcp.customer only if used.
- .mcp-secrets/identity/signing.pfx and encryption.pfx plus any secure client-secret backup. Do NOT regenerate signing/encryption keys during a move. Never commit them, passwords, bearer tokens or private keys. Studio's approval private key and client secret vault must be backed up on the Studio side too.
- PostgreSQL logical dumps of OnlineShopDb and LucaServiceIdentityDb; role definitions, grants and identity migration history. Operation ledger is in the shop DB, not only identity DB. Keep both data sets and uploads consistent at cutover.
- Docker volumes shop-uploads-prod, shop-backups-prod, shop-letsencrypt (TLS private keys and certbot account, separate from OAuth), shop-certbot-webroot as needed; existing automation volumes/config if used, and .deploy-state for image rollback. Record exact backend/frontend tags and actual digests, git commit, host/DNS, firewall, Docker networks, existing tooling, reverse proxy and GH deployment SSH secret setup. Do not copy Docker raw database files while PostgreSQL is running.
- Keep a verified copy of service-identity.sql and its source commit (section 5). Backups containing OAuth private keys, password hashes, shop/customer records are highly sensitive. Do not upload to GitHub or chat.

## 3. Moving an existing installation (preferred over fresh bootstrap)

Schedule a maintenance/cutover window; stop or quiesce all writes from storefront, staff, Studio, automation and other integrations before final consistent backups. Reconcile pending/unknown content operations with original operation keys; never re-submit ambiguous publications. Keep source VPS available as rollback, but do not allow concurrent writes from both servers.

Example backup on source as root, using private storage outside git (verify free disk first). Database dump commands use the actual postgres administrator from container env without printing it.

~~~bash
cd /opt/luca-prod
umask 077
B="/root/luca-migration-$(date +%Y%m%d-%H%M%S)"
mkdir -m 700 "$B"
cp -p .env .env.mcp "$B/"
[ ! -f .env.mcp.customer ] || cp -p .env.mcp.customer "$B/"
[ ! -f /root/service-identity.sql ] || cp -p /root/service-identity.sql "$B/"
tar -C /opt/luca-prod -czf "$B/mcp-identity-keys.tar.gz" .mcp-secrets/identity
[ ! -d .deploy-state ] || tar -C /opt/luca-prod -czf "$B/deploy-state.tar.gz" .deploy-state
git rev-parse HEAD > "$B/infra-sha.txt"
docker inspect --format '{{.Config.Image}} {{.Image}}' shop-backend-prod shop-frontend-prod > "$B/images.txt"
docker exec shop-postgres-prod sh -c 'exec pg_dump -U "$POSTGRES_USER" -Fc -d OnlineShopDb' > "$B/shop.dump"
docker exec shop-postgres-prod sh -c 'exec pg_dump -U "$POSTGRES_USER" -Fc -d LucaServiceIdentityDb' > "$B/identity.dump"
docker exec shop-postgres-prod sh -c 'exec pg_dumpall -U "$POSTGRES_USER" --globals-only' > "$B/postgres-globals.sql"
test -s "$B/shop.dump" && test -s "$B/identity.dump"
docker exec -i shop-postgres-prod pg_restore -l < "$B/shop.dump" > "$B/shop.toc"
docker exec -i shop-postgres-prod pg_restore -l < "$B/identity.dump" > "$B/identity.toc"
~~~

The globals file contains sensitive role/password verifiers; review and restore only required roles on the target, never blindly overwrite the target postgres account or superuser settings. For each existing named volume to preserve, stop writers first; example with already-approved Alpine image:

~~~bash
for v in shop-uploads-prod shop-backups-prod shop-letsencrypt shop-certbot-webroot; do
  docker volume inspect "$v" >/dev/null || break
  docker run --rm --network none -v "$v:/src:ro" -v "$B:/out" alpine:3.24.3@sha256:be2656061b536c1883c4034790e21d0a09c5aaaf51968b89368a3c0371ea2c9a \
    tar -C /src -czf "/out/$v.tar.gz" . || break
done
# Confirm every required archive exists and is readable before declaring success.
~~~

Include automation-specific volumes if used. Verify dump lists, archives and checksums, test a restore in isolation, encrypt the entire backup and transfer via authenticated SSH/SFTP. Retain protected off-host backups. Do not delete the source until acceptance succeeds.

### Target host restoration

1. Install compatible Docker Engine, Compose >= 2.24, OpenSSL, curl, Git, configured SSH and firewall (public 80/443 only as needed plus authorized SSH). Clone luca-prod to /opt/luca-prod; select reviewed infra commit. Restore original .env and .env.mcp with mode 600 and correct canonical origin, image tags and connection addresses; restore keys/permissions, optional frontend consent env and deployment state. Keep MCP flags disabled initially in the active copy; preserve original flags in a private backup. Verify .env is not overwritten by examples; examples are not production credentials.
2. On the target, start only postgres: docker compose -p shop -f docker-compose.prod.yml up -d --wait postgres. Check that target DBs are fresh/empty; create the same non-superuser identity login with the original identity password from the protected env (or rotate both deliberately). Review the globals file, restore required roles before restoring dumps. Create identity DB as postgres, revoke PUBLIC DB rights and grant CONNECT to identity role. Restore both dumps into the corresponding EMPTY databases with pg_restore --exit-on-error using postgres. Never restore over populated databases without separate approval. The normal compose postgres init can create an empty OnlineShopDb; use that DB after verifying emptiness.
3. Example restore command (after target role/DB creation and backup verification; B points to transferred directory):
~~~bash
docker exec -i shop-postgres-prod sh -c 'exec pg_restore --exit-on-error -U "$POSTGRES_USER" -d OnlineShopDb' < "$B/shop.dump"
docker exec -i shop-postgres-prod sh -c 'exec pg_restore --exit-on-error -U "$POSTGRES_USER" -d LucaServiceIdentityDb' < "$B/identity.dump"
~~~
Restore preserved volume archives only into NEW EMPTY named volumes before the application starts; use docker volume create and the same approved Alpine image with target volume mounted at /dst and archive directory read-only at /in, then tar -C /dst -xzf /in/<volume>.tar.gz. Never overwrite live volumes. For TLS either restore valid certbot volume or reissue through existing init-ssl.sh after DNS cutover; verify the full chain and canonical host without insecure curl options. Recheck identity role grants and key permissions. Do NOT apply a fresh identity migration or re-create clients on a successfully restored matching schema. Validate actual EF migration history and future migrations against pinned app version.
4. Pull the exact known-good app images (record digests), docker compose config --quiet, start app services using existing compose/deploy procedure. Verify storefront and health, nginx -t and private port bindings. No new DB migrations beyond reviewed release. Re-enable previously authorized MCP flags in stages (sections 6-7) and verify clients. Reconfigure GitHub Actions VPS host/key/port and known-host trust for new server via authorized settings; check both luca-dev and luca-prod workflows. Do not print keys.
5. Switch DNS and run external smoke tests from a workstation. Confirm no writes on old VPS. Keep old VPS isolated from writers and retain backups until approved. Revoke/rotate client secrets or certs only if lost/compromised or deliberately planned; restoring same keys/database preserves identity, grants and operation evidence, but expired/revoked tokens may require re-authentication. If hostname changes, OAuth issuer/resource and client grants are origin-bound: provision/migrate explicitly, do not silently reuse old resource grants.

## 4. Fresh setup only (no identity DB to restore)

Provision normal shop first. Do not create a new database or keys over an existing identity installation. Copy template once:
~~~bash
cd /opt/luca-prod
umask 077
test -e .env.mcp || install -m 600 .env.mcp.example .env.mcp
docker compose version
docker compose -f docker-compose.prod.yml config --quiet
docker exec shop-backend-prod id
openssl version
~~~
Keep all flags false initially. Confirm canonical origin, no existing identity DB/role/connection setting; if partially provisioned stop and reconcile rather than recreate. Create role and DB, with admin as owner and app role only CONNECT plus DML on specific tables. In psql as postgres (docker exec -it shop-postgres-prod psql -U postgres -d postgres; adjust actual admin as needed):
~~~sql
CREATE ROLE luca_mcp_identity LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS;
\password luca_mcp_identity
CREATE DATABASE "LucaServiceIdentityDb";
REVOKE ALL ON DATABASE "LucaServiceIdentityDb" FROM PUBLIC;
GRANT CONNECT ON DATABASE "LucaServiceIdentityDb" TO luca_mcp_identity;
~~~
Generate a random 256-bit password in a protected password manager (or openssl rand -hex 32 in protected shell), enter via \password without logging, and store same password in .env.mcp as ConnectionStrings__ServiceIdentity=Host=postgres;Port=5432;Database=LucaServiceIdentityDb;Username=luca_mcp_identity;Password=<secret>. Do not paste literal placeholder or put secret in shell arguments/chat. chmod 600. Verify:
~~~bash
sed -n 's/^ConnectionStrings__ServiceIdentity=.*;Password=//p' .env.mcp |
docker exec -i shop-postgres-prod sh -c 'IFS= read -r PGPASSWORD; export PGPASSWORD; psql -X -w -h 127.0.0.1 -U luca_mcp_identity -d LucaServiceIdentityDb -c "SELECT current_database(), current_user;"'
~~~
This check assumes the generated hex password is final field; for different connection format use protected password handling. Confirm exactly one expected row.

## 5. Identity migration, never against shop DB

For the pinned app tag above the migration is 20261211081706_InitialServiceIdentity, generated using EF 10.0.16. CI artifact [16621925516](https://github.com/hamidrezafallahi/luca-dev/actions/runs/48985545830/artifacts/16621925516) ZIP SHA256 11cda6014e6abf7f79bfcf425b4885e4c95408cb352c0a2735c9a7adb88bf7de; extracted service-identity.sql SHA256 04db32fd26de8b661695e40536daba7e5afcabede88585d551b0606e59b02eaf (5446 bytes). Verified bytes from original artifact; four migration/context blobs match deployed merge. Artifact expires 2027-03-12. Preserve SQL with backup or regenerate from reviewed source after expiry, not handwritten DDL.

Regeneration on trusted SDK checkout (not production runtime image), exact pinned app commit, no real production DB credentials:
~~~bash
dotnet restore BackEnd/OnlineShop.sln
dotnet tool install --global dotnet-ef --version 10.0.16
dotnet build BackEnd/OnlineShop.sln --no-restore
export ConnectionStrings__ServiceIdentity='Host=127.0.0.1;Database=identity_design_only;Username=design;Password=disposable'
dotnet ef migrations has-pending-model-changes --no-build --context ServiceIdentityDbContext --project BackEnd/Infrastructure/Infrastructure.csproj --startup-project BackEnd/Api/Api.csproj
dotnet ef migrations script --no-build --idempotent --context ServiceIdentityDbContext --project BackEnd/Infrastructure/Infrastructure.csproj --startup-project BackEnd/Api/Api.csproj --output service-identity.sql
unset ConnectionStrings__ServiceIdentity
~~~
Review migration and SQL, verify digest or reviewed regeneration, test on isolated PostgreSQL. Copy to /root/service-identity.sql chmod 600. Apply only to new dedicated identity DB:
~~~bash
docker exec -i shop-postgres-prod sh -c 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d LucaServiceIdentityDb' < /root/service-identity.sql
docker exec -i shop-postgres-prod sh -c 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d LucaServiceIdentityDb' <<'SQL'
GRANT USAGE ON SCHEMA public TO luca_mcp_identity;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE
public."OpenIddictApplications", public."OpenIddictAuthorizations",
public."OpenIddictScopes", public."OpenIddictTokens" TO luca_mcp_identity;
SELECT "MigrationId" FROM public."__EFMigrationsHistory";
SQL
~~~
Expected four OpenIddict tables plus EF history. Review future schema grants explicitly. No shop DB migration via ServiceIdentityDbContext.

## 6. OAuth certificates (fresh install only; never regenerate during normal migration)

If both keys and passwords already exist, skip generation. If partial setup, stop and repair explicitly. Generate independent RSA 3072 certificates, 1095-day validity, appropriate key usages. The following subshell avoids exposing secrets in args or terminal; check backend UID/GID first and adjust 1654 if image changes.
~~~bash
(
set -eu
set +x
umask 077
cd /opt/luca-prod
dir=.mcp-secrets/identity
install -d -m 750 "$dir"
test ! -e "$dir/signing.pfx" && test ! -e "$dir/encryption.pfx" || exit 1
if grep -Eq '^ServiceIdentity__(Signing|Encryption)CertificatePassword=' .env.mcp; then exit 1; fi
SIGN_PASSWORD=$(openssl rand -hex 32)
ENC_PASSWORD=$(openssl rand -hex 32)
export SIGN_PASSWORD ENC_PASSWORD
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
openssl req -x509 -newkey rsa:3072 -nodes -sha256 -days 1095 -subj '/CN=Luca MCP OAuth Signing' -addext 'basicConstraints=critical,CA:FALSE' -addext 'keyUsage=critical,digitalSignature' -keyout "$tmp/signing.key" -out "$tmp/signing.crt"
openssl pkcs12 -export -inkey "$tmp/signing.key" -in "$tmp/signing.crt" -out "$dir/signing.pfx" -passout env:SIGN_PASSWORD
openssl req -x509 -newkey rsa:3072 -nodes -sha256 -days 1095 -subj '/CN=Luca MCP OAuth Encryption' -addext 'basicConstraints=critical,CA:FALSE' -addext 'keyUsage=critical,keyEncipherment,dataEncipherment' -keyout "$tmp/encryption.key" -out "$tmp/encryption.crt"
openssl pkcs12 -export -inkey "$tmp/encryption.key" -in "$tmp/encryption.crt" -out "$dir/encryption.pfx" -passout env:ENC_PASSWORD
chown root:1654 "$dir" "$dir/signing.pfx" "$dir/encryption.pfx"
chmod 750 "$dir"
chmod 440 "$dir/"*.pfx
printf '\nServiceIdentity__SigningCertificatePassword=%s\nServiceIdentity__EncryptionCertificatePassword=%s\n' "$SIGN_PASSWORD" "$ENC_PASSWORD" >> .env.mcp
chmod 600 .env.mcp
)
docker exec shop-backend-prod sh -c 'test -r /run/luca-identity/signing.pfx && test -r /run/luca-identity/encryption.pfx'
~~~
Keep certificate paths from template. Back up keys plus passwords immediately. Monitor expiry and plan coordinated rotation; never use TLS keys for OAuth.

## 7. Staged activation, client provisioning and verification

Record risk/release approval first. For public set AgentInterface__ProductionEnabled and AgentInterface__Enabled=true, other switches false. For read-only service additionally set AgentInterface__ServiceEnabled, ServiceIdentity__Enabled, ContentIntegration__Enabled=true; leave AgentInterface__CustomerEnabled, ContentIntegration__PublishEnabled, ContentIntegration__DelegatedApprovalEnabled=false. Existing content REST routes are also mapped by ContentIntegration:Enabled; retain existing authorization, no legacy client grants, no anonymous writes. Access restriction is enforced by scopes, not by PublishEnabled alone. Keep draft/publish scopes absent.

Before changes copy .env.mcp to a protected dated backup. Recreate only backend using existing tag (no build or pull if local image already available):
~~~bash
docker compose -f docker-compose.prod.yml config --quiet &&
docker compose -f docker-compose.prod.yml up -d --force-recreate --no-deps --no-build --pull never --wait --wait-timeout 120 backend &&
docker exec shop-nginx-prod nginx -t &&
docker exec shop-nginx-prod nginx -s reload
~~~
If nginx reload does not pick up backend IP, use existing ./deploy.sh nginx or force-recreate nginx after checking health. Verify public MCP still works. GET both discovery endpoints:
~~~bash
curl -fsS https://lucaloupe.ir/.well-known/oauth-protected-resource/mcp/service
curl -fsS https://lucaloupe.ir/.well-known/oauth-authorization-server/api/service-identity/
curl -i -X POST https://lucaloupe.ir/mcp/service -H 'Content-Type: application/json' -H 'Accept: application/json, text/event-stream' -d '{"jsonrpc":"2.0","id":1,"method":"tools/list","params":{}}'
~~~
Expected metadata 200 JSON with exact resource/issuer, anonymous service 401, public /mcp 14 tools. No certificate bypass. Verify customer remains disabled, unrelated dot-files denied. If failure restore previous protected env and recreate backend/reload nginx; no data deletion.

For initial read-only client use a distinct ID studio_mcp_readonly, keeping studio_mcp reserved for separately approved full four-tool publication. Set ServiceIdentity__WorkloadMcpClients__studio_mcp_readonly=true once in .env.mcp (not commented); recreate backend as above. No author/approval key required for read-only health. Provision only once; if client exists verify or rotate, do not create again. Example with secret generated to protected file for later secure Studio vault transfer (never print):
~~~bash
(
set -eu
set +x
umask 077
cd /opt/luca-prod
secret=.mcp-secrets/studio_mcp_readonly.secret
test ! -e "$secret"
openssl rand -hex 32 | tr -d '\n' > "$secret"
export ServiceIdentity__Provision__ClientId=studio_mcp_readonly
export ServiceIdentity__Provision__Scopes__0=articles.read
ServiceIdentity__Provision__ClientSecret=$(cat "$secret")
export ServiceIdentity__Provision__ClientSecret
docker compose -f docker-compose.prod.yml run --rm --no-deps -T \
 -e ServiceIdentity__Provision__ClientId -e ServiceIdentity__Provision__Scopes__0 \
 -e ServiceIdentity__Provision__ClientSecret backend --t05-service-client=create
)
~~~
The app entrypoint dotnet Api.dll runs operator CLI and exits before serving. If it fails after generating secret, preserve file, inspect redacted errors and identity record; do not silently generate a new secret. Runtime provisioning inputs must NOT be persisted in .env.mcp. Transfer secret securely to Studio vault, retain protected recovery copy. No secret in Git, chat, logs or command-line values.

Token request: client_credentials, scope articles.read, resource https://lucaloupe.ir/mcp/service, token URL https://lucaloupe.ir/api/service-identity/token. Use Studio/MCP SDK or a protected temp file and curl --data-urlencode "client_secret@<secret-file>" (no terminal echo); store token privately, avoid verbose logs, Authorization Bearer via protected header file. Verify exactly content_health/get_operation_status (2 tools), content_health successful, no write tools, wrong scope/resource and unauthenticated calls denied, public tools unaffected. Do not claim production success until actual responses are obtained. The frozen Studio publication profile expects four tools: a read-only client is not yet a full Studio publication connection.

After advisory fix or distinct explicit write-risk acceptance and owner approval: provision separate studio_mcp with articles.read, articles.draft.write, articles.publish, exact marker and active authorized author ID; Studio trusted worker generates approval key, configure only its public key + KeyId on Luca, require delegated approval for that client, enable publish/delegated flags together, keep extensions off. Read app operations for exact settings. Test signed publication and reconcile by original key before retry; no synthetic public article without explicit owner approval. Do not silently widen read-only client (current CLI rotate changes secret, not scopes; revoke read-only or retain intentionally). Keep customer OAuth separate, exact redirect and consent configuration, no automatic enablement.

## 8. Acceptance and rollback checklist

Verify running tag, docker health, TLS, Nginx routing, no backend/Postgres public ports, Public MCP initialize/list/call, metadata, anonymous denial, read-only client scope isolation, token and health, key backups, actual identity migration and grants. For full release separately verify signed publish, no duplicate, reconciliation, public article and thumbnail as applicable, legacy consumer inventory and advisory disposition. Studio thumbnail transport remains a separate capability gap. Keep legacy Content API until verified consumer migration and drain.
Rollback: disable service/content/identity coherently (and customer if enabled), preserve public flags if intended; restore protected env, recreate backend at known-good image, reload proxy. If compromise, revoke/rotate via operator CLI and coordinate Studio, not blind deletion of keys or databases. If moving hosts, stop target writes before switching back and reconcile changes. Never down-migrate blindly. Document observed results without credentials.
