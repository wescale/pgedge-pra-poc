#!/usr/bin/env bash
# 07 - Build de l'image de l'app de test, chargement dans les deux clusters kind,
#      déploiement d'une instance par région.
set -euo pipefail
cd "$(dirname "$0")/.."

IMAGE="pgedge-poc-app:1.0.0"

docker build -t "${IMAGE}" app/
kind load docker-image "${IMAGE}" --name region-a
kind load docker-image "${IMAGE}" --name region-b

kubectl --context kind-region-a apply -f manifests/app-region-a.yaml
kubectl --context kind-region-b apply -f manifests/app-region-b.yaml

kubectl --context kind-region-a -n pgedge rollout status deploy/poc-app
kubectl --context kind-region-b -n pgedge rollout status deploy/poc-app

cat <<'EOF'

Accès aux deux UIs (dans deux terminaux) :
  kubectl --context kind-region-a -n pgedge port-forward svc/poc-app 8081:8080
  kubectl --context kind-region-b -n pgedge port-forward svc/poc-app 8082:8080

  -> http://localhost:8081  (région A)
  -> http://localhost:8082  (région B)
EOF
