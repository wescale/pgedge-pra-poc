#!/usr/bin/env bash
# 04 - Copie des secrets de certificats clients de la région A vers la région B.
#      Indispensable : les utilisateurs managés (app, admin, pgedge) s'authentifient
#      par certificat client, et la CA doit être identique sur les deux clusters.
#      En production : External Secrets Operator, Vault, ou pipeline GitOps sécurisé.
set -euo pipefail

SRC_CTX="kind-region-a"
DST_CTX="kind-region-b"
NS="pgedge"

kubectl --context "${DST_CTX}" create namespace "${NS}" --dry-run=client -o yaml \
  | kubectl --context "${DST_CTX}" apply -f -

# La liste des secrets dépend des utilisateurs managés configurés dans le chart.
# streaming-replica-client-cert est REQUIS : sans lui, le cluster CNPG distant
# reste en "Unable to create required cluster objects".
SECRETS=(
  client-ca-key-pair
  pgedge-client-cert
  admin-client-cert
  app-client-cert
  streaming-replica-client-cert
)

for secret in "${SECRETS[@]}"; do
  echo "=== Copie du secret ${secret} ==="
  kubectl --context "${SRC_CTX}" -n "${NS}" get secret "${secret}" -o json \
    | jq 'del(.metadata.uid, .metadata.resourceVersion, .metadata.creationTimestamp,
              .metadata.ownerReferences, .metadata.managedFields, .metadata.annotations)' \
    | kubectl --context "${DST_CTX}" -n "${NS}" apply -f -
done

kubectl --context "${DST_CTX}" -n "${NS}" get secrets

# Vérification : seuls les secrets PAR NODE (pgedge-nX-*) et le secret de
# release Helm doivent différer entre les deux clusters.
echo "=== Diff des secrets A/B (écarts attendus : pgedge-nX-*, sh.helm.release*) ==="
diff <(kubectl --context "${SRC_CTX}" -n "${NS}" get secrets -o name | sort) \
     <(kubectl --context "${DST_CTX}" -n "${NS}" get secrets -o name | sort) || true
