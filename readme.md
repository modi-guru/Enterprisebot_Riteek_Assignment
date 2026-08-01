# DevOps / Platform Engineer Take-Home Assignment

This repository contains my submission for the Enterprise Bot DevOps / Platform Engineer take-home assignment.
The application is packaged using a multi-stage Docker build and runs as a non-root user.

## Repository Structure

```text
.
├── setup.sh
├── README.md
├── ANSWERS.md
├── service/
├── chart/
└── lab/
```

---

# Prerequisites

The following tools must be installed:

- Docker
- kind
- kubectl
- Helm

---

# Setup

Run the entire deployment using:

```bash
chmod +x setup.sh
./setup.sh
```

The script performs the following:

- Creates (or reuses) a Kind cluster named `demo`
- Installs the ingress-nginx controller
- Builds the Docker image
- Loads the image into the Kind cluster
- Creates the `demo` namespace
- Deploys the Helm chart as release `demo`
- Waits until the application is ready

The script is idempotent and can be executed multiple times safely.

---

# Verify the Deployment

Verify the deployed resources:

```bash
kubectl get pods -n demo
kubectl get svc -n demo
kubectl get ingress -n demo
```

If `demo.local` does not resolve, ensure the following entry exists in `/etc/hosts`:

```text
127.0.0.1 demo.local
```

If you prefer not to modify `/etc/hosts`, you can verify the application by port-forwarding the service:

```bash
kubectl port-forward svc/demo 8080:8080 -n demo
```

Then access:

```bash
curl http://localhost:8080/
curl http://localhost:8080/healthz
```

Otherwise, after configuring `/etc/hosts`, verify through the Ingress:

```bash
curl http://demo.local/
curl http://demo.local/healthz
```

---

# Resource Requests and Limits

| Resource | Value |
|----------|-------|
| CPU Request | 100m |
| CPU Limit | 250m |
| Memory Request | 128Mi |
| Memory Limit | 256Mi |

### Why these values?

The application is a lightweight Flask HTTP service that performs no CPU-intensive work or persistent storage operations. The selected values provide sufficient resources while preventing unnecessary resource consumption.

---

# Deliberately Skipped

The following improvements were intentionally left out to keep the implementation aligned with the assignment scope.

- HTTPS/TLS configuration
- Horizontal Pod Autoscaler (HPA)
- Network Policies
- PodDisruptionBudget
- Security Context hardening beyond running as a non-root user
- Monitoring and logging integration

### Risk

These omissions are acceptable for a local development environment but would be required for a production deployment.

---

# Production Improvements

For a production deployment I would additionally implement:

- Image scanning (Trivy)
- CI/CD using GitHub Actions or GitLab CI
- TLS with cert-manager
- Horizontal Pod Autoscaler
- PodDisruptionBudget
- Network Policies
- Prometheus metrics
- Structured application logging
- Image digest pinning
- Secrets management using Kubernetes Secrets or an external secret manager

---

## Bonus

A GitHub Actions workflow is included that:

- Lints the Helm chart
- Builds the Docker image
- Scans the image using Trivy
- Fails the workflow if HIGH or CRITICAL vulnerabilities are detected

 --- The workflow is configured to fail when Trivy detects HIGH or CRITICAL vulnerabilities, as required by the assignment.
----At the time of submission, the pinned upstream Python base image contains known Debian OS vulnerabilities. Consequently, Trivy reports vulnerabilities originating from the base image rather than from the application code.

# How I Used AI

- Generated the initial Flask application for Part 1.
- Reviewed and validated the Helm chart templates and Kubernetes manifests.
- Polished the wording and structure of the `README.md`.
- Reviewed the `setup.sh` script for idempotency and overall implementation.

All code was reviewed, tested, and modified where necessary before being included in the final submission. I manually verified the Docker image, Helm deployment, Kubernetes resources, and overall application behavior, and I am comfortable explaining every part of the solution during a follow-up discussion.