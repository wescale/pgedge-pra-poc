#!/usr/bin/env bash
# 05 - Déploiement pgEdge en région B (certs déjà copiés, init Spock sur n1 + n2)
set -euo pipefail
cd "$(dirname "$0")/.."

CTX="kind-region-b"
NS="pgedge"

kubectl --context "${CTX}" -n "${NS}" apply -f manifests/observability/spock-queries-configmap.yaml

helm --kube-context "${CTX}" upgrade --install pgedge pgedge/pgedge \
  --namespace "${NS}" \
  --values helm/values-region-b.yaml \
  --wait


# Vérification de la topologie Spock depuis n2
echo "=== Topologie Spock (vue depuis n2) ==="
kubectl --context "${CTX}" -n "${NS}" exec pgedge-n2-1 -c postgres -- \
  psql -U postgres -d app -c "SELECT node_id, node_name, location FROM spock.node;"
kubectl --context "${CTX}" -n "${NS}" exec pgedge-n2-1 -c postgres -- \
  psql -U postgres -d app -c "SELECT sub_name, sub_enabled FROM spock.subscription;"
