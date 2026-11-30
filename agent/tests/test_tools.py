from advisor import tools


def test_get_quote_shape_and_determinism():
    q = tools.get_quote("ETRD")
    assert set(q) == {"symbol", "price", "currency", "change_pct"}
    assert tools.get_quote("ETRD")["price"] == q["price"]


def test_get_quote_unknown_symbol():
    assert tools.get_quote("ZZZZ") == {"symbol": "ZZZZ", "error": "unknown symbol"}


def test_get_portfolio_has_holdings():
    p = tools.get_portfolio("acct-1")
    assert isinstance(p["holdings"], list) and p["holdings"]


def test_get_market_news_returns_items():
    news = tools.get_market_news("DTRC")
    assert news and all("headline" in n for n in news)


def test_tools_registry():
    assert tools.TOOLS == [tools.get_quote, tools.get_portfolio, tools.get_market_news]
