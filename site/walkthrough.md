# Trace a Foundry agent, then break it

Build a Microsoft Foundry hosted agent, trace it end to end in Dynatrace, block its network path on purpose, and investigate what changed. Companion to the webinar [Achieve Zero-Ops with Dynatrace and Microsoft](https://www.dynatrace.com/resources/achieve-zero-ops-with-dynatrace-and-microsoft-20065084/). [View the slides](slides/).

Parts 1 to 3 work without Azure SRE Agent. Use a disposable environment that you own: the fault blocks real traffic.

## Before you start

| You need | Used for |
| --- | --- |
| An Azure subscription where you can create resources and assign roles | Everything |
| A Dynatrace SaaS environment and permission to create a platform token | Everything |
| An AKS cluster with the Dynatrace Operator, OneAgent, OIDC issuer and workload identity | Parts 2 to 5 |
| bash 4+, Azure CLI, `kubectl`, `envsubst`, Python 3 and [uv](https://docs.astral.sh/uv/) | Scripts |
| `azd` with the `azure.ai.agents` extension | Part 1 |
| Azure SRE Agent | Part 5, optional |

On Windows, use WSL. macOS ships an older bash, so install a current one.

**Safety and cost**

- Part 4 blocks HTTPS from a whole subnet to addresses that other Azure AI services in the region can share.
- Use synthetic prompts. In our tests, prompt and response text reached Dynatrace with sensitive-data capture off.
- Our load, about 17 requests a minute, cost roughly $15 to $40 a day for the model alone. Scale it to zero when you finish.

Tested in parts in November 2026 with `azd` 1.37.3 and agents extension 1.1.0. Check current documentation if a command differs.

## Part 1: Deploy a traced agent

```bash
git clone https://github.com/akirasoft1/foundry-agent-tracing
cd foundry-agent-tracing
cp .env.example .env
az login
azd extension install azure.ai.agents
azd config set auth.useAzCliAuth true
```

Create a Dynatrace **platform token** with `openpipeline:traces:ingest`, `openpipeline:logs:ingest` and `openpipeline:metrics:ingest`. Edit `.env` to add it, your environment ID, subscription and cluster. Never commit `.env`.

```bash
infra/01-foundry.sh               # resource group, Foundry project, model
infra/02-dynatrace-connection.sh  # checks the token, stores it in Foundry
infra/03-deploy-agent.sh          # deploys the agent
uv run --with httpx --with azure-identity --with python-dotenv scripts/ask.py "What is ETRD trading at?"
```

The agent is in `agent/`. Its three tools return made-up, repeatable data. The telemetry is all in `agent/azure.yaml.tmpl`:

```yaml
ENABLE_INSTRUMENTATION: 'true'
OTEL_EXPORTER_OTLP_ENDPOINT: https://<env-id>.live.dynatrace.com/api/v2/otlp
OTEL_EXPORTER_OTLP_PROTOCOL: http/protobuf
OTEL_EXPORTER_OTLP_METRICS_TEMPORALITY_PREFERENCE: delta
OTEL_EXPORTER_OTLP_HEADERS: $${{connections.dt-otlp.credentials.otlp_headers}}
```

The double `$$` is deliberate: `azd` rejected the documented single-dollar form.

## Part 2: Call it from AKS

```bash
infra/04-caller-identity.sh  # registry attached to your cluster, workload identity
infra/05-deploy-caller.sh    # builds and deploys the caller and load generator
```

These change your cluster: they attach a registry and create namespace `agent-demo`, which OneAgent must monitor.

The caller (`caller/src/app.js`) shows four things worth copying:

1. It uses workload identity, with no stored secret.
2. It sends `store: false`, avoiding a storage write that caused intermittent 500s for us.
3. It treats any `status` other than `completed` as a failure, because a failed run can return HTTP 200.
4. It times out after 110 seconds with a 504, and logs Azure request IDs but never the token.

## Part 3: Verify and alert

Run this in a Dynatrace notebook:

```
fetch spans, from:now()-1h
| filter dt.service.name == "stock-advisor"
| summarize count(), by:{span.kind}
```

Then open a trace for `agent-caller`. The caller, `invoke_agent`, `chat` and `execute_tool` spans should share a trace ID. A gap before `invoke_agent` is normal.

We saw only `internal` spans from the agent, so Dynatrace had no request metrics for it. Alert on the caller. Our thresholds are in `dynatrace/anomaly-detection-caller.json` (schema `builtin:anomaly-detection.services`): failure rate 10%, response time 25 seconds, slowest 10% 36 seconds, at least 5 requests a minute. Set the response times from your own baseline. They apply per endpoint.

## Part 4: Stage the fault

```bash
fault/fault.sh status
I_OWN_THIS_CLUSTER=yes fault/fault.sh break
fault/fault.sh restore
```

`break` adds one outbound deny rule to the node subnet's network security group (NSG). If the script can't pick a single NSG, set `NSG_RG` and `NSG_NAME` in `.env`.

| After `break` | What we saw |
| --- | --- |
| Under 30 seconds | New connections time out |
| About 2 minutes | First 504s |
| 4 to 11 minutes | Dynatrace problems visible: "Failure rate increase", "Response time degradation" or both |
| Throughout | Dynatrace data kept arriving |
| After `restore` | Calls work at once; problems close within minutes |

Failed traces have no `invoke_agent` span, because the request never reaches the agent. The root cause Dynatrace named for us was "Requests to public networks". Look in the NSG rules and the Azure Activity Log for the change.

## Part 5: Add Azure SRE Agent

1. Create an agent that covers the cluster and its node resource group, in **review** mode.
2. Give its identity read access, plus **Network Contributor on the one NSG only**.
3. Make sure the approver holds **SRE Agent Administrator**.
4. Connect Dynatrace so the agent can query your data.
5. Paste the problem into a chat, or set up the Cloud SRE Agents community app (a preview when we used it). Its identity needs **SRE Agent Standard User**.
6. Adapt `sre-agent/custom-instructions.md`.

Check the evidence before you approve: the exact change, its timing, and what was ruled out. Results vary. In our tests it found the rule and matched it to the first failed call. It also declined to act on a change it judged deliberate, and paused when a read wasn't authorized. It saves knowledge between investigations, so a second run isn't a fresh test.

## Troubleshooting

| Symptom | Check |
| --- | --- |
| No agent spans | `ENABLE_INSTRUMENTATION`, the `.live.` endpoint, token scopes |
| Spans but no metrics | Delta temporality |
| Pods can't get a token | Service account annotation, pod label, federated credential |
| No Dynatrace problem | Traffic, thresholds, an older problem still open |
| Calls succeed after `break` | Right NSG, current address |
| SRE agent stops responding | A pending authorization; set the chat filter **Created by** to all authors |

## Clean up

```bash
fault/fault.sh restore          # if the rule is still active
kubectl delete namespace agent-demo
az aks update -g <aks-rg> -n <aks-name> --detach-acr <acr-name>
az group delete -n <resource-group>   # check what's in it first
```

Then revoke the Dynatrace token and remove the SRE agent's role on the NSG.

## Further reading

- [Configure hosted agent telemetry](https://learn.microsoft.com/en-us/azure/foundry/agents/how-to/configure-hosted-agent-telemetry?tabs=otlp-export)
- [Dynatrace OTLP API](https://docs.dynatrace.com/docs/ingest-from/opentelemetry/otlp-api)
- [Azure SRE Agent run modes](https://learn.microsoft.com/en-us/azure/sre-agent/run-modes) and [permissions](https://learn.microsoft.com/en-us/azure/sre-agent/permissions)
- [Foundry samples](https://github.com/microsoft-foundry/foundry-samples)

## License

The code is available under the [Apache License 2.0](https://github.com/akirasoft1/foundry-agent-tracing/blob/main/LICENSE).
