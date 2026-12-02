#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="${1:-sentinelops}"
TIMEOUT="${2:-120s}"

echo "=== SentinelOps Kubernetes Smoke Test ==="
echo "Target Namespace: ${NAMESPACE}"

# 1. Verify kubectl context and namespace exist
kubectl get namespace "${NAMESPACE}" >/dev/null

# 2. Wait for deployments to be Ready
echo "Waiting for PostgreSQL databases to be ready..."
kubectl wait --namespace="${NAMESPACE}" --for=condition=available deployment/sentinelops-db --timeout="${TIMEOUT}"
kubectl wait --namespace="${NAMESPACE}" --for=condition=available deployment/payflow-db --timeout="${TIMEOUT}"

echo "Waiting for API pods to be ready..."
kubectl wait --namespace="${NAMESPACE}" --for=condition=available deployment/sentinelops-api --timeout="${TIMEOUT}"
kubectl wait --namespace="${NAMESPACE}" --for=condition=available deployment/payflow-api --timeout="${TIMEOUT}"

# 3. Test Pod Probes and Health Endpoints
echo "Testing SentinelOps API /health via pod probe..."
OPS_HEALTH=$(kubectl exec -n "${NAMESPACE}" deployment/sentinelops-api -- python3 -c "import urllib.request, json; res = json.loads(urllib.request.urlopen('http://localhost:8000/health').read()); assert res.get('status') == 'ok'; print('OK')")
echo "SentinelOps API health: ${OPS_HEALTH}"

echo "Testing PayFlow API /health via pod probe..."
PAY_HEALTH=$(kubectl exec -n "${NAMESPACE}" deployment/payflow-api -- python3 -c "import urllib.request, json; res = json.loads(urllib.request.urlopen('http://localhost:8000/health').read()); assert res.get('status') == 'ok'; print('OK')")
echo "PayFlow API health: ${PAY_HEALTH}"

# 4. Verify RBAC / Security Context
echo "Checking pod security context..."
RUN_AS_USER=$(kubectl get pods -n "${NAMESPACE}" -l app.kubernetes.io/name=sentinelops-api -o jsonpath='{.items[0].spec.securityContext.runAsUser}')
if [ "${RUN_AS_USER}" != "10001" ]; then
  echo "WARNING: Expected runAsUser 10001, got ${RUN_AS_USER}"
else
  echo "Security Context verified: non-root user ${RUN_AS_USER}"
fi

echo "=== All Kubernetes Smoke Tests Passed Successfully ==="
