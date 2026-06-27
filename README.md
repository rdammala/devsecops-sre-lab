# devsecops-sre-lab

> End-to-end **DevSecOps / SRE** lab on 100% free / open-source tools.
> Build it → **break it** → fix it → document it. Every failure I seeded, diagnosed, and
> fixed lives in [`docs/incidents/`](docs/incidents) as a real post-mortem.

[![ci](https://github.com/rdammala/devsecops-sre-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/rdammala/devsecops-sre-lab/actions/workflows/ci.yml)

## What this demonstrates

A tiny "agreements" API, containerized and deployed to a local Kubernetes cluster,
provisioned and operated **entirely as code**, observed with Prometheus/Grafana,
secured behind OAuth/OIDC, and shipped through **two** CI/CD systems.

| Layer | Tool (all free / OSS) |
|---|---|
| Source / collaboration | Git, GitHub, GitHub Actions |
| Infrastructure as Code | Terraform (`kind` + `kubernetes` providers) |
| Config management | Ansible (idempotent bootstrap) |
| Container / orchestration | Docker, kind (Kubernetes), Helm |
| CI/CD | GitHub Actions **and** Jenkins (pipeline-as-code) |
| Observability | Prometheus, Grafana, SLO + burn-rate alerting |
| Identity | Keycloak (OAuth2 / OIDC), PIM-concept mapping |
| Secrets / supply chain | HashiCorp Vault, Trivy, gitleaks |
| Scripting | PowerShell + Bash (idempotent) |

## Architecture

```
GitHub PR ──▶ CI (Actions / Jenkins): test ▸ Trivy scan ▸ build ▸ deploy
                                   │
        Terraform ─ provisions ─▶ kind Kubernetes cluster
                                   │
        Helm ─ deploys ─▶ agreements API (/healthz /metrics) ◀─ Keycloak OAuth
                                   │
        Prometheus ─ scrapes ─▶ /metrics ─▶ Grafana + SLO burn-rate alerts
        Vault ─ issues ─▶ short-lived secrets
```

## Build it yourself (teaching guide)

New to any of this? **[docs/WALKTHROUGH.md](docs/WALKTHROUGH.md)** rebuilds the entire repo
from scratch — Mermaid architecture diagram, copyable code blocks, and "what this does /
what you should see" for every step.

## Run from zero

```powershell
# prerequisites: see docs/runbooks/prereqs.md (winget one-liners)
./scripts/up.ps1          # terraform apply ▸ build image ▸ kind load ▸ helm install
kubectl -n agreements get pods
kubectl -n agreements port-forward svc/agreements 8000:8000
curl http://localhost:8000/agreements
```

## The incident labs (interview war stories)

| # | Failure seeded | Skill proven |
|---|---|---|
| [INC-001](docs/incidents/INC-001.md) | CI YAML indentation parse error | CI/CD, shift-left linting |
| [INC-002](docs/incidents/INC-002.md) | PowerShell works-locally-fails-in-CI | idempotent scripting |
| [INC-003](docs/incidents/INC-003.md) | Terraform state lock | IaC state discipline |
| [INC-004](docs/incidents/INC-004.md) | Pod CrashLoopBackOff (bad probe) | K8s debugging, rollback |
| [INC-005](docs/incidents/INC-005.md) | Trivy CVE gate blocks build | security shift-left |
| [INC-006](docs/incidents/INC-006.md) | Prometheus target DOWN | observability |
| [INC-007](docs/incidents/INC-007.md) | Secret leaked in git history | secrets hygiene |
| [INC-008](docs/incidents/INC-008.md) | OAuth 401 after deploy | identity / OIDC |

## Layout

```
app/  docker/  terraform/  ansible/  helm/agreements/  k8s/monitoring/
ci/Jenkinsfile  .github/workflows/ci.yml  identity/keycloak/  security/
scripts/  docs/{runbooks,incidents}/
```

---
_Personal learning lab by Rajesh Dammala. Mirrors the DevSecOps/SRE patterns I use at
work (Azure / OneBranch / Bicep) on portable open-source tools._
