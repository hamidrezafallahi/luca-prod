# Luca MCP — operational handoff

## Final local closeout — this execution (2026-12-17)

No luca-prod source, Compose, Nginx, env template, script or real operator file was changed by
this execution. The only source change was the luca-dev test-project EF Core Relational 10.0.16
alignment; local build/test results are recorded in the application final handoff. GitHub
workflow successes in the task handoff and the historical live checkpoint below are not live
verification of the current source. One-time probe: Docker CLI present without Engine pipe,
nginx absent, bash.exe present, `T05_TEST_CONNECTION` unset and no 5432 listener;
`scripts/test-mcp-proxy.sh` needs Docker Engine and writes a temporary `.env`, so it was not run.
Operator items (deployed image SHA, image UID/GID, writable checkout keys with encryption and
custody, secrets/certificates/consent and exact client provisioning, Kartik TOMAN/store/
namespace/webhook/ReleaseApproved and an active method, six-route consumer inventory and
original-key reconciliation, publication flags and human-confirmed checkout) remain unchanged
and unexecuted. ImageSharp GHSA-v76p-62qx-wwq2 remains unresolved with no waiver added.
No Git, deploy, remote CI, VPS, provider call or payment occurred in this execution.

## Current local source — 2026-12-17

This section supersedes historical checkpoints below; no live host was inspected.
Application historical baseline: master `2009c81901842582bda8fe71f9e8751c3ff37c1e`;
infrastructure historical baseline: master `abff7cda347e83ff83158c14c82bd1a8f8b7bd6d`.
Current Git metadata was not queried; no branch, commit, push, CI or deployment was performed.

- Existing storefront/admin REST and one in-process MCP server remain. Resources:
  `/mcp`, `/mcp/customer`, `/mcp/service`. Source inventory: 14 + 20 + 21 = 55 tools;
  authorized protocol discovery remains authoritative. Studio is optional.
- All six `/api/content/v2` routes are retired in the app source. Before cutover,
  inventory external consumers and reconcile pending/ambiguous operations with original keys.
  The former integration admin preview/approval has no active HTTP adapter. Ordinary Blogs
  CRUD is not equivalent approval. Migrate any dependent workflow to the existing signed
  delegated approval flow, or explicitly scope a necessary site-admin workflow before deploying.
  Shared handlers, ownership, approval, audit, idempotency and migrations remain intact.
- Compose now loads optional `.env.payments` only into backend, after `.env.mcp`, and mounts
  persistent writable checkout keys only there. OAuth certificate mount remains read-only.
  No new service or named volume. `.env.mcp.example` sets the checkout key directory;
  `.env.payments.example` defaults to test/unapproved. Real operator files were untouched.
- `.env.example` now uses blank credential slots and explicit image/database placeholders,
  with canonical `lucaloupe.ir`. Never overwrite real operator configuration with this template.
- Nginx retains existing MCP/OAuth/consent routing. API and frontend proxy locations disable
  proxy caching and use `mcp_safe` access logs without query/Referer. Authorization, Origin,
  transport headers and raw webhook bytes retain default proxy forwarding. This is access-log
  minimization, not proof that application/error logs are redacted.
- Multi-provider resolver, Kartik and bank adapters remain unchanged. Set merchant secrets only
  in backend `.env.payments` (mode 600). Verify TOMAN currency, matching live store, namespace,
  callback `https://lucaloupe.ir/fa/payment`, fee payer and signed webhook
  `https://lucaloupe.ir/api/payments/webhooks/kartik` before approving and activating a method.
  ReleaseApproved and an active method are both required; human checkout/payment confirmation remains.
- Prepare checkout-key ownership and encrypted backup/restore before any backend recreation;
  see [migration](LUC-MCP-SERVER-MIGRATION.md) and [configuration](LUC-MCP-PROD-01.md).
  `deploy.sh` already reads Compose when recreating backend; no deployment-script rewrite is needed.
  Infrastructure-only nginx recreation does not apply backend env or mounts.
- Release still needs actual image verification, secrets/certificates/consent configuration,
  exact customer callback registration, publication authority/flags and separately authorized
  article/payment acceptance. ImageSharp GHSA-v76p-62qx-wwq2 remains unresolved; no new waiver.

Local validation is recorded in the application `.docs/LUC-MCP-FINAL-HANDOFF.md`.
Earlier same-day `docker compose -f docker-compose.prod.yml config --quiet` passed (exit 0)
and is not repeated here: this continuation changed no Compose/Nginx/env templates.
Static recheck still shows backend-only payment injection/key mount and blank Kartik secret
slots in `.env.payments.example`. Docker Engine's Linux named pipe remains absent; nginx
runtime/proxy smoke (`scripts/test-mcp-proxy.sh`) and PostgreSQL-backed protected MCP tests
were not run (`T05_TEST_CONNECTION` unset, no local port 5432). No frontend/payment code
change, provider call, schema migration, Git, deploy or live host change. The app plugin
cache `C:\fallahi\luca-dev\.codex\plugins\cache` was inspected (no reparse points) and deleted;
agent definitions and standards were kept. Historical server/CI evidence below is not
validation of these local changes.

## Historical operational handoff — 2026-12-13

Repositories:
- [luca-dev](https://github.com/hamidrezafallahi/luca-dev), app PR #4 merged; running image tag 43a4426de65e7af8c0730318c329ff1a38f15cee.
- [luca-prod](https://github.com/hamidrezafallahi/luca-prod), infrastructure master; check actual deployed SHA.
- [Studio](https://github.com/hamidrezafallahi/Studio), PR #4 merged at fcd3ed68ba2e6d7b3f45d236310198a3657c6b48; not deployed.

Read [server migration and recovery](LUC-MCP-SERVER-MIGRATION.md), [production configuration](LUC-MCP-PROD-01.md), and pinned [app operations](https://github.com/hamidrezafallahi/luca-dev/blob/43a4426de65e7af8c0730318c329ff1a38f15cee/.docs/LUC-MCP-OPERATIONS.md) / [final handoff](https://github.com/hamidrezafallahi/luca-dev/blob/43a4426de65e7af8c0730318c329ff1a38f15cee/.docs/LUC-MCP-FINAL-HANDOFF.md). Do not restart completed implementation or unrelated tests.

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


## Operational inventory

- Canonical https://lucaloupe.ir/, /opt/luca-prod, Compose project shop v5.6.0; backend loopback, postgres private. Nginx exact routes. External metadata both 200 and anonymous protected challenge 401 (2026-12-13).
- LucaServiceIdentityDb owner postgres; dedicated non-superuser luca_mcp_identity CONNECT, schema USAGE, DML on 4 OpenIddict tables. Migration 20261211081706_InitialServiceIdentity; SQL /root/service-identity.sql SHA256 04db32fd26de8b661695e40536daba7e5afcabede88585d551b0606e59b02eaf, verified original artifact 16621925516.
- Separate RSA3072 OAuth PFX under .mcp-secrets/identity, mount /run/luca-identity:ro, root:1654 and files 440 (actual backend UID/GID 1654); passwords in .env.mcp root 600.
- Both OAuth client secrets exist on host at .mcp-secrets/studio_mcp_readonly.secret and .mcp-secrets/studio_mcp.secret (600 root:root). Restore rather than silently regenerate; secure transfer writer secret into Studio Vault when onboarding.
- Approval pair currently staged in /root/studio-luca-approval/ (0700), approval.pem (0400 root), approval-public.pem (0644). Private key belongs to future Studio worker, not Luca container. Back up separately; move securely to actual Studio host and mount only in worker at connection-specific path with worker UID, mode 0400. No secrets in Git/chat.

## Deferred handoff — when Studio is deployed (or another compatible authorized client is chosen)

1. Use existing Studio MCP profile content-article-mcp-v1 with exact origin https://lucaloupe.ir and resource https://lucaloupe.ir/mcp/service; provision connection through owner workflow, secret in Vault. Bind exact workspace/brand/connection/client/origin/resource and public origin in operator destination/authority metadata. See Studio docs/implementation/T05-KEY-EGRESS.md; enforce TLS and controlled egress, no REST fallback. Register worker-only key mount with real UID, no API key mount.
2. Keep publication/delegated flags off until the client and approval custody are ready and owner authorizes activation. Verify writer token and exact four tools (content_health, get_operation_status, create_article_draft, publish_article) without dispatching writes. Verify author configured, profile, client/resource and current scopes. Once authorized, enable publish/delegated together, keep independent delegated requirement and optional extensions off, confirm content_health signed_v1, correct key ID and readiness. No fabricated approvals.
3. Only explicitly approved real content: draft, human approval, signed publish, reconcile ledger with original operation keys, no duplicate, public article readback. Never retry ambiguous outcomes with new keys. Thumbnail/media is separate and not supported by frozen Studio profile. Restore/backup drill remains operational work. Keep customer/payment disabled unless independently approved.
4. Legacy REST RETAIN/FREEZE/DEPRECATE until consumer inventory, pending/unknown operations reconciled and admin route replacement verified; never delete shared handlers, migrations/ledger or ordinary REST prematurely.

No SSH capability assumed. Owner executes real server commands, one stage at a time; no credential dumps. No claim of full production publishing acceptance. Reference CI: Luca 3/3 (125 backend tests); Studio 5/5 at f4a3164, cross-runtime 48986316989, isolated Docker 48986316898; Luca deployment 49071203861 and infra test 49071450555 passed.

## LUC-MCP-17 — Customer activation preparation (2026-12-13)

The application already implements the 15-tool customer profile and authorization-code + S256 PKCE flow. Production Compose already supplies separate backend and frontend env files and the proxy routes the customer resource to the backend. The existing consent bridge remains at /auth/agent-consent. This candidate minimizes edge access logs for MCP/OAuth and that consent route: log method, normalized path, protocol, status and byte count without query or Referer, preserve the original upstream request. Synthetic proxy CI must pass before any authorized ingress rollout. This is access-log minimization only, not a claim that upstream/error logs or all telemetry are redacted; review those separately before live authorization.

Activation is blocked until an actual compatible MCP client and its exact HTTPS callback are selected, the current deployed images and infrastructure are verified, and release/risk approval covers customer data. No dynamic registration, localhost callback, or invented client ID. Start with a dedicated public customer-client-* ID and customer.profile.read only; additional address/order/cart read grants and cart.write require separate explicit consent and registration permissions. No payment or checkout scope. Do not copy the existing Studio workload credentials.

Operator preflight (read-only; run in /opt/luca-prod):

    git rev-parse HEAD
    docker inspect --format '{{.Name}} {{.Config.Image}} {{.State.Health.Status}}' shop-backend-prod shop-frontend-prod shop-postgres-prod
    docker exec shop-nginx-prod nginx -t
    docker compose -p shop -f docker-compose.prod.yml config --quiet

Never print full container environments or resolved Compose config. After approved ingress rollout, set the exact HTTPS consent origin and issuer, create the frontend-only .env.mcp.customer from its example with a protected random >=32-byte secret, preserve all existing backend workload settings, and provision a new public client through the reviewed --luca-customer-client=create operator entry point with exact callback, explicit marker and minimum scope. Provisioning requires CustomerEnabled and ServiceIdentity Enabled in the one-shot process; the running service can remain disabled until setup is complete. Use direct exec-form entrypoint (dotnet Api.dll), not shell export of hyphenated client marker names. Check the actual running image tag and approved backup before restarting either service. Do not overwrite .env.mcp or regenerate existing OAuth certificates. Set backend CustomerEnabled only after prerequisites; recreate services via approved operator procedure, with health checks and proxy validation.

Acceptance: exact discovery/401 challenge, real compatible client authorization with state and S256, browser login/consent/deny and exact callback, token exchange and scoped own-profile call, grant revocation and rejection of subsequent calls. Verify public/workload profiles unaffected. In isolated staging, additionally verify cart revision conflicts, ownership, clear-cart human confirmation and no payment/order side effects before allowing broader scopes. Never use another customer's account or real cart for synthetic tests. On failure disable customer resource, preserve other resources, revoke grants/client while provisioning configuration remains available, and remove frontend-only consent configuration if necessary under operator control. No live activation, provisioning or deploy performed by this candidate.

### LUC-MCP-17C — first public customer client (operator candidate)

Luca source has subsequently merged LUC-PAY-05 at `68da93a3ecef22eadcab4208d7441670b53528ba`, adding `customer.payments.read` and `customer.checkout.prepare`. The first customer pilot deliberately excludes both, as well as address, order and cart scopes. The operator helper hardcodes `customer.profile.read` only. It does not activate the endpoint, persist an allowlist marker, issue tokens or create a client secret. Confirm release/advisory disposition, identity backup, approved ingress rollout and actual compatible public client (authorization code + S256, explicit resource, registered exact HTTPS redirect) before executing the write. Do not run during a concurrent deploy or edit of operator configuration. The approved backend SHA must identify the reviewed, currently healthy deployed image, not merely the latest source commit. The input check does not prove callback ownership or client compatibility.

From the reviewed checkout at /opt/luca-prod, replace the three placeholders with operator-confirmed values (the callback is public metadata, not a credential):

```bash
bash scripts/provision-customer-mcp.sh --validate '<customer-client-id>' '<exact-https-callback>' '<approved-backend-sha>'
# Only after operator authorization and the prerequisites above:
bash scripts/provision-customer-mcp.sh --create '<customer-client-id>' '<exact-https-callback>' '<approved-backend-sha>'
```

The helper validates inputs, checks the healthy running image, current disabled customer flag and canonical issuer, checks that the Compose image resolves to the same image ID, and invokes the reviewed one-shot CLI with transient command-line configuration. It does not print resolved configuration or secrets. Do not repeat creation if the outcome is uncertain; inspect the persisted client/grant metadata first. A successful one-shot exit is not evidence of browser consent or MCP access. Record only the approved client ID, exact redirect, scope, image SHA and sanitized result. Keep CustomerEnabled=false and do not persist a runtime marker until stage 17D is authorized. Offline CI verifies input handling only; it does not provision a real or synthetic identity store. No live registration, merge or deployment has been executed by this candidate.
