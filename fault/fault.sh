#!/usr/bin/env bash
# Usage: fault/fault.sh break|restore|status
# break adds one outbound NSG deny rule (TCP 443) for the addresses your Foundry endpoint resolves to.
# It affects EVERY workload on that subnet that uses those addresses. Use a disposable cluster.
. "$(dirname "$0")/../scripts/lib.sh"
need AKS_RG AKS_NAME FOUNDRY_ACCOUNT_NAME
RULE=deny-agent-egress-test
NRG=${NSG_RG:-$(azs aks show -g "$AKS_RG" -n "$AKS_NAME" --query nodeResourceGroup -o tsv)}
if [ -z "${NSG_NAME:-}" ]; then
  mapfile -t found < <(azs network nsg list -g "$NRG" --query "[?subnets != null && length(subnets) > \`0\`].name" -o tsv)
  [ "${#found[@]}" -eq 1 ] || { echo "Found ${#found[@]} subnet NSGs in $NRG. Set NSG_RG and NSG_NAME in .env." >&2; exit 1; }
  NSG_NAME=${found[0]}
fi
case "${1:-}" in
  break)
    [ "${I_OWN_THIS_CLUSTER:-}" = yes ] || { echo "This blocks real traffic. Re-run with I_OWN_THIS_CLUSTER=yes" >&2; exit 1; }
    mapfile -t ips < <(python3 -c 'import socket,sys; print("\n".join(sorted({a[4][0] for a in socket.getaddrinfo(sys.argv[1],443,socket.AF_INET)})))' "$FOUNDRY_ACCOUNT_NAME.services.ai.azure.com")
    [ "${#ips[@]}" -gt 0 ] && [ -n "${ips[0]}" ] || { echo "Could not resolve the Foundry endpoint" >&2; exit 1; }
    if [ -n "${DT_ENV_ID:-}" ]; then
      dt=$(python3 -c 'import socket,sys; print("\n".join({a[4][0] for a in socket.getaddrinfo(sys.argv[1],443,socket.AF_INET)}))' "$DT_ENV_ID.live.dynatrace.com" 2>/dev/null || true)
      for ip in "${ips[@]}"; do if grep -qxF "$ip" <<< "$dt"; then echo "$ip is also a Dynatrace address; stopping" >&2; exit 1; fi; done
    fi
    azs network nsg rule create -g "$NRG" --nsg-name "$NSG_NAME" -n "$RULE" --priority "${RULE_PRIORITY:-100}" \
      --direction Outbound --access Deny --protocol Tcp --source-address-prefixes '*' --source-port-ranges '*' \
      --destination-address-prefixes "${ips[@]}" --destination-port-ranges 443 -o none
    echo "Blocked TCP 443 to ${ips[*]} on $NSG_NAME. Undo with: fault/fault.sh restore" ;;
  restore)
    azs network nsg rule delete -g "$NRG" --nsg-name "$NSG_NAME" -n "$RULE"
    echo "Removed $RULE from $NSG_NAME" ;;
  status)
    n=$(azs network nsg rule list -g "$NRG" --nsg-name "$NSG_NAME" --query "length([?name=='$RULE'])" -o tsv)
    if [ "$n" = 0 ]; then echo "No test rule on $NSG_NAME"; else echo "Test rule IS active on $NSG_NAME"; fi ;;
  *) echo "Usage: fault/fault.sh break|restore|status" >&2; exit 2 ;;
esac
