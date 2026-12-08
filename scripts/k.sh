#!/usr/bin/env bash
# kubectl for a PRIVATE cluster, no VPN/jumpbox needed: runs inside the cluster via ARM,
# authenticated with your Entra identity and audited.
#   ./scripts/k.sh get pods -A
#   ./scripts/k.sh -f gitops/tenants/demo/app/route.yaml apply -f route.yaml   (attach a file first)
source "$(dirname "$0")/_common.sh"
FILES=()
if [[ "${1:-}" == "-f" ]]; then FILES=(--file "$2"); shift 2; fi
az aks command invoke -g "$RG" -n "$AKS" "${FILES[@]}" --command "kubectl $*" --query logs -o tsv
