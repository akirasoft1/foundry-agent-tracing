#!/usr/bin/env bash
# Creates a container registry attached to your AKS cluster, and the caller's workload identity.
. "$(dirname "$0")/../scripts/lib.sh"
need AKS_RG AKS_NAME AZURE_RESOURCE_GROUP AZURE_LOCATION FOUNDRY_ACCOUNT_NAME
RG=$AZURE_RESOURCE_GROUP
ISSUER=$(azs aks show -g "$AKS_RG" -n "$AKS_NAME" --query oidcIssuerProfile.issuerUrl -o tsv)
WI=$(azs aks show -g "$AKS_RG" -n "$AKS_NAME" --query securityProfile.workloadIdentity.enabled -o tsv)
[ -n "$ISSUER" ] && [ "$WI" = true ] || { echo "Enable the OIDC issuer and workload identity on $AKS_NAME first" >&2; exit 1; }
[ -n "${ACR_NAME:-}" ] || setenv ACR_NAME "acragenttrace$(openssl rand -hex 4)"
azs acr show -n "$ACR_NAME" -g "$RG" -o none 2>/dev/null || azs acr create -n "$ACR_NAME" -g "$RG" -l "$AZURE_LOCATION" --sku Basic -o none
azs aks update -g "$AKS_RG" -n "$AKS_NAME" --attach-acr "$(azs acr show -n "$ACR_NAME" -g "$RG" --query id -o tsv)" -o none
MI=id-agent-caller
azs identity show -n $MI -g "$RG" -o none 2>/dev/null || azs identity create -n $MI -g "$RG" -l "$AZURE_LOCATION" -o none
grant "$(azs identity show -n $MI -g "$RG" --query principalId -o tsv)" ServicePrincipal "Foundry User" \
  "$(azs cognitiveservices account show -n "$FOUNDRY_ACCOUNT_NAME" -g "$RG" --query id -o tsv)"
azs identity federated-credential show -n agent-caller --identity-name $MI -g "$RG" -o none 2>/dev/null ||
  azs identity federated-credential create -n agent-caller --identity-name $MI -g "$RG" --issuer "$ISSUER" \
    --subject system:serviceaccount:agent-demo:agent-caller --audiences api://AzureADTokenExchange -o none
setenv CALLER_MI_CLIENT_ID "$(azs identity show -n $MI -g "$RG" --query clientId -o tsv)"
echo "Caller identity and registry ready"
