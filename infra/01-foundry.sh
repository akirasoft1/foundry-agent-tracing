#!/usr/bin/env bash
# Creates the resource group, Foundry account, project and model deployment, and gives you access.
. "$(dirname "$0")/../scripts/lib.sh"
need AZURE_LOCATION AZURE_RESOURCE_GROUP FOUNDRY_PROJECT_NAME MODEL_VERSION
RG=$AZURE_RESOURCE_GROUP; LOC=$AZURE_LOCATION
[ -n "${FOUNDRY_ACCOUNT_NAME:-}" ] || setenv FOUNDRY_ACCOUNT_NAME "foundry-trace-$(openssl rand -hex 3)"
A=$FOUNDRY_ACCOUNT_NAME; P=$FOUNDRY_PROJECT_NAME
azs group create -n "$RG" -l "$LOC" -o none
azs cognitiveservices account show -n "$A" -g "$RG" -o none 2>/dev/null ||
  azs cognitiveservices account create -n "$A" -g "$RG" -l "$LOC" --kind AIServices --sku S0 \
    --custom-domain "$A" --allow-project-management --assign-identity --yes -o none
azs cognitiveservices account project show --name "$A" -g "$RG" --project-name "$P" -o none 2>/dev/null ||
  azs cognitiveservices account project create --name "$A" -g "$RG" --project-name "$P" -l "$LOC" -o none
azs cognitiveservices account deployment show -n "$A" -g "$RG" --deployment-name gpt-5-mini -o none 2>/dev/null ||
  azs cognitiveservices account deployment create -n "$A" -g "$RG" --deployment-name gpt-5-mini \
    --model-name gpt-5-mini --model-version "$MODEL_VERSION" --model-format OpenAI \
    --sku-name GlobalStandard --sku-capacity 100 -o none
ME=$(az ad signed-in-user show --query id -o tsv)
SCOPE=$(azs cognitiveservices account show -n "$A" -g "$RG" --query id -o tsv)
for role in "Foundry User" "Foundry Project Manager"; do grant "$ME" User "$role" "$SCOPE"; done
setenv FOUNDRY_PROJECT_ID "$(azs cognitiveservices account project show --name "$A" -g "$RG" --project-name "$P" --query id -o tsv)"
setenv AZURE_AI_PROJECT_ENDPOINT "https://$A.services.ai.azure.com/api/projects/$P"
echo "Foundry project ready: $AZURE_AI_PROJECT_ENDPOINT"
