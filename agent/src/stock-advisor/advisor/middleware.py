"""Make tool failures fail the whole agent run.

By default Agent Framework converts a tool exception into an "Error: Function failed." tool result
and lets the model carry on, so the request still succeeds. ToolFailure is re-raised as
MiddlewareFailure (the framework's documented fail-closed escape) so the request fails instead.
The tool's own execute_tool span still records the ToolFailure.
"""
from agent_framework import MiddlewareFailure, function_middleware

from .errors import ToolFailure


@function_middleware
async def fail_run_on_tool_failure(context, call_next) -> None:
    try:
        await call_next()
    except ToolFailure as exc:
        raise MiddlewareFailure(str(exc)) from exc
