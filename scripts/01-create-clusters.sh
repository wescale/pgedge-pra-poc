#!/usr/bin/env bash
# 01 - Création des deux clusters kind (region-a, region-b)
set -euo pipefail
cd "$(dirname "$0")/.."

kind create cluster --config kind/kind-region-a.yaml
kind create cluster --config kind/kind-region-b.yaml

# Les deux clusters partagent le réseau Docker "kind" : on vérifie le subnet
# utilisé par MetalLB (les pools 172.18.255.x doivent en faire partie).
echo "--- Subnet du réseau Docker 'kind' (adapter manifests/metallb-*.yaml si != 172.18.0.0/16) ---"
docker network inspect kind --format '{{range .IPAM.Config}}{{.Subnet}} {{end}}'

kubectl cluster-info --context kind-region-a
kubectl cluster-info --context kind-region-b
