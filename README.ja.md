# Compute Node Guardian

[![CI - Compute Node Guardian](https://github.com/profalexandretolentino/compute-node-guardian/actions/workflows/ci.yml/badge.svg)](https://github.com/profalexandretolentino/compute-node-guardian/actions/workflows/ci.yml)

**言語:** [English](README.md) | [Português (BR)](README.pt-BR.md) | **日本語**

コンピュートおよびAIインフラ向けに設計された、軽量なLinuxノードヘルス・テレメトリ監視エージェントです。カーネル情報・ネットワーク・NVIDIA GPUをホストから直接取得し、Prometheus/Grafanaによる可観測性、Kubernetesでの`OOMKilled`自己修復検証、およびTerraformによるAWSイミュータブルデプロイを一貫して実装しています。

---

## システムアーキテクチャ

```mermaid
flowchart LR
    subgraph Host["Linux コンピュートノード"]
        PROC["/proc & ss<br/>(RAM, CPU, Net, DNS)"]
        GPU["nvidia-smi<br/>(RTX 2000 Ada / フォールバック)"]
    end

    subgraph Agent["Compute Node Guardian (Docker non-root UID 10001)"]
        API["FastAPI サービス<br/>/health (HTTP 503) | /status | /metrics"]
    end

    subgraph Obs["コードによる可観測性"]
        PROM["Prometheus<br/>(5秒間隔スクレイプ)"]
        GRAF["Grafana<br/>(自動プロビジョニング)"]
    end

    subgraph Deploy["オーケストレーション & クラウド"]
        K8S["Kubernetes kind (3ノード)<br/>DaemonSet + Service (OOM自己修復)"]
        AWS["AWS EC2 (us-east-2)<br/>Terraform VPC + SG /32 (SSH非公開)"]
    end

    PROC --> API
    GPU --> API
    API --> PROM --> GRAF
    API -.-> K8S
    API -.-> AWS
```

---

## 主な技術特徴

* **カーネル・ネットワーク直接監視:** `/proc/meminfo`、`/proc/loadavg`、`/proc/net/dev`、`dmesg`、`ss` を直接読み取り、メモリ使用率やDNS遅延が閾値を超えた際に `/health` で **HTTP 503** を返却します。
* **GPUテレメトリとグレースフル・フォールバック:** `nvidia-smi` のCSV出力を解析（**NVIDIA RTX 2000 Ada** の実機フィクスチャでCI検証済み）。GPU非搭載ノード（CIやAWS無料枠）では `gpu.available = false` として安全に動作します。
* **コンテナのハードニング:** マルチステージビルド（`python:3.12-slim`）と `non-root`（`UID 10001`）実行を徹底。
* **コードによる可観測性:** Prometheus用 `/metrics` エンドポイントとGrafanaダッシュボードをコードで自動プロビジョニング。
* **イミュータブルなAWS IaC:** Terraformで独立VPCとEC2（Ubuntu 24.04）を構築し、`user_data` で自動起動。**SSH（ポート22）を完全に閉じ**、ポート `8000` も運用者のIP（`/32`）のみに制限しています。

---

## 実測検証・ベンチマーク結果

| 検証項目 | 実測結果 |
| :--- | :--- |
| **Kubernetes カオス検証 (`kind` 3ノード / `DaemonSet`)** | `OOMKilled` (`Exit Code 137`) 発生後、Restart Time **`~1秒`**、`/health` HTTP 200復帰まで **`32.72秒`**。Service経由のクラスタ可用性はGrafana上で **`up == 1`** を継続維持。 |
| **AWS EC2 (`t3.micro`, `us-east-2`) vs ローカル (WSL2)** | DNS解決遅延がローカル **`3.35–15 ms`** からAWS上で **`0.75–1.01 ms`** に改善。検証後 `terraform destroy` でコスト **`$0`** を維持。 |
| **GPU実機計測 (`NVIDIA RTX 2000 Ada`)** | アイドル時 (`0%`, `P8`, `Gen 1`, `5.59W`, `29°C`) → 負荷時 (**`51–54%`**, **`P5`**, **`Gen 2`**, **`15.2W`**, **`32–33°C`**)。 |

---

## アーキテクチャ決定記録 (ADRs)

* [ADR 001: `/proc` 直接監視と HTTP 503 ヘルス契約](docs/adr/001-direct-procfs-and-http-503-health.md)
* [ADR 002: グレースフル・フォールバック対応GPUテレメトリ](docs/adr/002-gpu-telemetry-graceful-fallback.md)
* [ADR 003: Kubernetes DaemonSet ハードニングと OOM 復旧検証](docs/adr/003-daemonset-hardening-and-oom-recovery.md)
* [ADR 004: SSH非公開のイミュータブルAWS EC2構築と `us-east-2` 採用](docs/adr/004-immutable-aws-ec2-and-scp-region.md)