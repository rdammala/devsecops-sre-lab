#!/usr/bin/env bash
# Idempotent: brings the whole lab up from zero. Safe to re-run.
set -euo pipefail

echo "==> Terraform: provision kind cluster"
( cd terraform && terraform init -input=false && terraform apply -auto-approve )

echo "==> Build image and load into kind"
docker build -t agreements:0.1.0 -f docker/Dockerfile .
kind load docker-image agreements:0.1.0 --name sre-lab

echo "==> Helm: deploy app"
helm upgrade --install agreements ./helm/agreements -n agreements
kubectl -n agreements rollout status deploy/agreements

echo "Done. Port-forward:  kubectl -n agreements port-forward svc/agreements 8000:8000"
