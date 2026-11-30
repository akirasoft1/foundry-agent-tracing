"""Exceptions raised by advisor tools."""


class ToolFailure(RuntimeError):
    """A tool could not produce a result; the agent run must fail rather than answer without it."""
