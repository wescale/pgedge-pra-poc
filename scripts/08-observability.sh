#!/usr/bin/env bash
# 08 - Observabilité : kube-prometheus-stack sur chaque cluster + alertes PRA.
#      Ce script peut être lancé AVANT ou APRÈS le déploiement pgEdge :
#      s'il est lancé après, il redémarre le controller CNPG pour forcer la
#      réconciliation et la (re)création des PodMonitors (dont le CRD
#      prometheus-operator n'existait pas encore lors du déploiement pgEdge).
set -euo pipefail
cd "$(dirname "$0")/.."

helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update

for region in a b; do
  CTX="kind-region-${region}"
  echo "=== ${CTX} : kube-prometheus-stack ==="
  helm --kube-context "${CTX}" upgrade --install monitoring \
    prometheus-community/kube-prometheus-stack \
    --namespace monitoring --create-namespace \
    --set prometheus.prometheusSpec.podMonitorSelectorNilUsesHelmValues=false \
    --set prometheus.prometheusSpec.ruleSelectorNilUsesHelmValues=false \
    --set grafana.adminPassword=pgedge-poc \
    --wait --timeout 10m

  kubectl --context "${CTX}" apply -f manifests/observability/prometheusrule-pgedge.yaml

  # Si pgEdge était déjà déployé, le CRD PodMonitor n'existait pas encore lors
  # de sa création : CNPG n'a pas pu créer les PodMonitors. On redémarre le
  # controller pour forcer la réconciliation de tous les clusters.
  if kubectl --context "${CTX}" -n cnpg-system get deployment cnpg-controller-manager &>/dev/null; then
    echo "=== ${CTX} : redémarrage CNPG (recréation des PodMonitors) ==="
    kubectl --context "${CTX}" -n cnpg-system rollout restart deployment cnpg-controller-manager
    kubectl --context "${CTX}" -n cnpg-system rollout status deployment cnpg-controller-manager --timeout=120s
  fi
done

cat <<'EOF'

Accès Grafana (admin / pgedge-poc) :
  kubectl --context kind-region-a -n monitoring port-forward svc/monitoring-grafana 3001:80
  kubectl --context kind-region-b -n monitoring port-forward svc/monitoring-grafana 3002:80

Dashboard CNPG officiel à importer : ID 20417 (grafana.com)
EOF
