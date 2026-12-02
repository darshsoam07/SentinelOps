#!/usr/bin/env python3
"""Generates infrastructure/kubernetes/secrets.yaml with random, disposable credentials."""

import os
from pathlib import Path
import secrets
from pwdlib import PasswordHash

ROOT = Path(__file__).resolve().parents[2]
TARGET = ROOT / "infrastructure" / "kubernetes" / "secrets.yaml"


def main():
    print("=== Generating SentinelOps Kubernetes Secrets ===")
    ops_db_pass = secrets.token_hex(16)
    pay_db_pass = secrets.token_hex(16)
    alert_token = secrets.token_hex(16)
    jwt_secret = secrets.token_hex(32)
    operator_pass = secrets.token_hex(12)

    hasher = PasswordHash.recommended()
    password_hash = hasher.hash(operator_pass)

    content = f"""# AUTO-GENERATED - DO NOT COMMIT TO VERSION CONTROL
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
  POSTGRES_PASSWORD: "{ops_db_pass}"
  SENTINELOPS_DATABASE_URL: "postgresql+psycopg://sentinelops:{ops_db_pass}@sentinelops-db:5432/sentinelops"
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
  POSTGRES_PASSWORD: "{pay_db_pass}"
  PAYFLOW_DATABASE_URL: "postgresql+psycopg://payflow:{pay_db_pass}@payflow-db:5432/payflow"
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
  SENTINELOPS_JWT_SECRET: "{jwt_secret}"
  SENTINELOPS_PASSWORD_HASH: "{password_hash}"
  ALERT_WEBHOOK_TOKEN: "{alert_token}"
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
  SENTINELOPS_JWT_SECRET: "{jwt_secret}"
"""
    TARGET.write_text(content, encoding="utf-8")
    try:
        os.chmod(TARGET, 0o600)
    except Exception:
        pass
    print(f"Wrote secrets to: {TARGET}")
    print(f"Generated operator password: [REDACTED - length {len(operator_pass)}]")


if __name__ == "__main__":
    main()
