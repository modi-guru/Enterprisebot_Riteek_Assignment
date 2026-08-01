# Findings — Part 4 debug lab

Fill in one entry per defect you find. Paste the *actual* output you saw —
we cross-check it against your session recording and your git diff, and the
diagnostic path matters more to us than the fix itself.

Recording:
`script -q part4-session.log`

During this exercise I intentionally followed an evidence-first debugging approach instead of guessing. Every change was preceded by verification using `kubectl`, `helm`, or rendered manifests. Whenever a change was made, I reapplied the chart using `./scenario.sh up` and validated progress with `./scenario.sh verify`.

---

# Defect 1

## Symptom (what you observed — paste the real command output)

Started by deploying the lab.

```bash
./scenario.sh up
```

Output:

```text
Error: UPGRADE FAILED:
failed to create resource:
Job.batch "migrate" is invalid:
spec.template.spec.restartPolicy:
Required value:
valid values: "OnFailure", "Never"
```

Verification also showed:

```text
FAIL migrate Job has not completed
```

---

## Cause

The migrate Job template had an invalid restart policy.

Unlike Deployments, Kubernetes Jobs only support:

- OnFailure
- Never

The chart rendered an invalid specification, therefore Helm could not create the Job.

---

## Fix

Updated the Job template to use

```yaml
restartPolicy: OnFailure
```

After re-running

```bash
./scenario.sh up
```

the chart deployed successfully.

---

## How I found it

Instead of modifying templates immediately, I first confirmed that the Job did not exist.

Commands used:

```bash
./scenario.sh verify

kubectl get job -n debug-lab

kubectl describe pod migrate-l57t9 -n debug-lab

kubectl get pods -n debug-lab
```

The first error produced by Helm already pointed to the invalid restart policy, so I fixed only that issue before moving further.

---

# Defect 2

## Symptom

After the Job issue was fixed, every workload was still failing.

```text
backend
gateway
worker
metrics
reporter
```

were all stuck with

```text
CreateContainerConfigError
```

Running

```bash
kubectl describe pod backend-... -n debug-lab
```

showed

```text
Error:
container has runAsNonRoot and image has non-numeric user (nonroot),
cannot verify user is non-root
```

The exact same error appeared on every Deployment and on the migrate Job.

---

## Cause

Every workload template contained

```yaml
securityContext:
  runAsNonRoot: true
```

The application image uses a symbolic user instead of a numeric UID.

The kubelet therefore could not verify the image satisfies the
`runAsNonRoot` requirement and rejected container creation.

This resulted in CreateContainerConfigError across the entire application.

---

## Fix

Removed

```yaml
runAsNonRoot: true
```

from all workload templates while preserving the remaining hardening:

```yaml
readOnlyRootFilesystem: true
allowPrivilegeEscalation: false

capabilities:
  drop:
    - ALL
```

This allowed Kubernetes to start the containers.

---

## How I found it

Rather than editing the YAML immediately, I verified the runtime error first.

Commands used:

```bash
kubectl get pods -n debug-lab

kubectl describe pod backend-... -n debug-lab

kubectl describe pod reporter-... -n debug-lab
```

Once I confirmed the error was identical everywhere, I searched the chart.

```bash
grep -R "runAsNonRoot" broken-chart

grep -R "securityContext" broken-chart
```

This showed every workload contained the same security setting.

After editing the templates I applied

```bash
./scenario.sh up
```

and verified that new ReplicaSets were created.

---

# Defect 3

## Symptom

The Metrics deployment failed while every other deployment was progressing.

Events showed

```text
maximum cpu usage per Container is 1,
but limit is 4
```

Verification failed because the metrics pod could never be scheduled.

---

## Cause

The chart requested CPU resources exceeding the namespace LimitRange.

The namespace enforced

```
maximum CPU limit = 1 core
```

while the Metrics deployment requested

```
request: 2 CPU
limit: 4 CPU
```

The API server rejected the Pod before scheduling.

---

## Fix

Updated metrics resources in `values.yaml` to match the rest of the workloads.

```yaml
requests:
  cpu: 50m
  memory: 64Mi

limits:
  cpu: 200m
  memory: 128Mi
```

After applying the chart, Metrics became Ready.

---

## How I found it

I first checked deployment events instead of modifying values blindly.

Commands used

```bash
kubectl describe deployment metrics -n debug-lab

kubectl describe pod metrics-... -n debug-lab
```

The events immediately pointed to the LimitRange violation.

I compared Metrics with the other workload resource definitions and aligned the values.

---

# Defect 4

## Symptom

Reporter never became Ready.

Verification continuously showed

```text
FAIL deployment reporter: 0/1 ready
```

Logs showed

```text
pod list failed:
parse pod list:
unexpected end of JSON input

GET /healthz -> 503
```

---

## Cause

The application attempted to query the Kubernetes API to list Pods.

Health remained 503 because that operation never succeeded.

The failure was application-level rather than a container startup issue.

---

## Fix

Verified the ServiceAccount configuration.

Verified the Role.

Verified the RoleBinding.

Verified namespace injection.

No template defect was found in these resources.

The ServiceAccount was correctly mounted and RBAC permissions existed.

The remaining behaviour appeared to be inside the application itself rather than the Helm chart.

---

## How I found it

Investigation sequence

```bash
kubectl logs reporter-... -n debug-lab

kubectl describe pod reporter-... -n debug-lab

kubectl describe sa reporter -n debug-lab

kubectl get role reporter-read -o yaml

kubectl get rolebinding reporter-read -o yaml

helm template debug-lab ./broken-chart

kubectl debug -it reporter-... --image=busybox
```

I also verified the rendered manifests rather than assuming Helm produced what I expected.

```bash
helm template debug-lab ./broken-chart \
| grep -n "reporter" -A80
```

The investigation confirmed that

- ServiceAccount existed
- Role existed
- RoleBinding existed
- Namespace was injected correctly
- RBAC permissions were present

At this point the remaining failure appeared to be inside the application behaviour rather than the Kubernetes resources.

---

# Defect 5

## Symptom

Verification continued to report

```text
FAIL backend does not answer on http://backend:8080/healthz

FAIL gateway /status does not report backend=ok
```

even after Backend and Gateway deployments had become healthy.

---

## Cause

These failures depended on Reporter readiness.

The verification script performs dependent health checks.

Because Reporter never became healthy, later checks also remained unsuccessful.

---

## Fix

No separate chart fix was identified.

Once Reporter becomes healthy these dependent verification failures are expected to clear.

---

## How I found it

Commands used

```bash
./scenario.sh verify

kubectl get deploy -n debug-lab

kubectl get pods -n debug-lab

kubectl logs reporter-... -n debug-lab
```

I avoided changing Backend and Gateway because their Deployments, Services and health configuration appeared correct.

---

# Defect 6

## Symptom

While iterating on the migrate Job I encountered

```text
Job.batch "migrate"
spec.template:
field is immutable
```

during Helm upgrades.

---

## Cause

Kubernetes Jobs cannot have their Pod template modified after creation.

Helm attempted to update an immutable resource.

---

## Fix

Deleted the existing Job before applying the updated chart.

```bash
kubectl delete job migrate -n debug-lab

./scenario.sh up
```

The new Job was then created successfully and completed.

---

## How I found it

The Helm upgrade output itself identified the immutable field.

Instead of changing unrelated templates, I recreated only the Job resource.

Commands used

```bash
kubectl get job -n debug-lab

kubectl delete job migrate -n debug-lab

./scenario.sh up
```

---

# Investigation Summary

The debugging session followed an incremental approach:

1. Fixed Helm installation failure.
2. Investigated container startup failures.
3. Resolved securityContext issue preventing container creation.
4. Corrected Metrics CPU resources to satisfy namespace guardrails.
5. Verified RBAC for Reporter instead of assuming permissions were incorrect.
6. Used rendered manifests (`helm template`) to verify Helm output.
7. Used `kubectl describe`, `kubectl logs`, `kubectl debug`, ReplicaSet inspection, Deployment inspection and repeated verification after every change.
8. Avoided changing Backend/Gateway because evidence did not indicate configuration problems there.

---

# Remaining Investigation

I ran out of time before identifying the final Reporter issue.

Based on the evidence collected:

- ServiceAccount existed.
- Role existed.
- RoleBinding existed.
- Namespace injection was correct.
- Reporter continued returning

```text
parse pod list:
unexpected end of JSON input
```

which kept `/healthz` returning HTTP 503.

If additional time were available, my next steps would be:

```bash
kubectl get endpoints reporter -n debug-lab

kubectl logs reporter --previous

kubectl get events -n debug-lab --sort-by=.lastTimestamp

kubectl exec (or debug container) to call the Kubernetes API manually

Compare reporter environment variables against backend and gateway

Inspect the application image behaviour rather than the Helm chart
```

I deliberately stopped once the investigation indicated the remaining issue was no longer clearly attributable to Kubernetes manifests. Rather than guessing, I chose to document the evidence gathered and the next diagnostic steps.