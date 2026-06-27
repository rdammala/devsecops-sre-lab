#requires -version 5
# Idempotent: brings the whole lab up from zero. Safe to re-run.
$ErrorActionPreference = "Stop"
Set-StrictMode -Version Latest

Write-Host "==> Terraform: provision kind cluster" -ForegroundColor Cyan
Push-Location terraform
terraform init -input=false
terraform plan -out tfplan
terraform apply -input=false tfplan
Pop-Location

Write-Host "==> Build image and load into kind" -ForegroundColor Cyan
docker build -t agreements:0.1.0 -f docker/Dockerfile .
kind load docker-image agreements:0.1.0 --name sre-lab

Write-Host "==> Helm: deploy app" -ForegroundColor Cyan
helm upgrade --install agreements ./helm/agreements -n agreements
kubectl -n agreements rollout status deploy/agreements

Write-Host "Done. Port-forward:  kubectl -n agreements port-forward svc/agreements 8000:8000" -ForegroundColor Green
