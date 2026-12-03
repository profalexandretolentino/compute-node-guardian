# ADR 003: Hardened Kubernetes DaemonSet and OOM Recovery Validation

## Status
Accepted

## Context
A node health agent must run on every node in a cluster (including the control plane), follow least-privilege security, and prove resilience under memory exhaustion.

## Decision
1. Package the agent in a multi-stage `python:3.12-slim` image running as `non-root` (`UID 10001`, `allowPrivilegeEscalation: false`).
2. Deploy as a Kubernetes `DaemonSet` with `control-plane` tolerations and strict memory limits (`128Mi`).
3. Validate self-healing via a feature-flagged `/chaos/oom` endpoint (`ENABLE_CHAOS=false` by default) to trigger real `OOMKilled` (`Exit Code 137`) on `PID 1`.

## Consequences
* **Positive:** Proved 1 Pod per node across a 3-node `kind` cluster, `Restart Time ~1s`, `Recovery Time 32.72s`, and continuous `up == 1` availability via the Service.
* **Trade-off:** Requires explicit `ENABLE_CHAOS=true` override only in non-production chaos labs.
