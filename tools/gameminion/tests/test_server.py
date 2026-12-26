"""Talks to the real server over stdio, as Claude Code does."""
import asyncio
import os
import sys
from pathlib import Path

from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

SERVER = Path(__file__).parents[1] / "server.py"


def test_server_round_trip(tmp_path):
    async def go():
        params = StdioServerParameters(command=sys.executable, args=[str(SERVER)], env={**os.environ, "GAMEMINION_PROJECT": str(tmp_path)})
        async with stdio_client(params) as (r, w), ClientSession(r, w) as s:
            hello = await s.initialize()
            assert "variations" in hello.instructions
            tools = (await s.list_tools()).tools
            assert all(t.description for t in tools)
            missing = await s.call_tool("create_sprite", {"name": "rock", "size": [8, 8], "parts": {}})
            assert missing.is_error and "set_palette" in missing.content[0].text
            await s.call_tool("set_palette", {"colors": {"k": "#202020", "g": "#808080"}})
            made = await s.call_tool("create_sprite", {"name": "rock", "size": [8, 8], "repeats": True, "parts": {"a": {"at": [2, 2], "rows": ["kggk", "kggk"]}}})
            assert not made.is_error and "variations" in made.content[0].text and made.content[1].type == "image"
            prompts = {p.name for p in (await s.list_prompts()).prompts}
            assert prompts == {"make_a_game", "change_my_game", "draw_something", "try_my_game"}
            asked = await s.get_prompt("change_my_game", {"wish": "a pet fox"})
            assert "a pet fox" in asked.messages[0].content.text and "plain-requests" in asked.messages[0].content.text
            guide = await s.call_tool("get_guide", {"topic": "art-direction"})
            assert "Variations instead of copies" in guide.content[0].text
            done = await s.call_tool("export_to_godot", {"name": "rock"})
            assert not done.is_error and (tmp_path / "assets/sprites/rock.png").exists()
    asyncio.run(asyncio.wait_for(go(), 40))
