"""Builds docs/ for GitHub Pages.

Run: uv run --with markdown==3.10.2 site/build.py [--draft]
Fails if a slide still has speaker notes or a [placeholder]; --draft allows placeholders.
"""
import html
import json
import pathlib
import re
import sys

import markdown

ROOT = pathlib.Path(__file__).resolve().parent.parent
SITE, DOCS = ROOT / "site", ROOT / "docs"
draft = "--draft" in sys.argv
deck = json.loads((SITE / "deck/deck.json").read_text())
slides = []
for sid in deck["order"]:
    s = (SITE / f"deck/slides/{sid}.html").read_text()
    if "<aside" in s:
        sys.exit(f"{sid}: remove speaker notes before publishing")
    if re.search(r">[^<]*\[[A-Za-z][^\]]*\]", s):
        print(f"{sid}: placeholder found")
        if not draft:
            sys.exit(1)
    s = re.sub(r'<x-connector style="[^"]*?color:(#[0-9A-Fa-f]{6})[^"]*"[^>]*></x-connector>',
               r'<p class="arrow" style="color:\1" aria-hidden="true">❯</p>', s)
    if "<x-" in s:
        sys.exit(f"{sid}: element the player does not support")
    slides.append(s.strip())
fonts = "".join(f'<link rel="stylesheet" href="{html.escape(f["href"])}">' for f in deck["faces"].values())
(DOCS / "slides").mkdir(parents=True, exist_ok=True)
(DOCS / "slides/index.html").write_text(
    (SITE / "slides.template.html").read_text()
    .replace("%%TITLE%%", html.escape(deck["title"])).replace("%%FONTS%%", fonts)
    .replace("%%CSS%%", (SITE / "deck/deck.css").read_text()).replace("%%SLIDES%%", "\n".join(slides)))
md = markdown.Markdown(extensions=["tables", "fenced_code", "toc"], extension_configs={"toc": {"toc_depth": "2-2"}})
body = md.convert((SITE / "walkthrough.md").read_text())
body = body.replace("<table>", '<div class="table"><table>').replace("</table>", "</table></div>")
# the title and first paragraph go in the page header
title, intro, body = re.match(r"\s*(<h1.*?</h1>)\s*(<p>.*?</p>)(.*)", body, re.S).groups()
(DOCS / "index.html").write_text(
    (SITE / "page.template.html").read_text().replace("%%TOC%%", md.toc).replace("%%TITLE%%", title)
    .replace("%%INTRO%%", intro).replace("%%BODY%%", body))
(DOCS / ".nojekyll").write_text("")
print(f"built {len(slides)} slides and the walkthrough")
