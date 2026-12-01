# Trace a Foundry agent in Dynatrace

A Microsoft Foundry hosted agent that exports OpenTelemetry to Dynatrace, a Kubernetes service that calls it, and a reversible network fault to investigate. Companion to the webinar [Achieve Zero-Ops with Dynatrace and Microsoft](https://www.dynatrace.com/resources/achieve-zero-ops-with-dynatrace-and-microsoft-20065084/).

**[Walkthrough](https://akirasoft1.github.io/foundry-agent-tracing/)** | **[Slides](https://akirasoft1.github.io/foundry-agent-tracing/slides/)**

> Use a disposable environment. The fault blocks real traffic. This is sample code, with no support or warranty.

| Path | What it is |
| --- | --- |
| `agent/` | Hosted agent (Python, Microsoft Agent Framework) with synthetic tools |
| `caller/` | Node.js service and load generator |
| `k8s/` | Kubernetes manifests |
| `infra/` | Setup scripts, run in order |
| `fault/` | Break, restore and check the network fault |
| `dynatrace/` | Example anomaly-detection thresholds |
| `sre-agent/` | Example Azure SRE Agent instructions |
| `site/`, `docs/` | Sources and output for the website |

## Test

```bash
(cd agent && uv run --project src/stock-advisor python -m pytest -q)
(cd caller && npm ci && npm test)
```

## Rebuild the website

Edit `site/`, not `docs/`.

```bash
uv run --with markdown==3.10.2 site/build.py
```

## License

[Apache License 2.0](LICENSE)
