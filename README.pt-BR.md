# Compute Node Guardian

[![CI - Compute Node Guardian](https://github.com/profalexandretolentino/compute-node-guardian/actions/workflows/ci.yml/badge.svg)](https://github.com/profalexandretolentino/compute-node-guardian/actions/workflows/ci.yml)

**Idiomas:** [English](README.md) | **Português (BR)** | [日本語](README.ja.md)

Agente leve de saúde e telemetria para nós Linux focado em infraestrutura de computação e IA. Inspeciona métricas do kernel, rede e GPUs NVIDIA diretamente do host, integra observabilidade com Prometheus/Grafana, comprova autorrecuperação de `OOMKilled` no Kubernetes e sobe de forma imutável na AWS via Terraform.

---

## Arquitetura do Sistema

```mermaid
flowchart LR
    subgraph Host["Nó de Computação Linux"]
        PROC["/proc & ss<br/>(RAM, CPU, Rede, DNS)"]
        GPU["nvidia-smi<br/>(RTX 2000 Ada / Fallback)"]
    end

    subgraph Agent["Compute Node Guardian (Docker non-root UID 10001)"]
        API["Serviço FastAPI<br/>/health (HTTP 503) | /status | /metrics"]
    end

    subgraph Obs["Observabilidade como Código"]
        PROM["Prometheus<br/>(Scrape 5s)"]
        GRAF["Grafana<br/>(Dashboard Provisionado)"]
    end

    subgraph Deploy["Orquestração & Nuvem"]
        K8S["Kubernetes kind (3 Nós)<br/>DaemonSet + Service (OOM Recovery)"]
        AWS["AWS EC2 (us-east-2)<br/>Terraform VPC + SG /32 (Sem SSH)"]
    end

    PROC --> API
    GPU --> API
    API --> PROM --> GRAF
    API -.-> K8S
    API -.-> AWS
```

---

## Principais Capacidades

* **Inspeção Direta de Kernel e Rede:** Lê `/proc/meminfo`, `/proc/loadavg`, `/proc/net/dev`, `dmesg` e `ss`, retornando **HTTP 503** no `/health` quando a RAM ou a latência DNS cruzam limiares críticos.
* **Telemetria GPU com Fallback Gracioso:** Coleta CSV via `nvidia-smi` (validado em CI com *fixtures* reais de uma **NVIDIA RTX 2000 Ada**) e degrada de forma limpa em nós sem GPU.
* **Container Hardening:** Imagem *multi-stage* `python:3.12-slim` rodando como usuário `non-root` (`UID 10001`).
* **Observabilidade como Código:** Endpoint `/metrics` para Prometheus e dashboard Grafana provisionados automaticamente via Docker Compose.
* **IaC Imutável na AWS:** VPC isolada + EC2 Ubuntu 24.04 com bootstrap via `user_data` (**sem porta 22/SSH aberta**) e Security Group restrito ao IP do operador (`/32`).

---

## Resultados Reais e Benchmarks

### 1. Teste de Caos e Autorrecuperação no Kubernetes (`kind` 3 nós, `DaemonSet`)

* **Causa:** `OOMKilled` (`Exit Code 137`) provocado no `PID 1` com limite de `128Mi`.
* **Restart Time:** **`~1s`** (criação do novo container pelo `kubelet`).
* **Recovery Time Real:** **`32.72s`** (até o retorno de `HTTP 200` no `/health`).
* **Disponibilidade do Cluster:** **`up == 1`** contínuo no Grafana durante o incidente (os outros 2 Pods sustentaram o tráfego via `Service`).

### 2. Local (WSL2 / `kind`) vs. Nuvem (AWS EC2 `t3.micro` — `us-east-2`)

| Métrica | Local (WSL2 / `kind`) | AWS EC2 (`t3.micro`, `us-east-2`) |
| :--- | :--- | :--- |
| **Latência DNS (`cloudflare.com`)** | `3.35 ms` – `15 ms` | **`0.75 ms` – `1.01 ms`** |
| **Memória RAM (Total / Uso)** | Host compartilhado (`~21%` – `29.8%`) | `909.46 MB` (`48.45%` usado) |
| **Postura de Segurança** | `non-root` (`UID 10001`) | `non-root` (`UID 10001`), **sem SSH (porta 22)**, SG `/32` |
| **Provisionamento & FinOps** | Local (`docker` / `kind`) | Terraform + `user_data` (~3 min) + `terraform destroy` (`$0`) |

### 3. Telemetria Real de GPU (`NVIDIA RTX 2000 Ada Generation` — Driver `596.71`)

| Métrica | Ocioso (*Idle*) | Sob Carga (*WebGL Load*) |
| :--- | :--- | :--- |
| **Uso de GPU** | `0%` | **`51% – 54%`** (média `52.2%`) |
| **P-State / Link PCIe** | `P8` / `Gen 1` | **`P5` / `Gen 2`** |
| **Consumo (Limite `70W`)** | `5.59 W` | **`15.17 W – 15.23 W`** |
| **Temperatura / VRAM** | `29 °C` / `1214 MiB` | **`32–33 °C`** / **`1262 MiB`** (de `16380 MiB`) |

---

## Architecture Decision Records (ADRs)

* [ADR 001: Inspeção direta em `/proc` e contrato HTTP 503](docs/adr/001-direct-procfs-and-http-503-health.md)
* [ADR 002: Telemetria GPU com Fallback Gracioso e Fixtures Reais](docs/adr/002-gpu-telemetry-graceful-fallback.md)
* [ADR 003: DaemonSet Hardened e Validação de OOM Recovery](docs/adr/003-daemonset-hardening-and-oom-recovery.md)
* [ADR 004: Provisionamento Imutável na AWS (Sem SSH) e Região `us-east-2`](docs/adr/004-immutable-aws-ec2-and-scp-region.md)