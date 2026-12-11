#!/bin/sh
set -eu
cat <<EOF > /tmp/env.js
window.__ENV__ = {
  SENTINELOPS_API_URL: "${VITE_SENTINELOPS_API_URL:-}",
  PAYFLOW_API_URL: "${VITE_PAYFLOW_API_URL:-}"
};
EOF
