# pgedge-pra-poc

POC accompagnant l'article « PRA multi-région avec pgEdge : un POC
active-active sur Kubernetes »

## Prérequis

`docker`, `kind`, `kubectl`, `helm`, `jq`.

Vérifier que le réseau Docker `kind` utilise bien `172.18.0.0/16`
(`docker network inspect kind`) — sinon adapter `manifests/metallb-*.yaml`
et les IPs dans `scripts/02-install-prereqs.sh`.

## Déroulé

```bash
./scripts/01-create-clusters.sh         # 2 clusters kind
./scripts/02-install-prereqs.sh         # CNPG, cert-manager, MetalLB, CoreDNS
./scripts/08-observability.sh           # (optionnel mais recommandé)
./scripts/03-deploy-pgedge-region-a.sh  # pgEdge région A (certs)
./scripts/04-copy-certs.sh              # secrets A -> B
./scripts/05-deploy-pgedge-region-b.sh  # pgEdge région B (init Spock)
./scripts/06-init-schema.sh             # DDL + replication set
./scripts/07-deploy-app.sh              # app de test dans chaque région
```

## Nettoyage

```bash
kind delete cluster --name region-a
kind delete cluster --name region-b
```

## Notes

- Testé avec pgEdge Helm chart v0.2.x, CNPG 1.29.1, kind ≥ 0.27.
- Les noms de pods (`pgedge-n1-1`), de services (`pgedge-n1-rw`) et de secrets
  CA (`pgedge-n1-ca`) découlent de `appName: pgedge` + nom du node ; à vérifier
  avec `kubectl get clusters,svc,secrets -n pgedge` si vous renommez.
- La base par défaut et l'utilisateur applicatif (`app`) correspondent aux
  défauts du chart ; adapter `PG_DSN` dans les manifestes app si vous les
  personnalisez dans les values.
