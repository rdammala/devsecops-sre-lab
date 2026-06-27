# Build This Repo From Scratch — A Teaching Walkthrough

> Goal: let **you** recreate this entire DevSecOps/SRE lab yourself, end to end, with no help.
> Every code block says **what it does**, **how to run it**, and **what you should see**.
> Copy/paste each block in order. All tools are free / open-source.

---

## 0. The big picture (architecture)

```mermaid
flowchart TD
    Dev["You / git push"] -->|Pull Request| GH["GitHub repo"]
    GH --> CI{"CI/CD<br/>Actions &amp; Jenkins"}
    CI -->|test| T["pytest"]
    CI -->|scan| TR["Trivy + gitleaks"]
    CI -->|build| IMG["Docker image"]
    CI -->|deploy| HELM["Helm release"]

    TF["Terraform"] -->|provisions| KIND["kind = local Kubernetes"]
    HELM -->|installs into| KIND
    KIND --> POD["agreements API<br/>/healthz /metrics"]

    POD -->|scraped by| PROM["Prometheus"]
    PROM --> GRAF["Grafana + SLO alerts"]
    KC["Keycloak<br/>OAuth/OIDC"] -->|authn| POD
    VAULT["HashiCorp Vault"] -->|short-lived secrets| POD
    ANS["Ansible"] -->|bootstraps nodes| KIND

    classDef tool fill:#10311f,stroke:#1f6b3f,color:#cdeccd;
    class TF,HELM,PROM,GRAF,KC,VAULT,ANS,CI,TR tool;
```

**What you're building:** a tiny "agreements" API, deployed to a local Kubernetes cluster
that is *provisioned and operated entirely as code*, observed with metrics, secured with
OAuth, and shipped through two pipelines. Then you deliberately break it 8 ways and fix it.

**Mental model:** every box above is a file in this repo. Nothing is clicked by hand.

---

## 1. Install the toolchain (once)

**What this does:** installs every CLI you need. `winget` ships with Windows 10/11.

```powershell
winget install -e --id Git.Git
winget install -e --id GitHub.cli
winget install -e --id Hashicorp.Terraform
winget install -e --id Kubernetes.kind
winget install -e --id Kubernetes.kubectl
winget install -e --id Helm.Helm
winget install -e --id Docker.DockerDesktop      # or Rancher Desktop (fully OSS)
winget install -e --id Python.Python.3.12
```

**How to run:** open PowerShell, paste, press Enter. Approve any UAC prompts.

**What you should see:** each line ends with `Successfully installed`. Close and reopen the
terminal afterward so the new tools are on your `PATH`.

**Verify everything is present:**

```powershell
git --version; terraform -v; kind version; kubectl version --client; helm version; docker --version; python --version
```

> If every command prints a version number, you're ready. If one says "not recognized",
> reopen the terminal or re-run that single `winget install`.

---

## 2. Create the repo skeleton

**What this does:** makes the project folder and the directory structure all the later
steps expect.

```powershell
mkdir devsecops-sre-lab; cd devsecops-sre-lab
mkdir app\tests, docker, terraform, ansible\templates, helm\agreements\templates, `
      k8s\monitoring, ci, identity\keycloak, security, scripts, docs\runbooks, docs\incidents
git init -b main
```

**What happens:** `git init -b main` starts version control with `main` as the default
branch. **You should see** `Initialized empty Git repository`.

---

## 3. The application + tests

**What this does:** a small Flask web service with three routes — a business endpoint, a
health probe (`/healthz`), and a Prometheus metrics endpoint (`/metrics`).

Create `app/app.py`:

```python
from flask import Flask, jsonify
from prometheus_client import Counter, generate_latest, CONTENT_TYPE_LATEST

app = Flask(__name__)
REQS = Counter("agreements_requests_total", "Total requests", ["endpoint"])

@app.get("/healthz")
def health():
    return jsonify(status="ok")

@app.get("/agreements")
def agreements():
    REQS.labels("/agreements").inc()
    return jsonify(items=[{"id": 1, "state": "signed"}])

@app.get("/metrics")
def metrics():
    return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}
```

Create `app/requirements.txt`:

```text
flask==3.0.3
gunicorn==22.0.0
prometheus-client==0.20.0
pytest==8.2.0
```

Create `app/tests/test_app.py` (a test gate the pipeline will enforce):

```python
from app import app

def test_health():
    app.testing = True
    r = app.test_client().get("/healthz")
    assert r.status_code == 200
```

**Run it locally to confirm it works:**

```powershell
python -m venv .venv; .\.venv\Scripts\Activate.ps1
pip install -r app/requirements.txt
$env:PYTHONPATH="app"; pytest -q
python app/app.py
```

**What you should see:** `pytest` prints `1 passed`; `python app/app.py` starts a server on
`http://localhost:8000`. Open another terminal and run
`curl http://localhost:8000/agreements` → you'll get `{"items":[{"id":1,"state":"signed"}]}`.
Press `Ctrl+C` to stop, then `deactivate`.

---

## 4. Containerize with Docker

**What this does:** packages the app into a small, **non-root** image using a multi-stage
build (smaller, more secure).

Create `docker/Dockerfile`:

```dockerfile
FROM python:3.12-slim AS base
WORKDIR /app
COPY app/requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt
COPY app/ .
RUN useradd -m appuser
USER appuser
EXPOSE 8000
CMD ["gunicorn", "-b", "0.0.0.0:8000", "app:app"]
```

**Build and test the image:**

```powershell
docker build -t agreements:0.1.0 -f docker/Dockerfile .
docker run --rm -p 8000:8000 agreements:0.1.0
```

**What you should see:** `docker build` ends with `naming to ... agreements:0.1.0`.
`docker run` starts gunicorn; `curl http://localhost:8000/healthz` returns `{"status":"ok"}`.
`Ctrl+C` stops it. The `--rm` flag auto-deletes the container when it exits.

---

## 5. Provision Kubernetes with Terraform (Infrastructure as Code)

**What this does:** creates a real (local) Kubernetes cluster and its namespaces
*declaratively*. This is the open-source twin of Bicep/ARM.

Create `terraform/main.tf`:

```hcl
terraform {
  required_providers {
    kind       = { source = "tehcyx/kind",        version = "~> 0.5" }
    kubernetes = { source = "hashicorp/kubernetes", version = "~> 2.30" }
  }
}
resource "kind_cluster" "lab" { name = "sre-lab"; wait_for_ready = true }
provider "kubernetes" {
  host                   = kind_cluster.lab.endpoint
  client_certificate     = kind_cluster.lab.client_certificate
  client_key             = kind_cluster.lab.client_key
  cluster_ca_certificate = kind_cluster.lab.cluster_ca_certificate
}
resource "kubernetes_namespace" "app" { metadata { name = "agreements" } }
resource "kubernetes_namespace" "mon" { metadata { name = "monitoring" } }
```

**Run it:**

```powershell
cd terraform
terraform init      # downloads the providers
terraform plan      # shows what WILL change — read this every time (your safety gate)
terraform apply -auto-approve
cd ..
kubectl cluster-info --context kind-sre-lab
```

**What each command does:**
- `terraform init` → downloads the `kind` and `kubernetes` providers into `.terraform/`.
- `terraform plan` → prints a dry-run: *"Plan: 3 to add, 0 to change, 0 to destroy."* Nothing
  is created yet. **Always read this.**
- `terraform apply` → actually creates the cluster + namespaces.
- `kubectl cluster-info` → **you should see** the API server URL, proving the cluster is live.

> This takes ~1–2 minutes the first time (it pulls the Kubernetes node image).

---

## 6. Deploy the app with Helm

**What this does:** packages the Kubernetes objects (Deployment, Service, HPA, health
probes, resource limits) as a versioned, rollback-able **Helm chart**.

Create `helm/agreements/Chart.yaml`:

```yaml
apiVersion: v2
name: agreements
version: 0.1.0
appVersion: "0.1.0"
```

Create `helm/agreements/values.yaml`:

```yaml
image: { repo: agreements, tag: "0.1.0", pullPolicy: IfNotPresent }
replicas: 2
service: { port: 8000 }
resources:
  requests: { cpu: "50m",  memory: "64Mi" }
  limits:   { cpu: "250m", memory: "128Mi" }
probes:
  readiness: { path: /healthz, initialDelaySeconds: 3, periodSeconds: 5 }
  liveness:  { path: /healthz, initialDelaySeconds: 10, periodSeconds: 10 }
autoscaling: { enabled: true, minReplicas: 2, maxReplicas: 5, targetCPUUtilizationPercentage: 70 }
```

> The `templates/` files (`deployment.yaml`, `service.yaml`, `hpa.yaml`) are in this repo —
> copy them as-is; they substitute the values above.

**Load the image into the cluster and install the chart:**

```powershell
kind load docker-image agreements:0.1.0 --name sre-lab
helm upgrade --install agreements ./helm/agreements -n agreements
kubectl -n agreements rollout status deploy/agreements
```

**What each does:**
- `kind load docker-image` → copies your local image into the cluster (kind can't pull from
  your machine otherwise).
- `helm upgrade --install` → installs the chart if missing, upgrades it if present
  (idempotent). **You should see** `STATUS: deployed`.
- `kubectl rollout status` → blocks until pods are Ready; **you should see**
  `deployment "agreements" successfully rolled out`.

**See it run:**

```powershell
kubectl -n agreements get pods
kubectl -n agreements port-forward svc/agreements 8000:8000
# in another terminal: curl http://localhost:8000/agreements
```

**Rollback story (memorize this):**

```powershell
helm history agreements -n agreements           # list releases
helm rollback agreements 1 -n agreements         # instant revert to revision 1
```

---

## 7. Observability — Prometheus + Grafana + an SLO

**What this does:** installs a full monitoring stack and adds one real SLO alert.

```powershell
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm upgrade --install kps prometheus-community/kube-prometheus-stack -n monitoring
kubectl -n monitoring port-forward svc/kps-grafana 3000:80
```

**What happens:** this deploys Prometheus, Grafana, and Alertmanager. **You should see**
`STATUS: deployed`. Browse to `http://localhost:3000` (user `admin`; get the password with
the command below) and you'll find pre-built Kubernetes dashboards.

```powershell
kubectl -n monitoring get secret kps-grafana -o jsonpath="{.data.admin-password}" | %{ [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($_)) }
```

Apply the SLO rule (`k8s/monitoring/prometheus-rule.yaml` in this repo):

```powershell
kubectl apply -f k8s/monitoring/prometheus-rule.yaml
```

**What this does:** defines two alerts — *fast error-budget burn* (page) and *target absent*
(monitoring is blind). **Key idea:** SLI = the measurement, SLO = the target, **error budget
= 100% − SLO**. Alert on burn rate, not raw thresholds.

---

## 8. CI/CD pipeline #1 — GitHub Actions

**What this does:** on every PR, runs tests + a security scan, builds the image — gated on
green. Uses OIDC so there are **no long-lived secrets**.

Create `.github/workflows/ci.yml` (full version in this repo). Core idea:

```yaml
name: ci
on: { pull_request: {}, push: { branches: [main] } }
permissions: { contents: read, id-token: write }   # OIDC, no static keys
jobs:
  build-test-scan:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-python@v5
        with: { python-version: "3.12" }
      - run: pip install -r app/requirements.txt && PYTHONPATH=app pytest -q
      - run: docker build -t agreements:${{ github.sha }} -f docker/Dockerfile .
      - uses: aquasecurity/trivy-action@master
        with: { image-ref: "agreements:${{ github.sha }}", exit-code: "1", severity: "HIGH,CRITICAL" }
```

**How to run:** it runs automatically when you push to GitHub (Step 11). **What you should
see:** a green check on the PR in the GitHub "Actions" tab; a red X if a test fails or the
image has a HIGH/CRITICAL CVE.

---

## 9. CI/CD pipeline #2 — Jenkins (so you can speak to both)

**What this does:** runs the same stages in Jenkins, driven by a `Jenkinsfile`
(pipeline-as-code).

```powershell
docker run -d --name jenkins -p 8080:8080 -p 50000:50000 -v jenkins_home:/var/jenkins_home jenkins/jenkins:lts-jdk17
docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
```

**What happens:** Jenkins starts at `http://localhost:8080`. The second command prints the
one-time unlock password. Create a **Pipeline** job pointed at this repo; Jenkins reads
`ci/Jenkinsfile`:

```groovy
pipeline {
  agent any
  stages {
    stage('Test')   { steps { sh 'pip install -r app/requirements.txt && PYTHONPATH=app pytest -q' } }
    stage('Build')  { steps { sh 'docker build -t agreements:$GIT_COMMIT -f docker/Dockerfile .' } }
    stage('Scan')   { steps { sh 'trivy image --exit-code 1 --severity HIGH,CRITICAL agreements:$GIT_COMMIT' } }
    stage('Deploy') { steps { sh 'helm upgrade --install agreements ./helm/agreements -n agreements' } }
  }
}
```

**You should see:** a stage view in Jenkins with green Test → Build → Scan → Deploy boxes.

---

## 10. Identity + secrets (OAuth, PIM concepts, Vault)

**What this does:** puts the API behind OAuth/OIDC and demonstrates least-privilege +
just-in-time access with only free tools.

```powershell
# Keycloak = open-source identity provider (OAuth2 / OIDC)
docker run -d --name keycloak -p 8081:8080 -e KEYCLOAK_ADMIN=admin -e KEYCLOAK_ADMIN_PASSWORD=admin quay.io/keycloak/keycloak:latest start-dev
# HashiCorp Vault = short-lived / dynamic secrets
docker run -d --name vault -p 8200:8200 --cap-add=IPC_LOCK -e VAULT_DEV_ROOT_TOKEN_ID=root hashicorp/vault
```

**What happens:** Keycloak is at `http://localhost:8081` (admin/admin) — create realm `lab`,
client `agreements-api`, roles `viewer`/`admin`. Vault is at `http://localhost:8200`.
Full steps and the **PIM concept → free-tool mapping table** are in
[`identity/keycloak/README.md`](../identity/keycloak/README.md) and
[`security/README.md`](../security/README.md).

---

## 11. Publish to GitHub

**What this does:** creates the public repo and pushes your code.

```powershell
gh auth login                       # one-time: browser sign-in
gh repo create devsecops-sre-lab --public --source=. --remote=origin --push
```

**What happens:** `gh repo create` makes the repo under your account and pushes `main`.
**You should see** a URL like `https://github.com/<you>/devsecops-sre-lab`. Open it — your
code, the Actions tab, and the README render online.

**Day-to-day flow after that:**

```powershell
git switch -c feature/my-change
# ...edit files...
git add -A; git commit -m "feat: my change"
git push -u origin feature/my-change
gh pr create --fill                 # opens a PR; CI runs automatically
```

---

## 12. Break it on purpose (the learning payoff)

Now reproduce each failure in [`docs/incidents/`](incidents) — they're designed so you
*cause* the bug, watch the symptom, diagnose it, fix it, and add a guardrail. Examples of
how to seed them:

```powershell
# INC-001: break the pipeline YAML — indent a line with a TAB, push, watch Actions fail.
# INC-004: set probes.readiness.path to /nope in values.yaml, helm upgrade, watch CrashLoopBackOff:
kubectl -n agreements get pods -w
kubectl -n agreements describe pod <pod>      # read the probe failure
kubectl -n agreements logs <pod> --previous   # read the last crash
helm rollback agreements 1 -n agreements      # mitigate first, then fix forward
```

**Why this matters:** after doing all 8, you can answer *"tell me about a time something
broke"* with a real timeline, root cause, fix, and guardrail — not a definition.

---

## 13. Tear everything down

**What this does:** removes the cluster and stops the helper containers, freeing resources.

```powershell
cd terraform; terraform destroy -auto-approve; cd ..
docker rm -f jenkins keycloak vault 2>$null
```

**You should see** Terraform delete the namespaces and cluster, and Docker remove the
containers. Re-run `scripts/up.ps1` any time to rebuild from zero — that "reproducible from
nothing" property is the whole point.

---

## Recap — what you now know how to do, unaided

| You can now... | Tool |
|---|---|
| Version + collaborate with PR gates | Git, GitHub |
| Provision infra declaratively (plan before apply) | Terraform |
| Containerize securely (multi-stage, non-root) | Docker |
| Configure nodes idempotently | Ansible |
| Deploy + roll back versioned releases | Helm, kind |
| Measure SLIs/SLOs and alert on burn rate | Prometheus, Grafana |
| Ship via two pipelines with test + security gates | GitHub Actions, Jenkins |
| Enforce OAuth/OIDC + PIM-style least privilege | Keycloak, GitHub OIDC |
| Manage short-lived secrets + scan supply chain | Vault, Trivy, gitleaks |
| Run incident response: diagnose → mitigate → fix → guardrail | the 8 labs |

You built it, you can break it, you can fix it, and you can explain it. That's the whole job.
