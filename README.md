# Compute Node Guardian

[![CI - Compute Node Guardian](https://github.com/profalexandretolentino/compute-node-guardian/actions/workflows/ci.yml/badge.svg)](https://github.com/profalexandretolentino/compute-node-guardian/actions/workflows/ci.yml)

**Languages:** **English** | [Português (BR)](README.pt-BR.md) | [日本語](README.ja.md)

Lightweight, production-grade Linux node health and telemetry agent built for compute and AI infrastructure. Inspects kernel metrics, networking, and NVIDIA GPUs directly from the host, exposes Prometheus/Grafana observability, proves Kubernetes `OOMKilled` self-healing, and deploys immutably on AWS via Terraform.

---

## System Architecture

```mermaid
flowchart LR
    subgraph Host["Linux Compute Node"]
        PROC["/proc & ss<br/>(RAM, CPU, Net, DNS)"]
        GPU["nvidia-smi<br/>(RTX 2000 Ada / Fallback)"]
    end

    subgraph Agent["Compute Node Guardian (Docker non-root UID 10001)"]
        API["FastAPI Service<br/>/health (HTTP 503) | /status | /metrics"]
    end

    subgraph Obs["Observability as Code"]
        PROM["Prometheus<br/>(Scrape 5s)"]
        GRAF["Grafana<br/>(Provisioned Dashboard)"]
    end

    subgraph Deploy["Orchestration & Cloud"]
        K8S["Kubernetes kind (3 Nodes)<br/>DaemonSet + Service (OOM Recovery)"]
        AWS["AWS EC2 (us-east-2)<br/>Terraform VPC + SG /32 (No SSH)"]
    end

    PROC --> API
    GPU --> API
    API --> PROM --> GRAF
    API -.-> K8S
    API -.-> AWS
```

### Repository Layout

```text
compute-node-guardian/
├── agent/                  # FastAPI service + direct /proc, network & GPU collectors
├── monitoring/             # Prometheus scrape config & Grafana Dashboard-as-Code
├── k8s/                    # Multi-node kind config, hardened DaemonSet & Service
├── infra/terraform/        # Isolated AWS VPC, /32 Security Group & immutable EC2 (no SSH)
├── docs/adr/               # Architecture Decision Records (ADRs 001–004)
├── tests/                  # Pytest suite + real NVIDIA RTX 2000 Ada CSV fixtures
└── .github/workflows/      # CI pipeline (Pytest + Docker multi-stage + Terraform validate)
```

---

## Key Engineering Capabilities

* **Direct Kernel & Network Inspection:** Reads `/proc/meminfo`, `/proc/loadavg`, `/proc/net/dev`, `dmesg`, and `ss` directly—returning **HTTP 503** on `/health` when memory or DNS thresholds are breached.
* **GPU-Aware with Graceful Fallback:** Parses `nvidia-smi` CSV telemetry and degrades cleanly (`gpu.available = false`) on CPU-only nodes (CI runners, AWS Free Tier).
* **Container Hardening:** Multi-stage `python:3.12-slim` image running as `non-root` (`UID 10001`, `allowPrivilegeEscalation: false`).
* **Observability as Code:** Native `/metrics` Prometheus endpoint and auto-provisioned Grafana dashboard via Docker Compose.
* **Immutable Cloud IaC:** AWS VPC + EC2 Ubuntu 24.04 bootstrapped via `user_data` (`cloud-init`), keeping **SSH (port 22) closed** and restricting port `8000` to the operator's IP (`/32`).

---

## Real Engineering Proofs & Benchmarks

### 1. Kubernetes Chaos & Self-Healing (`kind` 3-Node Cluster, `DaemonSet`)

Forced real memory exhaustion on `PID 1` via feature-flagged `/chaos/oom` (`ENABLE_CHAOS=true` in lab only) against a `128Mi` container limit:

| Metric | Observed Result | SRE Interpretation |
| :--- | :--- | :--- |
| **Termination Reason** | `OOMKilled` (`Exit Code 137`) | Linux cgroup OOM killer terminated the container cleanly. |
| **Container Restart Time** | **`~1s`** (`00:11:51Z` → `00:11:52Z`) | Kubelet recreated the container almost immediately. |
| **Real Recovery Time** | **`32.72s`** (until `/health` HTTP 200) | True service recovery including readiness probe stabilization. |
| **Cluster Availability** | **`up == 1`** continuously in Grafana | Remaining 2 DaemonSet Pods served traffic via Service during recovery. |

### 2. Local (WSL2 / `kind`) vs. Cloud (AWS EC2 `t3.micro` — `us-east-2`)

| Metric | Local (WSL2 / `kind`) | AWS EC2 (`t3.micro`, `us-east-2`) |
| :--- | :--- | :--- |
| **DNS Latency (`cloudflare.com`)** | `3.35 ms` – `15 ms` | **`0.75 ms` – `1.01 ms`** |
| **Host RAM Total / Used** | Shared host (`~21%` – `29.8%`) | `909.46 MB` (`48.45%` used) |
| **Security Posture** | `non-root` (`UID 10001`), `dmesg` restricted | `non-root` (`UID 10001`), **no SSH (port 22)**, `/32` SG |
| **GPU Telemetry** | Graceful fallback (`available: false`) | Graceful fallback (`available: false`) |
| **Provisioning & FinOps** | Local `docker` / `kind` | Terraform + `user_data` (~3 min) + `terraform destroy` (`$0`) |

### 3. Hardware GPU Telemetry Fixtures (`NVIDIA RTX 2000 Ada Generation`)

Captured on real hardware (Driver `596.71`, PCIe `00000000:02:00.0`) and validated in CI via `pytest`:

| Metric | Idle | WebGL Load (5 samples) |
| :--- | :--- | :--- |
| **GPU Utilization** | `0%` | **`51% – 54%`** (avg `52.2%`) |
| **P-State / PCIe Link** | `P8` / `Gen 1` | **`P5` / `Gen 2`** |
| **Power Draw (Limit `70W`)** | `5.59 W` | **`15.17 W – 15.23 W`** |
| **Temperature / VRAM** | `29 °C` / `1214 MiB` | **`32–33 °C`** / **`1262 MiB`** (of `16380 MiB`) |

---

## Quickstart

### Run Tests Locally

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r agent/requirements.txt
python -m pytest -v
```

### Run Observability Stack (Agent + Prometheus + Grafana)

```bash
docker compose up --build -d
# Agent:      http://localhost:8000/status | /health | /metrics
# Prometheus: http://localhost:9090
# Grafana:    http://localhost:3000 (admin / admin)
```

### Provision on AWS with Terraform

```bash
cd infra/terraform
MY_IP=$(curl -s https://checkip.amazonaws.com)
terraform init
terraform plan -var="allowed_cidr=${MY_IP}/32"
terraform apply -var="allowed_cidr=${MY_IP}/32"

# Tear down to keep FinOps cost at $0:
terraform destroy -var="allowed_cidr=${MY_IP}/32"
```

---

## Architecture Decision Records (ADRs)

* [ADR 001: Direct `/proc` Inspection and HTTP 503 Health Contract](docs/adr/001-direct-procfs-and-http-503-health.md)
* [ADR 002: GPU-Aware Telemetry with Graceful Fallback and Hardware Fixtures](docs/adr/002-gpu-telemetry-graceful-fallback.md)
* [ADR 003: Hardened Kubernetes DaemonSet and OOM Recovery Validation](docs/adr/003-daemonset-hardening-and-oom-recovery.md)
* [ADR 004: Immutable AWS EC2 Provisioning (No SSH) and `us-east-2` Region](docs/adr/004-immutable-aws-ec2-and-scp-region.md)