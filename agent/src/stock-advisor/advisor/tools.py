"""Stock-broker tools backed by synthetic, deterministic data. No network dependencies."""
from __future__ import annotations

import hashlib
from typing import Annotated

TICKERS = ["ETRD", "DTRC", "AZUR", "FNDR", "OTEL", "GRAL"]
_HEADLINES = [
    "{s} beats quarterly estimates on strong cloud demand",
    "Analysts raise price target for {s}",
    "{s} announces new AI observability partnership",
    "Volatility ahead of {s} investor day",
]


def _seed(*parts: str) -> int:
    return int(hashlib.sha256("|".join(parts).encode()).hexdigest()[:8], 16)


def get_quote(symbol: Annotated[str, "Ticker symbol, e.g. ETRD"]) -> dict:
    """Get the latest price quote for a stock ticker."""
    symbol = symbol.upper().strip()
    if symbol not in TICKERS:
        return {"symbol": symbol, "error": "unknown symbol"}
    s = _seed(symbol)
    return {
        "symbol": symbol,
        "price": round(20 + (s % 48000) / 100, 2),
        "currency": "USD",
        "change_pct": round(((s >> 8) % 600 - 300) / 100, 2),
    }


def get_portfolio(account_id: Annotated[str, "Brokerage account id, e.g. acct-1"]) -> dict:
    """Get the holdings and cash balance of a brokerage account."""
    s = _seed(account_id)
    picks = [TICKERS[(s >> i) % len(TICKERS)] for i in range(0, 12, 4)]
    holdings = [{"symbol": t, "shares": 10 + (_seed(account_id, t) % 190)} for t in dict.fromkeys(picks)]
    return {"account_id": account_id, "cash_usd": round((s % 5_000_000) / 100, 2), "holdings": holdings}


def get_market_news(symbol: Annotated[str | None, "Optional ticker to filter news"] = None) -> list[dict]:
    """Get recent market news headlines, optionally for one ticker."""
    symbols = [symbol.upper()] if symbol else TICKERS[:3]
    return [
        {"symbol": s, "headline": _HEADLINES[_seed(s, "news") % len(_HEADLINES)].format(s=s)}
        for s in symbols
    ]


TOOLS = [get_quote, get_portfolio, get_market_news]
