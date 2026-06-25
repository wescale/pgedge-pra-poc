#!/usr/bin/env bash
# 03 - Déploiement pgEdge en région A (certs provisionnés ici, Spock non initialisé)
set -euo pipefail
cd "$(dirname "$0")/.."

CTX="kind-region-a"
NS="pgedge"

helm repo add pgedge https://pgedge.github.io/charts
helm repo update

kubectl --context "${CTX}" create namespace "${NS}" --dry-run=client -o yaml \
  | kubectl --context "${CTX}" apply -f -

# ConfigMap de requêtes custom pour l'exporter CNPG (observabilité Spock)
kubectl --context "${CTX}" -n "${NS}" apply -f manifests/observability/spock-queries-configmap.yaml

helm --kube-context "${CTX}" upgrade --install pgedge pgedge/pgedge \
  --namespace "${NS}" \
  --values helm/values-region-a.yaml \
  --wait


kubectl --context "${CTX}" -n "${NS}" get clusters.postgresql.cnpg.io,pods,svc
