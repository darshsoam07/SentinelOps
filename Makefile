.PHONY: help k8s-check-prereqs k8s-generate-secrets kind-create k8s-build k8s-load k8s-deploy k8s-smoke-test k8s-clean helm-deploy test-backend test-payflow test-dashboard

SHELL := /bin/bash
NAMESPACE ?= sentinelops
CLUSTER_NAME ?= sentinelops

help:
	@echo "SentinelOps Operations & Kubernetes Targets:"
	@echo "  make k8s-check-prereqs    Verify kind, kubectl, helm, and docker"
	@echo "  make k8s-generate-secrets Generate local Kubernetes secrets"
	@echo "  make kind-create          Create local kind cluster"
	@echo "  make k8s-build            Build container images locally"
	@echo "  make k8s-load             Load images into kind cluster"
	@echo "  make k8s-deploy           Apply declarative manifests with Kustomize"
	@echo "  make k8s-smoke-test       Verify pod readiness and /health endpoints"
	@echo "  make k8s-clean            Delete the kind cluster"
	@echo "  make helm-deploy          Deploy via Helm chart"
	@echo "  make test-backend         Run SentinelOps API pytest"
	@echo "  make test-payflow         Run PayFlow pytest"
	@echo "  make test-dashboard       Run dashboard Vitest suite"

k8s-check-prereqs:
	@echo "=== Checking Kubernetes Tooling ==="
	@which docker >/dev/null 2>&1 && echo "✓ docker: $$(docker --version)" || echo "✗ docker NOT installed"
	@which kind >/dev/null 2>&1 && echo "✓ kind: $$(kind version)" || echo "✗ kind NOT installed"
	@which kubectl >/dev/null 2>&1 && echo "✓ kubectl: $$(kubectl version --client -o json 2>/dev/null | grep -o '\"gitVersion\": \"[^\"]*\"' || echo 'installed')" || echo "✗ kubectl NOT installed"
	@which helm >/dev/null 2>&1 && echo "✓ helm: $$(helm version --short 2>/dev/null)" || echo "✗ helm NOT installed"

k8s-generate-secrets:
	@bash scripts/deployment/generate-secrets.sh

kind-create:
	@kind get clusters 2>/dev/null | grep -q "^$(CLUSTER_NAME)$$" || \
		kind create cluster --config infrastructure/kubernetes/kind-cluster.yaml

k8s-build:
	@docker build -f infrastructure/docker/python-service.Dockerfile --build-arg SERVICE_PATH="backend/api" -t sentinel-ops-api:local .
	@docker build -f infrastructure/docker/python-service.Dockerfile --build-arg SERVICE_PATH="applications/payflow/payment-service" -t sentinel-pay-api:local .

k8s-load:
	@kind load docker-image sentinel-ops-api:local --name $(CLUSTER_NAME)
	@kind load docker-image sentinel-pay-api:local --name $(CLUSTER_NAME)

k8s-deploy: k8s-generate-secrets
	@kubectl apply -f infrastructure/kubernetes/secrets.yaml
	@kubectl apply -k infrastructure/kubernetes/

k8s-smoke-test:
	@bash scripts/deployment/smoke-test.sh $(NAMESPACE)

k8s-clean:
	@kind delete cluster --name $(CLUSTER_NAME)

helm-deploy:
	@helm upgrade --install sentinelops infrastructure/helm/sentinelops \
		--namespace $(NAMESPACE) --create-namespace

test-backend:
	@(cd backend/api && python -m pytest -v)

test-payflow:
	@(cd applications/payflow/payment-service && python -m pytest -v)

test-dashboard:
	@(cd dashboard && npm test)
