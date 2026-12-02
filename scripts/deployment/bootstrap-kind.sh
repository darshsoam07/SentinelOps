#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/../.." && pwd)"
CLUSTER_NAME="sentinelops"

echo "=== Bootstrapping SentinelOps on kind ==="

# 1. Check prerequisites
for tool in docker kind kubectl; do
  if ! command -v "${tool}" >/dev/null 2>&1; then
    echo "ERROR: '${tool}' is required but not installed or not in PATH."
    exit 1
  fi
done

# 2. Create kind cluster if it does not already exist
if kind get clusters 2>/dev/null | grep -q "^${CLUSTER_NAME}$"; then
  echo "kind cluster '${CLUSTER_NAME}' already exists."
else
  echo "Creating kind cluster '${CLUSTER_NAME}'..."
  kind create cluster --config "${ROOT_DIR}/infrastructure/kubernetes/kind-cluster.yaml"
fi

# 3. Build local docker images
echo "Building local container images..."
docker build -f "${ROOT_DIR}/infrastructure/docker/python-service.Dockerfile" \
  --build-arg SERVICE_PATH="backend/api" \
  -t "sentinel-ops-api:local" "${ROOT_DIR}"

docker build -f "${ROOT_DIR}/infrastructure/docker/python-service.Dockerfile" \
  --build-arg SERVICE_PATH="applications/payflow/payment-service" \
  -t "sentinel-pay-api:local" "${ROOT_DIR}"

# 4. Load images into kind cluster
echo "Loading images into kind cluster '${CLUSTER_NAME}'..."
kind load docker-image "sentinel-ops-api:local" --name "${CLUSTER_NAME}"
kind load docker-image "sentinel-pay-api:local" --name "${CLUSTER_NAME}"

# 5. Generate secrets if not present
if [ ! -f "${ROOT_DIR}/infrastructure/kubernetes/secrets.yaml" ]; then
  echo "Generating deployment secrets..."
  bash "${ROOT_DIR}/scripts/deployment/generate-secrets.sh"
fi

# 6. Apply Kubernetes manifests
echo "Applying Kubernetes manifests via Kustomize..."
kubectl apply -f "${ROOT_DIR}/infrastructure/kubernetes/secrets.yaml"
kubectl apply -k "${ROOT_DIR}/infrastructure/kubernetes/"

# 7. Run smoke tests
echo "Running deployment smoke tests..."
bash "${ROOT_DIR}/scripts/deployment/smoke-test.sh" "sentinelops" "120s"

echo "=== Deployment and verification complete ==="
