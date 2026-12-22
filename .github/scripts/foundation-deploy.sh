#!/usr/bin/env bash
# Plans, and with "apply" applies, the foundation baselines of one environment:
# the platform account first, then governance, then each domain (ADR 018).
#
#   .github/scripts/foundation-deploy.sh plan  CONFIG
#   .github/scripts/foundation-deploy.sh apply CONFIG
#
# CONFIG is a tfvars JSON file like platform/foundation/roots/example.tfvars.json.
# The S3 backend uses the current credentials, which must reach the state
# bucket in the platform account. Each root's provider assumes the admin role
# in its own account.
set -euo pipefail

usage() {
  echo "usage: $0 plan|apply CONFIG" >&2
  exit 2
}

[[ $# -eq 2 ]] || usage
action=$1
[[ $action == plan || $action == apply ]] || usage
[[ -f $2 ]] || { echo "no such file: $2" >&2; exit 2; }

config=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
roots=$(cd "$(dirname "$0")/../../platform/foundation/roots" && pwd)

org=$(jq -er .config.org "$config")
region=$(jq -er .config.region "$config")
platform_account=$(jq -er .config.platform.account_id "$config")

# The same name as modules/secure-bucket gives the state bucket.
case $region in
  me-south-1 | me-central-1) bucket="$org-tfstate-$platform_account" ;;
  *) bucket="$org-tfstate-$platform_account-$region-an" ;;
esac

# deploy ROOT_DIR STATE_KEY [PLAN_ARGS...]
deploy() {
  local dir=$1 key=$2
  shift 2
  echo "::group::$key"
  terraform -chdir="$dir" init -input=false -reconfigure \
    -backend-config="bucket=$bucket" \
    -backend-config="key=$key" \
    -backend-config="region=$region"
  terraform -chdir="$dir" plan -input=false -lock-timeout=5m \
    -var-file="$config" -out=.terraform/foundation.tfplan "$@"
  if [[ $action == apply ]]; then
    terraform -chdir="$dir" apply -input=false -lock-timeout=5m .terraform/foundation.tfplan
  fi
  echo "::endgroup::"
}

deploy "$roots/shared-platform" platform/foundation/shared-platform/terraform.tfstate
deploy "$roots/governance" platform/foundation/governance/terraform.tfstate

# Domain names are slugs (ADR 016), so word splitting is safe. A "while read"
# loop would let terraform read the remaining names from standard input.
for domain in $(jq -r '.config.domains // {} | keys[]' "$config"); do
  deploy "$roots/domain" "platform/foundation/domain/$domain/terraform.tfstate" -var="domain=$domain"
done
