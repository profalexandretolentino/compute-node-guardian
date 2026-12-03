# ADR 004: Immutable AWS EC2 Provisioning (No SSH) and `us-east-2` Region

## Status
Accepted

## Context
Manual server setup causes configuration drift, and exposing SSH (port 22) increases attack surface. Additionally, AWS Organizations Service Control Policies (SCP) restricted EC2 APIs in `us-east-1`.

## Decision
1. Provision an isolated VPC, public subnet, Internet Gateway, Route Table, and EC2 (`t3.micro`, Ubuntu 24.04 via dynamic AMI lookup) using Terraform (`infra/terraform/`).
2. Bootstrap Docker and the agent automatically via `user_data` (`cloud-init`), keeping **port 22 closed** and restricting port `8000` to the operator's IP (`/32`).
3. Target `us-east-2` (Ohio) to comply with account SCP boundaries and enforce `terraform destroy` post-benchmark for `$0` FinOps hygiene.

## Consequences
* **Positive:** Reproducible cloud deployment in ~3 minutes; DNS latency benchmarked at `0.75–1.01 ms` on EC2 vs. `3.35–15 ms` on WSL2; zero lingering cloud costs.
* **Trade-off:** Debugging failed `user_data` scripts without SSH requires AWS Systems Manager (SSM) or EC2 Serial Console in production.
