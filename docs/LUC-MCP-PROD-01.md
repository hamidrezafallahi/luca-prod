# LUC-MCP-PROD-01 — controlled production configuration

Application merge: [43a4426de65e7af8c0730318c329ff1a38f15cee](https://github.com/hamidrezafallahi/luca-dev/commit/43a4426de65e7af8c0730318c329ff1a38f15cee).
[Application operations and release gates](https://github.com/hamidrezafallahi/luca-dev/blob/43a4426de65e7af8c0730318c329ff1a38f15cee/.docs/LUC-MCP-OPERATIONS.md).
This PR prepares infrastructure; it does not enable MCP, provision secrets, migrate live databases or accept production risks.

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
