# LUC-MCP-PROD-01 — controlled production configuration

## Final local closeout — this execution (2026-12-17)

No production configuration was changed. The ImageSharp 3.1.11 advisory
GHSA-v76p-62qx-wwq2 still blocks broader release: no patched build is verifiable in the local
cache and patched Release requires a Six Labors licence key; no suppression or waiver was added.
The EF Core warning was confined to the luca-dev test project and aligned there without changing
any runtime project or framework version. Docker Engine and nginx remain unavailable locally,
so `nginx -t` and scripted proxy smoke were not run. All activation steps below remain
operator-authorized work and were not executed.

## Current local configuration — 2026-12-17

The [current handoff](LUC-MCP-PROD-HANDOFF.md) supersedes historical deployment status below.
Compose >=2.24 reads backend `.env`, optional `.env.mcp`, then optional `.env.payments` in that
order; later values override earlier ones. Put MCP/OAuth and merchant secrets in their backend-only
files, never shared `.env`, frontend consent file, nginx, postgres, images or NEXT_PUBLIC_ variables.
Frontend alone receives `.env.mcp.customer` for its server-side consent bridge. Templates remain
disabled/test/unapproved; create protected operator files only when authorized, never overwrite
existing files or certificates. Public/customer/service activation and publication are separate gates.

Configure `CustomerOAuth__DataProtectionKeyDirectory=/run/luca-checkout-keys` in backend `.env.mcp`.
Before recreating backend, prepare the writable host key directory with the actual image UID/GID,
restricted modes and encrypted storage; follow [backup/restore](LUC-MCP-SERVER-MIGRATION.md).
The read-only OAuth certificates and stable consent secret are separate recovery requirements.

Kartik variables are documented in `.env.payments.example`; test mode cannot serve live customer
orders. Use matching live credentials/store, stable unique namespace, HTTPS callback, webhook
secret and fee payer only after merchant acceptance; verify TOMAN currency before release approval.
Keep the method inactive and `Kartik__ReleaseApproved=false` until accepted. Existing bank adapter
and admin provider status/health/order controls remain. No automatic money-transfer MCP tool.

Existing `/api/` routing forwards raw signed webhook POSTs and Authorization; frontend routing
handles `/fa/payment`, `/en/payment`, BFF and consent. API/frontend caching is off, and `mcp_safe`
access logging omits query and Referer. MCP still forwards Origin so the backend can reject it;
do not remove that guard. Validate final Compose quietly and nginx in an appropriate local/staging
runtime; run no production services just to validate syntax. A later same-day local
continuation still lacked Docker Engine and a local nginx binary, so `nginx -t` and the
isolated `scripts/test-mcp-proxy.sh` fixture were not executed.

Backend env/mount changes require an authorized backend recreation at a verified immutable app
tag using existing `deploy.sh`; nginx-only infra rollout is insufficient. Coordinate app and infra
versions, review pending content/payment cutover gates and migrations, verify actual deployed tags,
provision exact-resource service clients or exact-HTTPS-redirect customer clients with S256 and consent,
then run separately authorized publication and human-confirmed shopping acceptance. No server
activation or provider request was performed during this local source task.

## Historical production preparation

Application merge: [43a4426de65e7af8c0730318c329ff1a38f15cee](https://github.com/hamidrezafallahi/luca-dev/commit/43a4426de65e7af8c0730318c329ff1a38f15cee).
[Application operations and release gates](https://github.com/hamidrezafallahi/luca-dev/blob/43a4426de65e7af8c0730318c329ff1a38f15cee/.docs/LUC-MCP-OPERATIONS.md).
Historical infrastructure preparation instructions follow. The live checkpoint below supersedes the original unactivated status; do not rerun fresh setup on the existing installation.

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


For a new host use [server migration and recovery](LUC-MCP-SERVER-MIGRATION.md); for future Studio onboarding use [current handoff](LUC-MCP-PROD-HANDOFF.md).

## Preflight on VPS

Use the existing deployment account at /opt/luca-prod. Confirm Docker Compose >= 2.24.0 (optional env_file support), actual canonical HTTPS origin (example uses lucaloupe.ir; old .env.example uses .com), DNS/TLS, actual running backend tag, and backups/restorability of shop DB, uploads, environment and prior image tags. Do not print .env, full compose config or docker inspect environment. Keep the application image pinned to the successful master build; a merged commit is not proof of deployment. Backend stays bound to loopback, PostgreSQL stays private. Review trusted network membership before exposing MCP.

    cd /opt/luca-prod
    docker compose version
    docker inspect --format '{{.Config.Image}}' shop-backend-prod
    docker compose -p shop -f docker-compose.prod.yml config --quiet
    docker compose -p shop -f docker-compose.prod.yml ps

Merge to master triggers infra deployment (nginx recreation only); it does NOT recreate backend or provision OAuth. Review the isolated PR check before merging. Validate the running nginx with docker exec shop-nginx-prod nginx -t and check the existing storefront/health. Roll back proxy changes via a reviewed revert and the existing deploy process if needed.

## Activate in stages, only after release approval and advisory disposition

1. On the VPS create .env.mcp from .env.mcp.example using umask 077; keep mode 600. Do not overwrite an existing operator file. Keep all switches false until prerequisites are ready. Backend-only env file overrides shared .env. Set actual canonical origin consistently; do not change unrelated domain settings blindly.
2. First public discovery only: set AgentInterface__ProductionEnabled=true and AgentInterface__Enabled=true. Leave identity, service, customer and publishing false. Recreate only backend using the existing immutable tag via ./deploy.sh backend <verified-sha>; it waits for health and recreates nginx. Run the public MCP initialize and tools/list with a real MCP client; verify anonymous reads only, and service/customer remain unavailable.
3. For workload OAuth, provision a distinct ServiceIdentity database on private PostgreSQL with a least-privilege application role and a separate migration role as appropriate. Never reuse the shop database. From an authorized SDK checkout of the exact app commit generate/review the idempotent SQL using the existing t05-service-identity.yml EF commands (ServiceIdentityDbContext, Infrastructure project and Api startup project); apply only to the identity database via protected PostgreSQL credentials, then verify migration history. Review AppDbContext migrations separately. Back up before any live migration. The runtime image has no EF SDK; do not assume startup creates the identity schema.
4. Create two distinct persistent RSA private-key certificates (>=2048 bits, current validity, appropriate signing/encryption usage), PFX files signing.pfx and encryption.pfx under .mcp-secrets/identity. These are not TLS certificates or the Studio approval key. Store passwords only in the backend operator file, not Git or shell history. Set directory/file ownership and permissions so only the operator and actual nonroot backend UID can read as needed; verify the UID with the pinned image and confirm readability without printing bytes. Keep certificate mount read-only; back up keys securely. Set ConnectionStrings__ServiceIdentity and certificate passwords in .env.mcp. Do not generate on every startup.
5. Set ServiceIdentity__Enabled=true, AgentInterface__ServiceEnabled=true and ContentIntegration__Enabled=true together with the production gate. Keep publishing and delegated approval off. Recreate backend at the verified tag. Validate discovery metadata and unauthenticated service denial; provision the workload client with the existing operator entry point (--t05-service-client=create) using a protected temporary environment file passed only to a one-shot backend container (not persisted as provision inputs in the long-running service). Configure exact workload marker and scope articles.read, then test read-only before granting draft/publish. Configure author mapping and signed approval authority as described in app operations. Only enable publication and delegated approval together after approval and reconciliation checks; do not expose Studio signing private key to Luca. Keep frozen four-tool client extensions off. Customer MCP stays disabled unless separately configured with .env.mcp.customer, exact callbacks and consent checks.
6. Confirm the unresolved ImageSharp advisory is fixed or has an explicit authorized release disposition before production activation. Verify legacy consumers and unknown/pending operations before removing any REST route.

## External acceptance

From a workstation, GET /.well-known/oauth-protected-resource/mcp/service and /.well-known/oauth-authorization-server/api/service-identity/ (200 JSON when service enabled); compare canonical resource/issuer URLs. POST initialize to /mcp and check tools/list with MCP SDK. Unauthenticated /mcp/service must be denied (401 with Bearer metadata challenge for valid transport); invalid Origin and unrelated dot-files must remain blocked. Authenticate Studio using client credentials and exact resource, verify discovery and read-only content_health. Draft/signed publication and public readback are a separate explicitly authorized acceptance; no synthetic content on the public store without approval. Record statuses and actual deployed tag, no secrets.

## Rollback

Turn off resource flags and identity/content flags coherently, recreate backend at the known-good tag; revert proxy config if required. Preserve identity data/certificates and existing app data. Never blindly down-migrate, regenerate keys or retry an uncertain publication. Verify storefront and health after rollback. No full production acceptance until real checks pass.
