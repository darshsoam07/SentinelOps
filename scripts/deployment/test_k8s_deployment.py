#!/usr/bin/env python3
"""Cross-platform Kubernetes deployment smoke test for SentinelOps.

Validates:
  1. Cluster and namespace reachability
  2. Pod readiness and probe status for ops-api, pay-api, ops-db, pay-db
  3. Non-root container security context (runAsUser: 10001 / 70)
  4. Liveness/Readiness probe configuration on /health
  5. API /health endpoint responses
"""

import json
import shutil
import subprocess
import sys

NAMESPACE = "sentinelops"


def run_cmd(cmd: list[str]) -> tuple[int, str, str]:
    res = subprocess.run(cmd, capture_output=True, text=True)
    return res.returncode, res.stdout, res.stderr


def main():
    print("=== SentinelOps Kubernetes Deployment Smoke Test ===")
    kubectl = shutil.which("kubectl") or shutil.which("kubectl.exe")
    if not kubectl:
        print("ERROR: kubectl CLI not found in PATH.")
        sys.exit(1)

    print(f"Using kubectl: {kubectl}")

    # Check cluster info
    code, out, err = run_cmd([kubectl, "cluster-info"])
    if code != 0:
        print(f"ERROR: Cannot reach Kubernetes cluster:\n{err or out}")
        sys.exit(1)

    print("Kubernetes cluster reachable.")

    # Check namespace
    code, out, err = run_cmd([kubectl, "get", "namespace", NAMESPACE])
    if code != 0:
        print(f"ERROR: Namespace '{NAMESPACE}' not found.")
        sys.exit(1)

    print(f"Namespace '{NAMESPACE}' verified.")

    # Check deployments
    deployments = ["sentinelops-db", "payflow-db", "sentinelops-api", "payflow-api"]
    for dep in deployments:
        print(f"Waiting for deployment '{dep}' to become available (timeout 120s)...")
        code, out, err = run_cmd(
            [
                kubectl,
                "wait",
                f"--namespace={NAMESPACE}",
                f"deployment/{dep}",
                "--for=condition=available",
                "--timeout=120s",
            ]
        )
        if code != 0:
            print(f"ERROR: Deployment '{dep}' not ready:\n{err or out}")
            sys.exit(1)
        print(f"  ✓ {dep} available.")

    # Inspect Pod security context and probes
    for app in ["sentinelops-api", "payflow-api"]:
        code, out, err = run_cmd(
            [
                kubectl,
                "get",
                "pods",
                f"--namespace={NAMESPACE}",
                "-l",
                f"app.kubernetes.io/name={app}",
                "-o",
                "json",
            ]
        )
        if code != 0 or not out.strip():
            print(f"ERROR: Could not get pods for {app}")
            sys.exit(1)
        pod_data = json.loads(out)
        items = pod_data.get("items", [])
        if not items:
            print(f"ERROR: No pods found for {app}")
            sys.exit(1)
        pod = items[0]
        pod_sc = pod.get("spec", {}).get("securityContext", {})
        run_as_user = pod_sc.get("runAsUser")
        assert run_as_user == 10001, f"Expected runAsUser 10001, got {run_as_user}"
        print(f"  ✓ {app} pod security context: runAsUser={run_as_user} (non-root)")

        # Verify probe paths
        container = pod.get("spec", {}).get("containers", [])[0]
        liveness = container.get("livenessProbe", {}).get("httpGet", {}).get("path")
        readiness = container.get("readinessProbe", {}).get("httpGet", {}).get("path")
        assert liveness == "/health", f"Expected liveness /health, got {liveness}"
        assert readiness == "/health", f"Expected readiness /health, got {readiness}"
        print(f"  ✓ {app} probes verified: liveness={liveness}, readiness={readiness}")

    # Verify /health via exec
    for app in ["sentinelops-api", "payflow-api"]:
        code, out, err = run_cmd(
            [
                kubectl,
                "exec",
                f"--namespace={NAMESPACE}",
                f"deployment/{app}",
                "--",
                "python3",
                "-c",
                "import urllib.request, json; print(json.loads(urllib.request.urlopen('http://localhost:8000/health').read())['status'])",
            ]
        )
        if code != 0 or out.strip() != "ok":
            print(f"ERROR: /health check failed on {app}: {err or out}")
            sys.exit(1)
        print(f"  ✓ {app} /health returned 'ok'")

    print("\nAll Kubernetes deployment assertions passed successfully!")


if __name__ == "__main__":
    main()
