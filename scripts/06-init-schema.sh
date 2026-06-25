#!/usr/bin/env bash
# 06 - Initialisation du schéma applicatif.
#      Le DDL est répliqué par spock : on l'exécute uniquement sur n1 (region-a),
#      spock propage la table et le OWNER sur n2 (region-b) automatiquement.
set -euo pipefail

NS="pgedge"
DDL=$(cat <<'SQL'
CREATE TABLE IF NOT EXISTS public.messages (
    id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    region      text        NOT NULL,
    content     text        NOT NULL,
    created_at  timestamptz NOT NULL DEFAULT now()
);
-- L'app se connecte avec l'utilisateur managé "app" : sans ownership (ou
-- GRANTs), elle prend un "permission denied". DDL et DCL sont LOCAUX à
-- chaque node : à exécuter sur n1 ET n2.
ALTER TABLE public.messages OWNER TO app;
SQL
)

run_psql() {
  local ctx="$1" pod="$2" sql="$3"
  kubectl --context "${ctx}" -n "${NS}" exec "${pod}" -c postgres -- \
    psql -U postgres -d app -v ON_ERROR_STOP=1 -c "${sql}"
}

echo "=== DDL sur n1 (region-a) ==="
run_psql kind-region-a pgedge-n1-1 "${DDL}"
run_psql kind-region-a pgedge-n1-1 \
  "SELECT spock.repset_add_table('default', 'public.messages', true);"

echo "Schéma initialisé — spock réplique la table sur region-b automatiquement."
