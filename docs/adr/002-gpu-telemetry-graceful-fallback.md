# ADR 002: GPU-Aware Telemetry with Graceful Fallback and Hardware Fixtures

## Status
Accepted

## Context
AI compute clusters run mixed workloads across GPU-enabled nodes (e.g., NVIDIA RTX/A100/H100) and CPU-only nodes (CI/CD runners, AWS Free Tier, control planes).

## Decision
1. Implement an `nvidia-smi` CSV collector decoupled from its parser (`agent/collectors/gpu.py`).
2. Return `gpu.available = false` gracefully when `nvidia-smi` is absent, without failing `/health` or `/metrics`.
3. Validate the parser in CI using real idle and load CSV fixtures captured from an **NVIDIA RTX 2000 Ada Generation** (`tests/fixtures/`).

## Consequences
* **Positive:** 100% portable across GPU and CPU-only environments; deterministic CI testing without requiring GPU runners.
* **Trade-off:** Relies on `nvidia-smi` CLI output format rather than direct NVML C bindings (`pynvml`).
