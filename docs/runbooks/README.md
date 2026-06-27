# Runbooks

Operational how-tos for the lab.

- [prereqs.md](prereqs.md) — install the toolchain
- **Deploy:** `helm upgrade --install agreements ./helm/agreements -n agreements`
- **Rollback:** `helm history agreements -n agreements` then `helm rollback agreements <REV> -n agreements`
- **Add an alert:** edit `k8s/monitoring/prometheus-rule.yaml`, apply, confirm in Prometheus ▸ Alerts
- **Tear down:** `cd terraform && terraform destroy -auto-approve`
