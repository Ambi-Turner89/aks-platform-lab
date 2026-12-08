#!/usr/bin/env bash
# Managed Gateway API CRDs + App Routing's Istio-based Gateway implementation.
# CLI because the azurerm provider may not expose these settings yet. Safe to re-run.
source "$(dirname "$0")/_common.sh"
echo "Enabling Gateway API + App Routing (Istio) on $AKS..."
az aks update -g "$RG" -n "$AKS" --enable-gateway-api --enable-app-routing-istio -o none \
  || { echo "!! Flag names change over time. Check https://learn.microsoft.com/azure/aks/app-routing-gateway-api"; exit 1; }
