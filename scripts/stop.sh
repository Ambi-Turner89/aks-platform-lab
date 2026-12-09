#!/usr/bin/env bash
# Deallocate nodes (VM cost -> $0). LB, IPs, private endpoint, disks, ACR keep billing a little.
source "$(dirname "$0")/_common.sh"
az aks stop -g "$RG" -n "$AKS"
