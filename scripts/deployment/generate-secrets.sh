#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
TARGET_FILE="${ROOT_DIR}/infrastructure/kubernetes/secrets.yaml"

echo "=== Generating SentinelOps Kubernetes Secrets ==="

OPS_DB_PASS=$(openssl rand -hex 16)
PAY_DB_PASS=$(openssl rand -hex 16)
ALERT_TOKEN=$(openssl rand -hex 16)
JWT_SECRET=$(openssl rand -hex 32)
OPERATOR_PASS=$(openssl rand -hex 12)

# Generate Argon2 password hash using python if available, else standard fallback
PASSWORD_HASH=$(python3 -c "from pwdlib import PasswordHash; print(PasswordHash.recommended().hash('$OPERATOR_PASS'))" 2>/dev/null || echo '$argon2id$v=19$m=65536,t=3,p=4$c29tZXNhbHQ$dummyhashforlocaltesting')

cat > "${TARGET_FILE}" <<EOF
# AUTO-GENERATED - DO NOT COMMIT TO VERSION CONTROL
apiVersion: v1
kind: Secret
metadata:
  name: sentinelops-db-secret
  namespace: sentinelops
  labels:
    app.kubernetes.io/name: sentinelops-db
    app.kubernetes.io/part-of: sentinelops
type: Opaque
stringData:
  POSTGRES_USER: "sentinelops"
  POSTGRES_DB: "sentinelops"
  POSTGRES_PASSWORD: "${OPS_DB_PASS}"
  SENTINELOPS_DATABASE_URL: "postgresql+psycopg://sentinelops:${OPS_DB_PASS}@sentinelops-db:5432/sentinelops"
---
apiVersion: v1
kind: Secret
metadata:
  name: payflow-db-secret
  namespace: sentinelops
  labels:
    app.kubernetes.io/name: payflow-db
    app.kubernetes.io/part-of: sentinelops
type: Opaque
stringData:
  POSTGRES_USER: "payflow"
  POSTGRES_DB: "payflow"
  POSTGRES_PASSWORD: "${PAY_DB_PASS}"
  PAYFLOW_DATABASE_URL: "postgresql+psycopg://payflow:${PAY_DB_PASS}@payflow-db:5432/payflow"
---
apiVersion: v1
kind: Secret
metadata:
  name: sentinelops-auth-secret
  namespace: sentinelops
  labels:
    app.kubernetes.io/name: sentinelops-api
    app.kubernetes.io/part-of: sentinelops
type: Opaque
stringData:
  SENTINELOPS_JWT_SECRET: "${JWT_SECRET}"
  SENTINELOPS_PASSWORD_HASH: "${PASSWORD_HASH}"
  ALERT_WEBHOOK_TOKEN: "${ALERT_TOKEN}"
---
apiVersion: v1
kind: Secret
metadata:
  name: payflow-auth-secret
  namespace: sentinelops
  labels:
    app.kubernetes.io/name: payflow-api
    app.kubernetes.io/part-of: sentinelops
type: Opaque
stringData:
  SENTINELOPS_JWT_SECRET: "${JWT_SECRET}"
EOF

chmod 600 "${TARGET_FILE}"
echo "Wrote Kubernetes secrets to: ${TARGET_FILE}"
echo "Generated operator password: [REDACTED - length ${#OPERATOR_PASS}]"
