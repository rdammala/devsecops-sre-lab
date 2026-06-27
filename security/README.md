# Secrets & supply-chain security

## HashiCorp Vault (dynamic, short-lived secrets)

```bash
docker run -d --name vault -p 8200:8200 --cap-add=IPC_LOCK \
  -e VAULT_DEV_ROOT_TOKEN_ID=root hashicorp/vault
export VAULT_ADDR=http://127.0.0.1:8200
export VAULT_TOKEN=root
vault secrets enable -path=secret kv-v2
vault kv put secret/agreements db_password="$(openssl rand -base64 24)"
vault kv get secret/agreements          # app reads at runtime; nothing in git
```

Dynamic DB creds with a TTL are the JIT / auto-rotation story: `vault read database/creds/readonly`
returns credentials that auto-revoke when the lease expires.

## Trivy (image / dependency scanning)

Runs as a **blocking gate** in CI (`exit-code 1` on HIGH/CRITICAL). Re-scan on a schedule
because a clean image today can have a CVE disclosed tomorrow.

## gitleaks (secret scanning)

Pre-commit hook + CI gate so secrets can't be committed. If one leaks: **rotate first**
(assume compromised), then purge history with `git filter-repo`, then move to Vault.
