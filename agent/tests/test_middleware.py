import asyncio

import pytest
from agent_framework import MiddlewareFailure

from advisor.errors import ToolFailure
from advisor.middleware import fail_run_on_tool_failure


def run(coro):
    return asyncio.run(coro)


def test_tool_failure_aborts_run():
    async def nxt():
        raise ToolFailure("boom")

    with pytest.raises(MiddlewareFailure):
        run(fail_run_on_tool_failure(object(), nxt))


def test_other_errors_pass_through_unchanged():
    async def nxt():
        raise ValueError("bad args")

    with pytest.raises(ValueError):
        run(fail_run_on_tool_failure(object(), nxt))


def test_success_passes_through():
    called = []

    async def nxt():
        called.append(True)

    run(fail_run_on_tool_failure(object(), nxt))
    assert called == [True]
