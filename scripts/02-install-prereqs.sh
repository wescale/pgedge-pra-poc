#!/usr/bin/env bash
# 02 - Prérequis sur les DEUX clusters :
#      CloudNativePG, cert-manager, MetalLB, patch CoreDNS (DNS cross-cluster simulé)
set -euo pipefail
cd "$(dirname "$0")/.."

CNPG_MANIFEST="https://raw.githubusercontent.com/cloudnative-pg/cloudnative-pg/release-1.29/releases/cnpg-1.29.1.yaml"
CERT_MANAGER_MANIFEST="https://github.com/cert-manager/cert-manager/releases/latest/download/cert-manager.yaml"
METALLB_MANIFEST="https://raw.githubusercontent.com/metallb/metallb/v0.14.9/config/manifests/metallb-native.yaml"

for region in a b; do
  CTX="kind-region-${region}"
  echo "=== ${CTX} : CloudNativePG ==="
  kubectl --context "${CTX}" apply --server-side -f "${CNPG_MANIFEST}"

  echo "=== ${CTX} : cert-manager ==="
  kubectl --context "${CTX}" apply -f "${CERT_MANAGER_MANIFEST}"
  kubectl --context "${CTX}" wait --for=condition=Available deployment \
    -n cert-manager cert-manager cert-manager-cainjector cert-manager-webhook --timeout=180s

  echo "=== ${CTX} : MetalLB ==="
  kubectl --context "${CTX}" apply -f "${METALLB_MANIFEST}"
  kubectl --context "${CTX}" wait --for=condition=Available deployment \
    -n metallb-system controller --timeout=180s
  kubectl --context "${CTX}" apply -f "manifests/metallb-region-${region}.yaml"

  echo "=== ${CTX} : patch CoreDNS (n1/n2.pgedge.local) ==="
  # Simule le DNS cross-cluster (Cilium ClusterMesh / Submariner en prod)
  kubectl --context "${CTX}" -n kube-system get configmap coredns -o yaml \
    | sed 's/ready$/ready\n        hosts {\n          172.18.255.200 n1.pgedge.local\n          172.18.255.220 n2.pgedge.local\n          fallthrough\n        }/' \
    | kubectl --context "${CTX}" apply -f -
  kubectl --context "${CTX}" -n kube-system rollout restart deployment coredns
done

echo "Prérequis installés sur les deux clusters."
