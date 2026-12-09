#!/usr/bin/env bash
# Cheapest: destroy the lab (state storage + GitHub identities from /bootstrap are kept).
# Rebuild = re-run the terraform-apply workflow (~15-20 min). Flux restores every workload from git.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && (pwd -W 2>/dev/null || pwd))"
terraform -chdir="$ROOT/envs/lab" destroy
