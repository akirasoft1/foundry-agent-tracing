#!/usr/bin/env bash
# Renders agent/azure.yaml, creates the azd environment once, and deploys a new agent version.
. "$(dirname "$0")/../scripts/lib.sh"
need AZURE_AI_PROJECT_ENDPOINT FOUNDRY_PROJECT_ID DT_ENV_ID
scripts/render_agent_config.sh
cd agent
if [ ! -d .azure/tracing ]; then
  # azd init refuses to run inside the template folder, so run it elsewhere and copy the environment in
  WORK=$(mktemp -d); trap 'rm -rf "$WORK"' EXIT
  (cd "$WORK" && azd ai agent init -t "$ROOT/agent/azure.yaml" -p "$FOUNDRY_PROJECT_ID" -d gpt-5-mini --no-prompt -e tracing)
  FOUND=$(find "$WORK" -type d -name .azure | head -1)
  [ -n "$FOUND" ] || { echo "azd did not create an environment" >&2; exit 1; }
  cp -r "$FOUND" .azure
fi
azd deploy stock-advisor -e tracing --no-prompt
