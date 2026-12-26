"""Guides and instructions must only point to things that exist."""
import asyncio
import re
from pathlib import Path

import server

GUIDES = {p.stem: p.read_text(encoding="utf-8") for p in (Path(server.__file__).parent / "guides").glob("*.md")}


def test_every_guide_that_is_mentioned_exists():
    texts = {**GUIDES, "instructions": server.INSTRUCTIONS}
    missing = {(k, name) for k, text in texts.items() for name in re.findall(r"get_guide\('([^']+)'\)", text) if name not in GUIDES}
    assert not missing


def test_plain_requests_points_to_real_guides_and_tools():
    tools = {t.name for t in asyncio.run(server.mcp.list_tools())}
    rows = [r.split("|") for r in GUIDES["plain-requests"].splitlines() if r.startswith('| "')]
    assert len(rows) >= 10
    for row in rows:
        assert {g.strip() for g in row[3].split(",") if g.strip()} <= set(GUIDES), row[1]
        named = set(re.findall(r"`([a-z]+_[a-z_]+)`", row[4]))
        assert named and named <= tools, row[1]
