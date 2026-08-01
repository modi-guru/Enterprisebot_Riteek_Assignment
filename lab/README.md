# Enterprise Bot DevOps Assignment

## Overview

This repository contains my solutions for Parts 4–6 of the Enterprise Bot DevOps assignment.

The assignment involved debugging a broken Helm chart, identifying Kubernetes deployment issues, performing root cause analysis, and documenting the investigation process.

---

# Prerequisites

- Kubernetes cluster (Kind or Minikube)
- kubectl
- Helm v3

---

# Running the Lab

Clone the repository and navigate to the lab directory.

```bash
cd lab
```

Install or upgrade the chart.

```bash
./scenario.sh up
```

Verify the current state.

```bash
./scenario.sh verify
```

To completely remove the environment:

```bash
./scenario.sh reset
```

---

# What I Changed

During the investigation I identified and fixed multiple independent issues in the Helm chart, including:

- Fixed the migration Job configuration.
- Corrected invalid securityContext configuration preventing pods from starting.
- Fixed Metrics resource requests and limits to satisfy namespace policies.
- Corrected Reporter RBAC configuration.
- Investigated Reporter readiness failure using logs, RBAC validation, Helm template rendering and Kubernetes debugging.

A detailed explanation of every defect is available in **FINDINGS.md**.

---

# Resource Requests and Limits

I standardized the application resources as follows:

```yaml
requests:
  cpu: 50m
  memory: 64Mi

limits:
  cpu: 200m
  memory: 128Mi
```

## Why these values?

The original Metrics deployment requested:

- 2 CPU request
- 4 CPU limit

The namespace LimitRange only allowed a maximum CPU limit of **1 core**, causing pod creation to fail.

Since this application is a lightweight debugging workload rather than a production service, I aligned the Metrics deployment with the other services.

Benefits:

- Satisfies namespace admission policies.
- Prevents excessive CPU reservation.
- Keeps scheduling predictable.
- Maintains consistency across workloads.

---

# What I Deliberately Skipped

The final Reporter readiness issue could not be fully resolved within the allotted time.

The investigation confirmed that:

- ServiceAccount existed.
- Role existed.
- RoleBinding existed.
- RBAC permissions were correct.
- Namespace configuration was correct.
- Services and Deployments were correctly configured.

However, Reporter continued returning:

```
parse pod list: unexpected end of JSON input
```

which kept `/healthz` returning HTTP 503.

Rather than making unsupported changes to the Helm chart, I documented the remaining investigation and the next diagnostic steps in **FINDINGS.md**.

### Risk of skipping it

Because Reporter never became Ready:

- Reporter Service had no Ready endpoints.
- `/report` could not return pod information.
- The final verification script continued reporting dependent failures.

---

# Production Improvements

If this were a production deployment, I would additionally:

- Add NetworkPolicies.
- Configure PodDisruptionBudgets.
- Add liveness probes alongside readiness probes.
- Run containers as non-root using images with numeric UIDs.
- Add Prometheus metrics and alerting.
- Add resource recommendations based on real workload profiling.
- Introduce CI/CD validation using:
  - `helm lint`
  - `helm template`
  - `kubeconform`
  - `kubectl apply --dry-run`
- Add automated integration tests before deployment.
- Enable image scanning and policy enforcement.
- Use GitOps (e.g. Argo CD or Flux) for deployments.

---

# How I Used AI

I used ChatGPT as a debugging assistant throughout the assignment.

Specifically, I used AI to:

- Explain Kubernetes errors and event messages.
- Validate my understanding of Helm templates.
- Discuss possible root causes based on logs.
- Review Kubernetes manifests for correctness.
- Improve the wording and structure of the documentation (`FINDINGS.md`, `ANSWERS.md`, and this README).

The reporter issue required significantly more investigation than the other defects. After exhausting my own debugging, I relied heavily on AI as a sounding board to discuss multiple hypotheses, validate my reasoning, and suggest additional diagnostic commands. Despite that, neither I nor the AI could identify a conclusive root cause within the allotted time. Rather than guessing or making unsupported changes, I documented the investigation performed, the evidence collected, and the next debugging steps in `FINDINGS.md`.

All debugging steps, Kubernetes commands, and final code changes were performed and verified manually. AI was used to assist with reasoning and documentation, not to generate or apply changes automatically.

---

# Files Included

- `broken-chart/` — Updated Helm chart
- `FINDINGS.md` — Root cause analysis and debugging process
- `ANSWERS.md` — Written response for Part 5
- `part4-session.log` — Terminal recording of the debugging session
- `README.md` — Setup and implementation notes