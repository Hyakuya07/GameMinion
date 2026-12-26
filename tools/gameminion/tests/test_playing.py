"""Plays the repo's real game through the live server. Skipped where Godot is missing."""
import asyncio
import json
import os
import sys
from pathlib import Path

import pytest
from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client

import core
import editor
import engine
import playtest

SERVER = Path(__file__).parents[1] / "server.py"
try:
    engine.godot()
    HAS_GODOT = True
except core.AssetError:
    HAS_GODOT = False
needs_godot = pytest.mark.skipif(not HAS_GODOT, reason="Godot is not installed here")


def talk(steps):
    async def go():
        env = {**os.environ, "GODOT_AI_PORT": "1"}  # A port nobody listens on: no editor.
        async with stdio_client(StdioServerParameters(command=sys.executable, args=[str(SERVER)], env=env)) as (r, w), ClientSession(r, w) as s:
            await s.initialize()
            return await steps(s)
    return asyncio.run(asyncio.wait_for(go(), 90))


def body(result) -> dict:
    return json.loads(result.content[0].text)


@needs_godot
def test_a_played_session():
    async def steps(s):
        first = await s.call_tool("play_start", {"scene": "res://scenes/journey.tscn", "setup": "scene.arrive(1)"})
        assert not first.is_error, first.content[0].text
        assert first.content[1].type == "image" and body(first)["state"]["player"]["health"] == 6
        await s.call_tool("play_step", {"seconds": 3})
        walk = body(await s.call_tool("play_step", {"seconds": 0.5, "hold": ["move_right"], "watch": {"x": "player.position.x"}}))
        assert walk["watch"][-1]["x"] > walk["watch"][0]["x"] + 30
        assert "speed" not in walk["state"]["player"], "unchanged facts should not be repeated"
        looks = await s.call_tool("play_step", {"seconds": 0.4, "tap": ["attack"], "looks": [0.1, 0.2], "watch": {"a": "player.sprite.animation"}})
        assert len(looks.content) == 4 and any("attack" in row["a"] for row in body(looks)["watch"])
        hurt = body(await s.call_tool("play_step", {"seconds": 20, "until": "player.health < 6"}))
        assert hurt["stopped_by"] == "until" and any("player lost 1" in line for line in hurt["what_happened"])
        wrong = body(await s.call_tool("play_step", {"seconds": 5, "tap": ["Bogus"], "until": "nonsense("}))
        assert wrong["stopped_by"] == "mistake in until" and any("Bogus" in p for p in wrong["problems"])
        assert body(await s.call_tool("play_run_code", {"code": "player.mana = 5\nreturn player.mana"}))["value"] == 5
        report = body(await s.call_tool("play_stop", {}))
        assert report["hits_taken"] >= 1 and any("slime / windup" in k for k in report["warning_before_damage_s"])
        assert (await s.call_tool("play_step", {})).is_error
    talk(steps)


@needs_godot
def test_same_seed_same_game():
    def play():
        session = playtest.Session("res://scenes/journey.tscn", seed=3, headless=True)
        try:
            session.send(cmd="eval", code="scene.arrive(1)")
            return session.step(6, "", ["move_up"], ["attack"], {}, 1, [])["state"]
        finally:
            session.close()
    assert play() == play()


@needs_godot
def test_watching_the_bot():
    async def steps(s):
        await s.call_tool("play_start", {"scene": "res://scenes/journey.tscn", "setup": "scene.arrive(1)"})
        seen = body(await s.call_tool("play_step", {"seconds": 15, "bot": True}))
        assert any("slime lost" in line for line in seen["what_happened"]), "the bot should fight"
    talk(steps)


def test_editor_tools_are_listed_and_explain_a_missing_editor():
    async def steps(s):
        names = [t.name for t in (await s.list_tools()).tools]
        assert len(names) == len(set(names)) and {"node_create", "play_start", "create_sprite"} <= set(names)
        assert not editor.SKIP & set(names)
        closed = await s.call_tool("scene_open", {"path": "res://x.tscn"})
        assert closed.is_error and "open_editor" in closed.content[0].text
        assert not body(await s.call_tool("close_editor", {}))["closed"]
    talk(steps)


def test_report_flags_unfair_and_silent_hits():
    unfair = {"kind": "player_hurt", "t": 1.0, "lost": 1, "health": 5, "attackers": [{"who": "bat", "move": "dive_left", "warning": 0.1, "distance": 9}]}
    flat = {"kind": "hit_feedback", "t": 2.0, "who": "bat", "lost": 1, "freeze_ms": 0, "shake_px": 0, "push_px": 4, "new_nodes": 1}
    report = playtest.feel_report([unfair, flat, {"kind": "foe_gone", "t": 9.0, "who": "bat"}])
    assert "bat / dive" in report["warning_before_damage_s"] and report["longest_quiet_stretch"]["seconds"] == 7
    assert any("0.1 s" in n for n in report["notes"]) and any("freeze_ms, shake_px" in n for n in report["notes"])


def test_problems_are_collected_once():
    log = "hello\nSCRIPT ERROR: Oops\n   at: run (res://a.gd:3)\nSCRIPT ERROR: Oops\n   at: run (res://a.gd:3)\n"
    assert engine.problems(log) == ["SCRIPT ERROR: Oops at: run (res://a.gd:3) (x2)"]
