#!/usr/bin/env bash
# Fills in agent/azure.yaml. Only the two named variables are replaced, so $${{...}} stays as written.
. "$(dirname "$0")/lib.sh"
need AZURE_AI_PROJECT_ENDPOINT DT_ENV_ID
export DT_OTLP_ENDPOINT="https://$DT_ENV_ID.live.dynatrace.com/api/v2/otlp"
envsubst '${AZURE_AI_PROJECT_ENDPOINT} ${DT_OTLP_ENDPOINT}' < agent/azure.yaml.tmpl > agent/azure.yaml
echo "Wrote agent/azure.yaml"
