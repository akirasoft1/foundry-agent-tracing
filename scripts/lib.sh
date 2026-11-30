# Sourced by every script: loads .env and defines helpers.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
[ -f .env ] || { echo "Run: cp .env.example .env   (then fill it in)" >&2; exit 1; }
set -a; . ./.env; set +a
need() { local v; for v in "$@"; do [ -n "${!v:-}" ] || { echo "$v is empty in .env" >&2; exit 1; }; done; }
setenv() { if grep -q "^$1=" .env; then sed -i.bak "s|^$1=.*|$1=$2|" .env && rm -f .env.bak; else echo "$1=$2" >> .env; fi; export "$1=$2"; }
need AZURE_SUBSCRIPTION_ID
azs() { az "$@" --subscription "$AZURE_SUBSCRIPTION_ID"; }
grant() { # principal-id principal-type role scope
  [ -n "$(azs role assignment list --scope "$4" --role "$3" --query "[?principalId=='$1'] | [0].id" -o tsv)" ] ||
    azs role assignment create --assignee-object-id "$1" --assignee-principal-type "$2" --role "$3" --scope "$4" -o none
}
