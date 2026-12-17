# Luca MCP — server migration, disaster recovery and fresh bootstrap

## Current local additions — 2026-12-17

Use the [current source contract and cutover gates](LUC-MCP-PROD-HANDOFF.md) before the
historical recovery examples below. None of these server commands were executed locally.
A later same-day continuation did not change this infrastructure source; Docker Engine was
still unavailable, so UID/GID was not resolved from a live image.

The optional backend-only `.env.payments` and `.mcp-secrets/checkout-keys` must join the
protected recovery set. Preserve original merchant account/environment/namespace, fee policy
and webhook secret while attempts remain unresolved. Back up shop payment/webhook records,
identity DB, media, OAuth certificates/passwords, frontend consent secret and checkout key ring
consistently after quiescing writes. Preserve `Luca.CustomerCheckout` application discriminator.
Do not regenerate keys during migration or restore only the database while discarding its key ring.

Before backend recreation, resolve UID/GID from the exact approved backend image (Dockerfile
uses `USER app`; historical image was 1654:1654, recheck). For a fresh directory only, as an
authorized host operator, replace UID/GID below with verified numbers:

```bash
install -d -m 700 -o <backend-uid> -g <backend-gid> .mcp-secrets/checkout-keys
```

For an existing key ring preserve files, verify ownership/read-write access without printing
key material, and restrict directory/files to backend plus authorized backup operators (700/600).
Never use chmod 777. The backend mount is writable; the separate OAuth PFX mount is read-only.
Use encrypted host storage and encrypted off-host backups: persistence alone is not encryption
at rest, and this app does not configure an XML key encryptor. Restore ownership and modes on
the target before starting backend; do not let Docker silently create a root-owned key directory.
Share the protected ring across replicas of this deployment only. Test a restore in isolation,
including an existing encrypted checkout proposal while still valid, and fresh human consent.

Add `.env.payments` (if present) to the protected env backup, and archive the complete checkout
key directory with modes/ownership while writes are quiesced. Restore both before customer MCP
activation. Keep the existing identity/client/approval backups described below; never mount an
external client's signing private key into Luca. Verify both application and identity migration
histories against the chosen app image; no new migration is introduced by this finalization.

Rollback: first disable new payment dispatch via method/release controls; preserve reconciliation,
webhook processing and original immutable binding/configuration for pending attempts. Reconcile
ambiguous content with original operation keys. Do not down-migrate a populated ledger, replay an
uncertain create, rotate keys or revert to a binary incompatible with bound payments. Prefer a
compatible forward fix. Keep the source host quiescent until target acceptance or controlled rollback.

## Historical recovery procedure

Operational runbook for Luca Production. Read [PROD-01](LUC-MCP-PROD-01.md) and [application operations](https://github.com/hamidrezafallahi/luca-dev/blob/43a4426de65e7af8c0730318c329ff1a38f15cee/.docs/LUC-MCP-OPERATIONS.md) together with this guide.

## 1. Baseline and authority (2026-12-13)

- Application reference candidate: 0dc5e84db4134216e356b795d4a941e95d485611. Deployed master merge and backend/frontend image tag: 43a4426de65e7af8c0730318c329ff1a38f15cee. [App deployment](https://github.com/hamidrezafallahi/luca-dev/actions/runs/49071203861) successful.
- Infrastructure PR #1 merged at 3bcf5f2ae6d120b0cc423a1e25d2c4cf41b1a6ff; [isolated proxy CI](https://github.com/hamidrezafallahi/luca-prod/actions/runs/49071450555) green. Current production clone was confirmed at that merge before later repository changes; check actual current SHA on each restore.
- Canonical origin https://lucaloupe.ir/; /mcp, /mcp/service, /mcp/customer. TLS terminates at nginx; backend loopback 8080, postgres private. Compose project shop; working directory /opt/luca-prod; PostgreSQL 16, Compose v5.6.0; image nonroot UID/GID 1654:1654 (recheck on any new image).
## Current operational checkpoint — 2026-12-13

Luca MCP is a server inside Luca's ASP.NET Core backend; Studio is an optional remote client, not a runtime dependency. The standalone public/read-only production activation and Luca-side writer preparation are complete. Studio is not deployed; production publication has not been enabled or verified. Do not start Studio deployment as a prerequisite to operating Luca.

| Gate | Observed result |
| --- | --- |
| PROD-02C.4 public/health | PASS: backend, frontend and postgres healthy, nginx config valid, external /health 200, storefront 307 followed to 200, public initialize/list/call 200, 14 read-only tools, search products 2/3/4, anonymous legacy write 401, customer MCP 404, invalid Origin 403, .env.mcp 403 |
| PROD-02C.5 reader | PASS: studio_mcp_readonly provisioned, token HTTP 200 (299s), initialize 200, initialized 202, exactly content_health/get_operation_status, health envelope 200 and articles.read only; draft and publish scope requests 400 invalid_request; wrong resource 400 invalid_target; public inventory unchanged |
| PROD-02D.1 writer preparation | PASS: studio_mcp separately provisioned with articles.read, articles.draft.write, articles.publish; both client IDs exist; backend healthy; writer token/discovery and live draft/publish not yet verified |
| PROD-02D.2A/B | PASS: separate RSA3072 approval pair generated, key valid; author 1 ContentEditor, key ID studio-luca-v1, public-key runtime SHA256 fingerprint matches, backend healthy; publish/delegated switches still false |
| PROD-02D.3–5 | DEFERRED: Studio runtime/Vault/worker custody, exact four-tool discovery and controlled production signed publication/reconciliation/public readback; not required for Luca public/reader operation |

Observed VPS infrastructure HEAD during regression: e296ab6f16c2863ad8e17bdbbee220ab187e3173. Running backend and frontend tags: 43a4426de65e7af8c0730318c329ff1a38f15cee. Studio PR #4 merged into master at fcd3ed68ba2e6d7b3f45d236310198a3657c6b48 on 2026-12-13; source merge is not a deployment. Evidence comes from owner-provided live terminal output and GitHub metadata, not agent SSH.

### Current protected operator configuration (non-secret values only)

```dotenv
AgentInterface__ProductionEnabled=true
AgentInterface__Enabled=true
AgentInterface__ServiceEnabled=true
AgentInterface__CustomerEnabled=false
AgentInterface__PublicOrigin=https://lucaloupe.ir/
ServiceIdentity__Enabled=true
ServiceIdentity__Issuer=https://lucaloupe.ir/api/service-identity/
ContentIntegration__Enabled=true
ContentIntegration__PublishEnabled=false
ContentIntegration__DelegatedApprovalEnabled=false
ContentIntegration__PublicBaseUrl=https://lucaloupe.ir/
ServiceIdentity__WorkloadMcpClients__studio_mcp_readonly=true
ServiceIdentity__WorkloadMcpClients__studio_mcp=true
ContentIntegration__RequiredDelegatedApprovalClients__studio_mcp=true
ContentIntegration__Authors__studio_mcp=1
ContentIntegration__ApprovalAuthorities__studio_mcp__KeyId=studio-luca-v1
```

The actual .env.mcp also contains the identity connection string, distinct PFX passwords/paths and public PEM. Restore them from protected backup; never copy this excerpt over the operator file. Current approval public SPKI SHA256 fingerprint: aa8cb650ad429fcfb7a6484d5b793151ee6a1480275c8a33651314bb8c5499ad. KeyId in content_health is null while delegated approval is disabled even if the configured public key is valid. Client identity is in structuredContent.client_id, not required in the health payload.

The writer's scopes are persisted; PublishEnabled=false is not a blanket no-write switch: draft authorization is separate and may already allow drafting by the writer. Keep its credential protected and unused until intentional onboarding. Do not claim a writer scope denial or four-tool live inventory that was not tested. No extensions enabled for the frozen client; customer OAuth remains off and payments deferred.

Owner directed leaving the known ImageSharp 3.1.11 advisory GHSA-v76p-62qx-wwq2 (CVE-2026-106118) unresolved and continuing Luca text-workload preparation (2026-12-13). Earlier public/reader-only risk decision is superseded for this limited text integration scope; not a fix, blanket vulnerability waiver or authorization to switch on publication now. No suppression, license workaround, dependency upgrade or rebuild was performed. Revisit before broader media/other capabilities or a changed release.


## 2. What Git does NOT contain

A git clone is not a full server backup. Preserve separately, encrypted at rest and in transit, with access limited to operators:
- /opt/luca-prod/.env (shop DB, JWT, image tags, all existing app configuration); .env.mcp (MCP flags, identity connection, cert passwords, client markers, author mappings, approval PUBLIC keys); .env.mcp.customer only if used.
- .mcp-secrets/identity/signing.pfx and encryption.pfx plus .mcp-secrets/studio_mcp_readonly.secret and .mcp-secrets/studio_mcp.secret (600 root:root). Do NOT regenerate signing/encryption keys during a move. Never commit them, passwords, bearer tokens or private keys. The approval pair is currently staged at /root/studio-luca-approval/ on the Luca VPS pending Studio deployment: approval.pem (0400) and approval-public.pem (0644), parent 0700. Preserve this separately in an encrypted operator/Studio custody backup; never mount the private key in Luca. When Studio is deployed, back up its Vault master, database and worker key separately under Studio's recovery procedure.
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
# Both provisioned OAuth client secrets must exist for this checkpoint.
for s in studio_mcp_readonly studio_mcp; do
  test -s ".mcp-secrets/$s.secret" || { echo "Missing client recovery file: $s"; exit 1; }
  install -m 600 ".mcp-secrets/$s.secret" "$B/$s.secret"
done
# Separately encrypt/back up /root/studio-luca-approval under Studio/operator custody.
# Do not include approval.pem in a Luca container mount or shared backup.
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

1. Install compatible Docker Engine, Compose >= 2.24, OpenSSL, curl, Git, configured SSH and firewall (public 80/443 only as needed plus authorized SSH). Clone luca-prod to /opt/luca-prod; select reviewed infra commit. Restore original .env and .env.mcp with mode 600 and correct canonical origin, image tags and connection addresses; restore keys/permissions, optional frontend consent env and deployment state. Restore both client secret files to .mcp-secrets/ with root:root 0600; preserve approval key custody separately (only public PEM is needed by Luca). Verify directory ownership, PFX readability and public key fingerprint. Recheck author ID 1 maps to an active ContentEditor after shop restore. Keep MCP flags disabled initially in the active copy; preserve original flags in a private backup. Verify .env is not overwritten by examples; examples are not production credentials.
2. On the target, start only postgres: docker compose -p shop -f docker-compose.prod.yml up -d --wait postgres. Check that target DBs are fresh/empty; create the same non-superuser identity login with the original identity password from the protected env (or rotate both deliberately). Review the globals file, restore required roles before restoring dumps. Create identity DB as postgres, revoke PUBLIC DB rights and grant CONNECT to identity role. Restore both dumps into the corresponding EMPTY databases with pg_restore --exit-on-error using postgres. Never restore over populated databases without separate approval. The normal compose postgres init can create an empty OnlineShopDb; use that DB after verifying emptiness.
3. Example restore command (after target role/DB creation and backup verification; B points to transferred directory):
~~~bash
docker exec -i shop-postgres-prod sh -c 'exec pg_restore --exit-on-error -U "$POSTGRES_USER" -d OnlineShopDb' < "$B/shop.dump"
docker exec -i shop-postgres-prod sh -c 'exec pg_restore --exit-on-error -U "$POSTGRES_USER" -d LucaServiceIdentityDb' < "$B/identity.dump"
~~~
Restore preserved volume archives only into NEW EMPTY named volumes before the application starts; use docker volume create and the same approved Alpine image with target volume mounted at /dst and archive directory read-only at /in, then tar -C /dst -xzf /in/<volume>.tar.gz. Never overwrite live volumes. For TLS either restore valid certbot volume or reissue through existing init-ssl.sh after DNS cutover; verify the full chain and canonical host without insecure curl options. Recheck identity role grants and key permissions. Do NOT apply a fresh identity migration or re-create clients on a successfully restored matching schema. Check both OpenIddict client records and existing scope/resource permissions, not raw secrets. If secret files are missing, plan an operator rotation rather than recreate the identity. Validate actual EF migration history and future migrations against pinned app version.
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

For fresh bootstrap only, after advisory fix or distinct explicit write-risk acceptance and owner approval: provision separate studio_mcp with articles.read, articles.draft.write, articles.publish, exact marker and active authorized author ID; Studio trusted worker generates approval key, configure only its public key + KeyId on Luca, require delegated approval for that client, enable publish/delegated flags together, keep extensions off. Read app operations for exact settings. Test signed publication and reconcile by original key before retry; no synthetic public article without explicit owner approval. Do not silently widen read-only client (current CLI rotate changes secret, not scopes; revoke read-only or retain intentionally). Keep customer OAuth separate, exact redirect and consent configuration, no automatic enablement.


### 7A. Re-create the writer configuration only on a truly fresh installation

Skip this entire subsection for a restored identity database/configuration. It records the successful 02D.1/02D.2 sequence without requiring Studio to be running. Never provision a duplicate client. The example uses /opt/luca-prod, shop, and current client names; confirm the target origin first.

Before changes confirm publisher/delegated/customer flags false, backend healthy, and both client ID/secret file absence for a new writer. The read-only client can already exist.

~~~bash
cd /opt/luca-prod
docker exec -i shop-postgres-prod sh -ec 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d LucaServiceIdentityDb' <<'SQL'
SELECT "ClientId" FROM public."OpenIddictApplications"
WHERE "ClientId" IN ('studio_mcp','studio_mcp_readonly') ORDER BY "ClientId";
SQL
docker exec -i shop-postgres-prod sh -ec 'exec psql -X -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d OnlineShopDb' <<'SQL'
SELECT u."Id", r."RoleName" FROM public."Users" u
JOIN public."Roles" r ON r."Id"=u."RoleId"
WHERE u."IsActive" AND NOT u."IsDeleted"
AND r."RoleName" IN ('ContentEditor','Admin','SuperAdmin')
ORDER BY u."Id";
SQL
~~~

Use an existing active ContentEditor where possible; ID 1 is the verified current shop author, not a universal seed assumption. Back up .env.mcp (600) before changing. Add these entries exactly once (check for duplicates; leave publish/delegated/customer false):

~~~dotenv
ServiceIdentity__WorkloadMcpClients__studio_mcp=true
ContentIntegration__RequiredDelegatedApprovalClients__studio_mcp=true
~~~

Apply with the backend-only compose recreation in section 7, and only then provision with the existing CLI:
~~~bash
(
set -eu
set +x
umask 077
cd /opt/luca-prod
secret=.mcp-secrets/studio_mcp.secret
test ! -e "$secret"
openssl rand -hex 32 | tr -d '\n' > "$secret"
chmod 600 "$secret"
export ServiceIdentity__Provision__ClientId=studio_mcp
export ServiceIdentity__Provision__Scopes__0=articles.read
export ServiceIdentity__Provision__Scopes__1=articles.draft.write
export ServiceIdentity__Provision__Scopes__2=articles.publish
ServiceIdentity__Provision__ClientSecret=$(cat "$secret")
export ServiceIdentity__Provision__ClientSecret
docker compose -p shop -f docker-compose.prod.yml run --rm --no-deps -T \
  -e ServiceIdentity__Provision__ClientId -e ServiceIdentity__Provision__Scopes__0 \
  -e ServiceIdentity__Provision__Scopes__1 -e ServiceIdentity__Provision__Scopes__2 \
  -e ServiceIdentity__Provision__ClientSecret backend --t05-service-client=create
)
~~~
If the CLI fails, preserve secret file and reconcile the existing identity record; do not rerun blindly. Never persist provisioning inputs in long-running .env.mcp.

For fresh approval authority only (not on a normal server move), generate the separate RSA3072 approval pair on trusted Studio/operator host in a NEW mode-0700 directory under umask 077:
~~~bash
(
set -eu
umask 077
KEY_DIR=/root/studio-luca-approval
test ! -e "$KEY_DIR"
install -d -m 700 "$KEY_DIR"
openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:3072 -out "$KEY_DIR/approval.pem"
openssl pkey -in "$KEY_DIR/approval.pem" -pubout -out "$KEY_DIR/approval-public.pem"
chmod 400 "$KEY_DIR/approval.pem"
chmod 644 "$KEY_DIR/approval-public.pem"
openssl pkey -in "$KEY_DIR/approval.pem" -check -noout
openssl pkey -pubin -in "$KEY_DIR/approval-public.pem" -outform DER | openssl dgst -sha256
)
~~~
Only transfer the PUBLIC PEM to Luca if keys are generated elsewhere. Keep the private key separate for future Studio worker. On Luca, verify the expected fingerprint, then back up .env.mcp and add a single author mapping and KeyId (current values shown; confirm fresh author and chosen key ID). Encode public PEM in Compose env_file as a double-quoted string with escaped newline characters; do not paste literal PEM lines without proper encoding:
~~~bash
cd /opt/luca-prod
python3 - <<'PY'
import json
from pathlib import Path
p = Path(".env.mcp")
pem = Path("/root/studio-luca-approval/approval-public.pem").read_text().strip()
assert pem.startswith("-----BEGIN PUBLIC KEY-----") and pem.endswith("-----END PUBLIC KEY-----")
assert "PRIVATE KEY" not in pem
keys = {
    "ContentIntegration__Authors__studio_mcp": "1",
    "ContentIntegration__ApprovalAuthorities__studio_mcp__KeyId": "studio-luca-v1",
    "ContentIntegration__ApprovalAuthorities__studio_mcp__PublicKeyPem": json.dumps(pem),
}
existing = p.read_text().splitlines()
assert not any(line.startswith(k + "=") for k in keys for line in existing)
with p.open("a") as f:
    f.write("\n" + "\n".join(k + "=" + v for k, v in keys.items()) + "\n")
PY
chmod 600 .env.mcp
~~~
Change the example public PEM path if transferred separately. Apply backend-only recreation as in section 7. Compare runtime public key fingerprint with trusted public file:
~~~bash
docker exec shop-backend-prod printenv ContentIntegration__ApprovalAuthorities__studio_mcp__PublicKeyPem | openssl pkey -pubin -outform DER | openssl dgst -sha256
docker exec shop-backend-prod printenv ContentIntegration__Authors__studio_mcp
docker exec shop-backend-prod printenv ContentIntegration__ApprovalAuthorities__studio_mcp__KeyId
docker exec shop-backend-prod printenv ContentIntegration__PublishEnabled
docker exec shop-backend-prod printenv ContentIntegration__DelegatedApprovalEnabled
~~~
Expected on current checkpoint: matching fingerprint, 1, studio-luca-v1, false, false. No publication or Studio deployment required. Do not interpret disabled publishing as a general draft lock. Deferred onboarding and publication acceptance are in [handoff](LUC-MCP-PROD-HANDOFF.md).

## 8. Acceptance and rollback checklist

Verify running tag, docker health, TLS, Nginx routing, no backend/Postgres public ports, Public MCP initialize/list/call, metadata, anonymous denial, read-only client scope isolation, token and health, key backups, actual identity migration and grants. On restore of the 2026-12-13 checkpoint also verify both client records, author mapping, public key fingerprint and unchanged disabled publication/delegated/customer flags. Studio is not required for these checks. For full release separately verify signed publish, no duplicate, reconciliation, public article and thumbnail as applicable, legacy consumer inventory and advisory disposition. Studio thumbnail transport remains a separate capability gap. Keep legacy Content API until verified consumer migration and drain.
Rollback: disable service/content/identity coherently (and customer if enabled), preserve public flags if intended; restore protected env, recreate backend at known-good image, reload proxy. If compromise, revoke/rotate via operator CLI and coordinate Studio, not blind deletion of keys or databases. If moving hosts, stop target writes before switching back and reconcile changes. Never down-migrate blindly. Document observed results without credentials.
