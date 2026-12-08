#!/usr/bin/env bash
source "$(dirname "$0")/_common.sh"
az aks start -g "$RG" -n "$AKS"
