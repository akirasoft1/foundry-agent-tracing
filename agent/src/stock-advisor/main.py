"""Stock Advisor: a Foundry hosted agent (Microsoft Agent Framework, Responses protocol).

Telemetry: no exporter code here. Agent Framework instrumentation is switched on with
ENABLE_INSTRUMENTATION and exported by the Foundry hosting runtime to App Insights and/or the
OTLP endpoint configured via OTEL_EXPORTER_OTLP_* env vars on the agent version.
"""
import asyncio
import os

from agent_framework import Agent, tool
from agent_framework.foundry import FoundryChatClient
from agent_framework_foundry_hosting import ResponsesHostServer
from azure.identity import DefaultAzureCredential
from dotenv import load_dotenv

from advisor.middleware import fail_run_on_tool_failure
from advisor.tools import TOOLS

load_dotenv()

INSTRUCTIONS = (
    "You are Stock Advisor, a stock-broker assistant. Always use the tools for prices, "
    "portfolios and news; never invent numbers. Answer in at most 4 sentences."
)


async def main() -> None:
    client = FoundryChatClient(
        project_endpoint=os.environ["FOUNDRY_PROJECT_ENDPOINT"],
        model=os.environ["AZURE_AI_MODEL_DEPLOYMENT_NAME"],
        credential=DefaultAzureCredential(),
    )
    agent = Agent(
        client=client,
        instructions=INSTRUCTIONS,
        tools=[tool(approval_mode="never_require")(f) for f in TOOLS],
        middleware=[fail_run_on_tool_failure],
        default_options={"store": False},
    )
    await ResponsesHostServer(agent).run_async()


if __name__ == "__main__":
    asyncio.run(main())
