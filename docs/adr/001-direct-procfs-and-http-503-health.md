# ADR 001: Direct `/proc` Inspection and HTTP 503 Health Contract

## Status
Accepted

## Context
Compute nodes can suffer silent degradation (memory pressure, high CPU load, DNS latency) before a hard crash. Generic monitoring agents often add heavy dependencies or return HTTP 200 with JSON error payloads that orchestrators ignore.

## Decision
1. Read Linux kernel and network telemetry directly from `/proc/meminfo`, `/proc/loadavg`, `/proc/net/dev`, `dmesg`, and `ss` without external system agents.
2. Enforce a strict `/health` contract returning **HTTP 503 (Service Unavailable)** when memory usage or DNS latency breaches configured thresholds.

## Consequences
* **Positive:** Zero heavy OS dependencies; native compatibility with Kubernetes `readinessProbe` and `livenessProbe`.
* **Trade-off:** Running as `non-root` restricts `dmesg` ring-buffer access, which is handled via graceful fallback (`accessible: false`).
