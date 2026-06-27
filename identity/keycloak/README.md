# Identity — Keycloak (OAuth2 / OIDC) + PIM concepts

Run Keycloak (open-source IdP) and put the API behind real OAuth2/OIDC.

```bash
docker run -d --name keycloak -p 8081:8080 \
  -e KEYCLOAK_ADMIN=admin -e KEYCLOAK_ADMIN_PASSWORD=admin \
  quay.io/keycloak/keycloak:latest start-dev
```

## Setup (admin console at http://localhost:8081)

1. Create realm `lab`.
2. Create client `agreements-api` (OpenID Connect, confidential).
3. Create realm roles `viewer` and `admin`.
4. Create users (e.g. `alice`) and map roles (least privilege: `viewer` by default).
5. Get a token:

```bash
curl -d "client_id=agreements-api" -d "username=alice" -d "password=..." \
     -d "grant_type=password" \
     http://localhost:8081/realms/lab/protocol/openid-connect/token
```

## PIM (Privileged Identity Management) — concept → free implementation

| Azure PIM concept (paid) | Free / OSS way to demonstrate it |
|---|---|
| Just-in-time elevation (activate role for N hours) | Vault dynamic secrets with short TTL; time-boxed Keycloak role + token `exp` |
| Approval before elevation | GitHub **environment protection rules** (required reviewer before deploy job) |
| Least standing access | Keycloak roles (viewer default, admin on request) + K8s RBAC Role/RoleBinding |
| Audit trail | Keycloak event log + Kubernetes audit log + git history (reviewed PRs) |
| No long-lived credentials | GitHub **OIDC federation** in CI — short-lived tokens, nothing to leak |

**Interview line:** _"PIM is the Azure product, but the principles — JIT elevation,
approval-before-privilege, least standing access, full audit — I implement with Keycloak,
Vault TTLs, GitHub environment approvals, and OIDC federation. Same zero-trust posture,
no license."_
