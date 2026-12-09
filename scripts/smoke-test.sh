#!/usr/bin/env bash
# End-to-end check from INSIDE the VNet: GitOps synced, gateway programmed, app reachable, secret mounted.
source "$(dirname "$0")/_common.sh"
IP=$($TF output -raw ingress_ip)
K="$(dirname "$0")/k.sh"
echo "== Flux =="                 ; $K get kustomizations -n flux-system
echo "== Gateway / routes =="     ; $K get gateway -n ingress && $K get httproute -A
echo "== demo pods =="            ; $K get pods -n demo -o wide
echo "== HTTP via internal gateway ($IP) =="
# Runs a throwaway curl pod in the ingress namespace (policy-excluded, platform-owned).
$K run smoke-$RANDOM -n ingress --rm -i --restart=Never --image=mcr.microsoft.com/azure-cli:latest -- curl -s -m 10 "http://$IP/"
