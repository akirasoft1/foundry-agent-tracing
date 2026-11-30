#!/usr/bin/env bash
# Checks the Dynatrace token, then stores it in Foundry connection "dt-otlp". Prints nothing secret.
. "$(dirname "$0")/../scripts/lib.sh"
need DT_ENV_ID DT_OTLP_TOKEN FOUNDRY_PROJECT_ID
BODY=$(mktemp); CFG=$(mktemp); chmod 600 "$BODY" "$CFG"; trap 'rm -f "$BODY" "$CFG"' EXIT
# header goes through a 0600 file so the token never appears in the process list
printf 'header = "Authorization: Bearer %s"\n' "$DT_OTLP_TOKEN" > "$CFG"
code=$(curl -s -o /dev/null -w '%{http_code}' -K "$CFG" -X POST \
  "https://$DT_ENV_ID.live.dynatrace.com/api/v2/otlp/v1/traces" \
  -H 'Content-Type: application/x-protobuf' --data-binary '')
case "$code" in
  200|400) echo "Dynatrace token accepted ($code)" ;;
  *) echo "Dynatrace rejected the token or scope (HTTP $code)" >&2; exit 1 ;;
esac
python3 - "$BODY" <<'PY'
import json, os, sys
json.dump({"properties": {
    "category": "CustomKeys", "authType": "CustomKeys", "target": "_", "isSharedToAll": False,
    "credentials": {"keys": {"otlp_headers": "Authorization=Bearer%20" + os.environ["DT_OTLP_TOKEN"]}},
    "metadata": {"purpose": "Dynatrace OTLP export auth header"}}}, open(sys.argv[1], "w"))
PY
az rest --method put --url "https://management.azure.com$FOUNDRY_PROJECT_ID/connections/dt-otlp?api-version=2025-06-01" \
  --body @"$BODY" -o none
echo "Foundry connection dt-otlp saved"
