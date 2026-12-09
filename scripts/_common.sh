# Shared helpers. Reads names from Terraform outputs so nothing is hard-coded.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && (pwd -W 2>/dev/null || pwd))"
TF="terraform -chdir=$ROOT/envs/lab"
RG="${RG:-$($TF output -raw resource_group)}"
AKS="${AKS:-$($TF output -raw cluster_name)}"
