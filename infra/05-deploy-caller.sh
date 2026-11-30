#!/usr/bin/env bash
# Builds the caller image in your registry and deploys the caller and load generator.
# Uses its own kubeconfig for the cluster in .env, so your current context is never touched.
. "$(dirname "$0")/../scripts/lib.sh"
need AKS_RG AKS_NAME ACR_NAME CALLER_MI_CLIENT_ID AZURE_AI_PROJECT_ENDPOINT
export IMAGE_TAG=${IMAGE_TAG:-$(date -u +%Y%m%d%H%M%S)}
KUBECONFIG=$(mktemp); export KUBECONFIG; trap 'rm -f "$KUBECONFIG"' EXIT
azs aks get-credentials -g "$AKS_RG" -n "$AKS_NAME" --file "$KUBECONFIG" --overwrite-existing
azs acr build -r "$ACR_NAME" -t "agent-caller:$IMAGE_TAG" caller -o none
for f in namespace serviceaccount caller loadgen; do
  envsubst '${CALLER_MI_CLIENT_ID} ${ACR_NAME} ${IMAGE_TAG} ${AZURE_AI_PROJECT_ENDPOINT}' < "k8s/$f.yaml" | kubectl apply -f -
done
kubectl -n agent-demo rollout status deploy/agent-caller --timeout=180s
kubectl -n agent-demo rollout status deploy/agent-loadgen --timeout=180s
