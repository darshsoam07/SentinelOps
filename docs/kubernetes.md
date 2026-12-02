# SentinelOps Local Kubernetes Deployment (kind)

This guide documents the local Kubernetes architecture, declarative manifests, Helm chart, and smoke testing for SentinelOps and PayFlow.

## Architecture & Topology

The target local deployment runs on a 2-node `kind` cluster (`1 control-plane`, `1 worker`):

```mermaid
flowchart TB
    subgraph Host ["Local Host (:8000 / :8001)"]
        Browser["Operator Browser / curl"]
    end

    subgraph Cluster ["kind cluster: sentinelops"]
        subgraph NS ["Namespace: sentinelops (PSS restricted)"]
            subgraph PayFlow ["PayFlow Subsystem"]
                PF_API["payflow-api :8000 (NodePort 30081)"]
                PF_DB["payflow-db :5432"]
                PF_SA["ServiceAccount: payflow-api-sa"]
            end

            subgraph SentinelOps ["SentinelOps Subsystem"]
                SO_API["sentinelops-api :8000 (NodePort 30080)"]
                SO_DB["sentinelops-db :5432"]
                SO_SA["ServiceAccount: sentinelops-api-sa"]
            end

            ROLE["Role: sentinelops-workload-role (least-privilege)"]
        end
    end

    Browser -->|:8000 -> 30080| SO_API
    Browser -->|:8001 -> 30081| PF_API
    PF_API --> PF_DB
    SO_API --> SO_DB
    PF_SA -. binds .-> ROLE
    SO_SA -. binds .-> ROLE
```

---

## Security Context & Hardening

1. **Pod Security Standards (PSS)**:
   - Namespace `sentinelops` enforces `pod-security.kubernetes.io/enforce: restricted`.
2. **Non-Root Execution**:
   - `sentinelops-api` and `payflow-api` run under user/group `10001` (`runAsNonRoot: true`, `runAsUser: 10001`, `runAsGroup: 10001`, `fsGroup: 10001`).
   - PostgreSQL runs under user `70` (alpine postgres UID).
3. **Container Restrictions**:
   - `allowPrivilegeEscalation: false`
   - `capabilities: drop: ["ALL"]`
   - `seccompProfile: { type: RuntimeDefault }`
4. **Least-Privilege RBAC**:
   - `automountServiceAccountToken: false` on workload ServiceAccounts.
   - `sentinelops-workload-role` grants strictly scoped read access to `configmaps` within the `sentinelops` namespace only.
5. **Separation of Config and Secrets**:
   - Non-sensitive parameters are in `ConfigMap` (`sentinelops-config`, `payflow-config`).
   - Secrets (`sentinelops-db-secret`, `payflow-db-secret`, `sentinelops-auth-secret`, `payflow-auth-secret`) are generated dynamically and excluded from version control via `.gitignore`.

---

## Resource Bounds for Local kind

| Component | CPU Request | CPU Limit | Memory Request | Memory Limit |
|---|---|---|---|---|
| `sentinelops-api` | 50m | 250m | 64Mi | 256Mi |
| `payflow-api` | 50m | 250m | 64Mi | 256Mi |
| `sentinelops-db` | 50m | 250m | 96Mi | 256Mi |
| `payflow-db` | 50m | 250m | 96Mi | 256Mi |

---

## Probes Configuration

Both APIs wire liveness and readiness probes to `/health`:
- **Liveness probe**: HTTP GET `/health`, initial delay 10s, period 10s, timeout 3s, failure threshold 3.
- **Readiness probe**: HTTP GET `/health`, initial delay 5s, period 5s, timeout 3s, failure threshold 2.

PostgreSQL databases use `pg_isready -U <user> -d <db>` probes.

---

## Deployment & Verification Commands

### Step 1 — Check & Install Prerequisites
Inside WSL2 Ubuntu:
```bash
# Check existing tools
make k8s-check-prereqs
```

If `kind`, `kubectl`, or `helm` are missing:
```bash
# Install kubectl
curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl && rm kubectl

# Install kind
curl -Lo ./kind https://kind.sigs.k8s.io/dl/v0.27.0/kind-linux-amd64
chmod +x ./kind && sudo mv ./kind /usr/local/bin/kind

# Install helm
curl https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
```

### Step 2 — Bootstrap kind Cluster and Deploy
```bash
# 1. Create kind cluster
make kind-create

# 2. Build and load container images into the kind nodes
make k8s-build
make k8s-load

# 3. Generate credentials and deploy via Kustomize
make k8s-deploy
```

Alternatively, deploy using the Helm chart:
```bash
make helm-deploy
```

### Step 3 — Smoke Test & Verification
```bash
make k8s-smoke-test
# or python scripts/deployment/test_k8s_deployment.py
```
