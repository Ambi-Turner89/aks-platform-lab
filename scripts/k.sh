#!/usr/bin/env bash
# kubectl for a PRIVATE cluster, no VPN/jumpbox needed: runs inside the cluster via ARM,
# authenticated with your Entra identity and audited.
#   ./scripts/k.sh get pods -A
#   ./scripts/k.sh -f burst.yaml apply -f burst.yaml      (attach a local file first)
# Uses --no-wait + polling because some Azure CLI versions fail with
# "Operation returned an invalid status 'OK'" when waiting for command invoke.
source "$(dirname "$0")/_common.sh"
FILES=()
if [[ "${1:-}" == "-f" ]]; then FILES=(--file "$2"); shift 2; fi

OUT=$(az aks command invoke -g "$RG" -n "$AKS" "${FILES[@]}" --no-wait --command "kubectl $*" 2>&1)
ID=$(echo "$OUT" | grep -oE '[0-9a-f]{32}' | head -1)
if [[ -z "$ID" ]]; then echo "$OUT"; exit 1; fi

for i in $(seq 1 60); do
  STATE=$(az aks command result -g "$RG" -n "$AKS" -i "$ID" --query provisioningState -o tsv 2>/dev/null)
  case "$STATE" in
    Succeeded) az aks command result -g "$RG" -n "$AKS" -i "$ID" --query logs -o tsv; exit 0 ;;
    Failed)    az aks command result -g "$RG" -n "$AKS" -i "$ID" --query "{reason:reason, logs:logs}" -o yaml; exit 1 ;;
  esac
  sleep 5
done
echo "Timed out waiting for command $ID"; exit 1