# ANSWERS.md

## Q1. Migrating from ingress-nginx to Kubernetes Gateway API

I have not performed a production migration from ingress-nginx to the Kubernetes Gateway API before, so my approach would be to minimize risk by making incremental changes and ensuring I always have a rollback path.

### Proposed Approach

1. **Understand the existing setup**
   - List all ~40 Ingress resources.
   - Identify applications, hostnames, TLS certificates, rewrite rules, authentication, and any NGINX-specific annotations.
   - Note dependencies between services.

2. **Deploy the Gateway API alongside ingress-nginx**
   - Install the Gateway API CRDs and a supported Gateway controller.
   - Keep ingress-nginx running during the migration.
   - Verify the new Gateway independently before routing production traffic.

3. **Migrate gradually**
   - Start with one low-risk application.
   - Create the equivalent Gateway and HTTPRoute resources.
   - Test routing, TLS, health checks, and application functionality.
   - Continue migrating applications in small batches instead of migrating all 40 at once.

4. **Monitor continuously**
   - Monitor application logs, HTTP 4xx/5xx responses, latency, and resource usage.
   - Verify that traffic is reaching the correct backend services.

5. **Rollback plan**
   - If any issue is detected, route traffic back to ingress-nginx.
   - Because both controllers are running during the migration, rollback should be quick and low risk.

### Risks I Expect

- Some NGINX-specific annotations may not have direct Gateway API equivalents.
- TLS configuration or certificate references may be incorrect.
- URL rewrites or path matching behaviour could differ.
- Existing monitoring or dashboards may need updates.
- DNS or load balancer configuration mistakes could temporarily affect routing.

### Why I would use this approach

Since this is infrastructure that serves production traffic, my primary objective would not be to migrate quickly but to migrate safely. I would prefer several small, reversible deployments with continuous monitoring rather than a single large cutover.