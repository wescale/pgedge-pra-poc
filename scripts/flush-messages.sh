#!/usr/bin/env bash
# flush-messages.sh - Vide la table public.messages.
#   TRUNCATE est exécuté sur n1 (region-a) ; spock réplique la suppression
#   sur n2 (region-b) via la replication set "default".
set -euo pipefail

NS="pgedge"

run_psql() {
  local ctx="$1" pod="$2" sql="$3"
  kubectl --context "${ctx}" -n "${NS}" exec "${pod}" -c postgres -- \
    psql -U postgres -d app -v ON_ERROR_STOP=1 -c "${sql}"
}

echo "=== Flush de public.messages sur n1 (region-a) ==="
run_psql kind-region-a pgedge-n1-1 "TRUNCATE public.messages;"

echo "Table vidée — spock réplique le TRUNCATE sur region-b automatiquement."
