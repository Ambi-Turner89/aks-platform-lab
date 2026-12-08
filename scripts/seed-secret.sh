#!/usr/bin/env bash
# Secret VALUES never go through Terraform (they'd land in state). Admins set them directly.
# Requires admin_source_ip to be your current IP (Key Vault firewall).
source "$(dirname "$0")/_common.sh"
KV=$($TF output -raw key_vault_name)
VALUE="${1:-Hello from Key Vault via Workload Identity}"
az keyvault secret set --vault-name "$KV" --name demo-message --value "$VALUE" -o none
echo "Set demo-message in $KV"
