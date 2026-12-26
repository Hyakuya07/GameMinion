"""GameMinion MCP server: extends Godot AI with art, playtesting and design advice, for agents building games in Godot."""
import asyncio
import io
from contextlib import asynccontextmanager
from pathlib import Path
from typing import Any, Literal

from mcp.server import MCPServer
from mcp.server.mcpserver import Image
from mcp.server.mcpserver.exceptions import ToolError
from mcp.types import CallToolResult, Tool

import animation
import core
import editor
import engine
import export
import fonts
import hints
import lint
import playtest
import sprites
import tiles

GUIDES = Path(__file__).parent / "guides"
INSTRUCTIONS = """GameMinion: everything needed to make a 16-bit top-down RPG in Godot: draw the art, build the game, play it, judge it, improve it. You are the designer: the tools advise, you decide.

The loop: plan -> make one small playable piece -> check_project -> play it yourself -> fix what felt wrong -> run_tests -> next piece. Start with get_guide('building-a-game').

People may ask in everyday words ("the fights feel weak", "add a dragon"). Don't make them learn game terms: get_guide('plain-requests') turns what they say into the right guides, work and checks. Decide small things yourself, prove each change in the running game, and report in plain language.

Playing
- play_start freezes the game between your commands, so you never race it. play_step acts and shows what happened. Always look at new things in the running game.
- feel_report measures fairness and impact after a fight. play_bots plays many runs and shows where they fail. See get_guide('playtesting') and get_guide('balance').
- Editor tools (scene_*, node_*, script_* and so on) come from the Godot AI plugin. They need open_editor first, and refuse to write while the editor is playing a game. Files can also be edited directly; check_project tells you whether they still load.

Art and design
- Read the matching guide before a new kind of work: get_guide('art-direction'), get_guide('character-animation').
- Giving a character a new ability (attack, dodge, jump, cast) means art, code and a test together. There is no tool per move; get_guide('adding-moves') explains how to work one out yourself.
- Don't hand-draw everything. Draw a few strong seed pieces, then derive the rest from them.
- Never fill a scene by repeating one static asset. Anything that repeats needs variations, designed and mixed by you. Unique landmarks don't.
- Characters that move need several views (down, up, side), so that turning and walking can be animated.
- Consecutive attacks must not replay one animation: design a chain of different strikes. See get_guide('attack-combos').
- Before writing player input, read get_guide('controls'). Before making an enemy, read get_guide('mob-behaviour').
- Build worlds from patterns: choose weights, clusters and gaps for the many ordinary things, and place landmarks by hand. See get_guide('world-building').
- Effects are short animations with a start, peak and fade, and spells leave something behind. See get_guide('effects').
- Text on screen (waves, hints, GAME OVER) uses a pixel font from create_font, never the engine's smooth default. See get_guide('game-messages').
- Dialogue, menus, inventory, saving or several places: get_guide('story-and-menus').
- A boss is a lesson and a test, not a mob with more health. See get_guide('boss-fights').
- Look at every result with a preview tool and revise it before exporting. First drafts are rarely good.
- 'suggestions' in results are advice, never requirements. 'errors' mean the output is broken."""

godot_editor = editor.Editor()
playing: playtest.Session | None = None


class GameMinion(MCPServer):
    """Our own tools, plus the Godot AI plugin's editor tools passed through unchanged."""

    passed_on = {t["name"]: t for t in editor.tool_list()}

    async def list_tools(self) -> list[Tool]:
        return await super().list_tools() + [
            Tool(name=t["name"], description="Godot editor (open_editor first). " + t["description"], input_schema=t["inputSchema"]) for t in self.passed_on.values()]

    async def call_tool(self, name, arguments, context=None):
        if name not in self.passed_on:
            return await super().call_tool(name, arguments, context)
        try:
            result = await godot_editor.call(name, arguments)
        except core.AssetError as e:
            raise ToolError(str(e)) from e
        return CallToolResult(content=result.content, is_error=result.is_error)


@asynccontextmanager
async def lifespan(_server):
    try:
        yield
    finally:
        if playing:
            playing.close()
        await godot_editor.shut_down()


mcp = GameMinion("gameminion", instructions=INSTRUCTIONS, lifespan=lifespan)


def tool(fn):
    """Register a tool, turning fixable problems into readable errors."""
    import functools

    @functools.wraps(fn)
    def run(*args, **kwargs):
        try:
            return fn(*args, **kwargs)
        except core.AssetError as e:
            raise ToolError(str(e)) from e
        except (KeyError, TypeError, IndexError, AttributeError) as e:
            raise ToolError(f"The spec has a missing or malformed field ({type(e).__name__}: {e}). Check the example in this tool's description.") from e

    return mcp.tool(structured_output=False)(run)


def slow_tool(fn):
    """Like tool, for work that takes seconds: runs in a thread, so the server keeps answering."""
    import functools

    @functools.wraps(fn)
    async def run(*args, **kwargs):
        try:
            return await asyncio.to_thread(fn, *args, **kwargs)
        except core.AssetError as e:
            raise ToolError(str(e)) from e

    return mcp.tool(structured_output=False)(run)


def picture(im) -> Image:
    buffer = io.BytesIO()
    im.save(buffer, "PNG")
    return Image(data=buffer.getvalue(), format="png")


def summary(spec: dict) -> dict:
    result = lint.lint(spec, core.load_palette())
    result["suggestions"] = (hints.hints_for(spec) + result["suggestions"])[:3]
    return result


@tool
def get_guide(topic: str = "") -> str:
    """Read design advice on one topic. Leave topic empty to list the topics."""
    topics = {p.stem: p for p in sorted(GUIDES.glob("*.md"))}
    if topic not in topics:
        return "Topics:\n" + "\n".join(f"- {k}: {p.read_text(encoding='utf-8').splitlines()[0].lstrip('# ')}" for k, p in topics.items())
    return topics[topic].read_text(encoding="utf-8")


@tool
def get_style() -> dict:
    """Show the project's palette and every asset made so far. Call this first, so new work matches existing work."""
    try:
        colors = {k: "#%02x%02x%02x" % v[:3] for k, v in core.load_palette().items()}
    except core.AssetError as e:
        colors = str(e)
    return {"palette": colors, "assets": core.list_specs(), "sizes": {"character": [32, 32], "tile": [16, 16]}}


@tool
def set_palette(colors: dict[str, Any]) -> list:
    """Set the shared palette, replacing the old one. Every asset draws with these keys.

    colors maps one character to a hex value, or to {"hex", "use"}: {"s": {"hex": "#e0a070", "use": "skin mid"}}.
    Build ramps of 3-4 steps per material, shifting hue as well as brightness, and share dark shades between ramps.
    Changing a colour later recolours every asset that uses its key, once it is exported again."""
    clean = core.save_palette(colors)
    from PIL import Image as Pil
    cells = [(f"{k} {v['hex']}", Pil.new("RGBA", (6, 3), core.load_palette()[k])) for k, v in clean.items()]
    return [{"count": len(clean)}, picture(sprites.contact_sheet([cells[i : i + 8] for i in range(0, len(cells), 8)], 12))]


@tool
def create_sprite(name: str, size: list[int], parts: dict[str, Any], outline: str | dict[str, str] | None = None, repeats: bool = False, footprint: list[int] | None = None) -> list:
    """Draw a still image such as a prop, item or icon. For anyone who moves, use create_character.

    parts is drawn in order, first at the back. Each part has "at": [x, y] and either or both of:
      "rows": ["..kk..", ".kssk."]   one palette key per pixel; '.' is transparent and '!' erases
      "shapes": [{"type": "rect" or "ellipse", "box": [x, y, w, h], "color": "s", "fill": true},
                 {"type": "line" or "polygon", "points": [[x, y], ...], "color": "s"},
                 {"type": "pixels", "points": [[x, y, "s"], ...]},
                 {"type": "ring", "center": [x, y], "radius": 6, "width": 1, "color": "w"},
                 {"type": "burst" (tapered rays) or "dots", "center": [x, y], "count": 8, "inner": 3, "outer": 9, "jitter": 0.3, "seed": 1, "color": "w"}]
      ring, burst and dots also take "squash": 0.5 to lie flat on the ground.
    Use shapes for the big masses and rows for detail. Named parts are easy to change later with patch_sprite.
    outline draws around the silhouette: "k", or {"default": "k", "s": "d"} to pick a softer shade beside colour s.
    Set repeats=true if many copies will appear in the world.
    footprint: [width, height] of the solid area at its base, so characters bump into the trunk but walk behind the leaves."""
    spec = {"kind": "sprite", "name": core.check_name(name), "size": size, "outline": outline, "repeats": repeats, "footprint": footprint, "parts": parts}
    image = sprites.to_image(sprites.render_sprite(spec)[0], core.load_palette())
    core.save_spec(spec)
    return [summary(spec), picture(sprites.contact_sheet([[(name, image)]], 10, grid=True))]


@tool
def create_character(name: str, views: dict[str, Any], outline: str | dict[str, str] | None = None, size: list[int] = [32, 32]) -> list:
    """Draw a character as layered parts, once for each direction it can face.

    views has "down", "up" and "right" (or "left"); a missing side view is mirrored from the other one.
    Each view is {"parts": {...}}, using the same parts as create_sprite, drawn in order.
    Give parts the same names in every view (leg_l, leg_r, body, arm_l, arm_r, head, hair, weapon), so one pose can move them all.
    A part may also have:
      "poses": {"raised": {"at": [x, y], "rows": [...]}}   alternative drawings that a frame can switch to
      "hidden": true   only appears when a frame gives it a pose, such as a drawn sword
      "z": 1           draw order, higher is nearer
      "turn": 90       rotates the drawing clockwise in 90 degree steps; "flip": true mirrors it (poses can use both)
    Leave a pixel or two of space at the edges for movement. Next: preview, revise with patch_sprite, then animate_character."""
    spec = {"kind": "character", "name": core.check_name(name), "size": size, "outline": outline, "views": views, "animations": {}}
    return [*_save_character(spec), _stills(spec)]


def _save_character(spec: dict) -> list:
    animation.render_all(spec)
    result = summary(spec)
    if result["errors"]:
        raise core.AssetError("Not saved. " + " ".join(result["errors"][:4]))
    core.save_spec(spec)
    return [result]


def _stills(spec: dict, scale: int = 8) -> Image:
    palette = core.load_palette()
    cells = [(v, sprites.to_image(animation.render_frame(spec, v)[0], palette)) for v in animation.views_of(spec)]
    return picture(sprites.contact_sheet([cells], scale, grid=True))


@tool
def patch_sprite(name: str, edits: list[dict[str, Any]]) -> list:
    """Change parts of an existing asset without resending it.

    edits: [{"path": "views/down/parts/hair/at", "value": [9, 2]}, {"path": "parts/leaf/rows/3", "value": "..gg.."}].
    A null value deletes that entry. Paths follow the spec given to create_sprite, create_character or animate_character.
    Nothing is saved if any edit fails."""
    spec = core.apply_edits(core.load_spec(name), edits)
    if spec["kind"] == "character":
        return [*_save_character(spec), _stills(spec)]
    if spec["kind"] == "tileset":
        return _save_tileset(spec)
    if spec["kind"] == "effect":
        return _save_effect(spec)
    if spec["kind"] == "map":
        return _save_map(spec)
    if spec["kind"] == "font":
        return _save_font(spec)
    image = sprites.to_image(sprites.render_sprite(spec)[0], core.load_palette())
    core.save_spec(spec)
    return [summary(spec), picture(sprites.contact_sheet([[(name, image)]], 10, grid=True))]


@tool
def create_variants(name: str, variants: dict[str, Any]) -> list:
    """Derive variations from a sprite you have drawn. You design each one; this saves redrawing the shared parts.

    variants maps a suffix to its changes, all optional:
      {"mossy": {"edits": [{"path": "parts/moss", "value": {"at": [3, 2], "rows": ["fF.F"]}}]},
       "small": {"size": [12, 10], "edits": [{"path": "parts/top", "value": null}]},
       "dry": {"recolor": {"F": "n"}, "flip": true}}
    They are saved as rock_mossy, rock_small and so on. Change something a player would notice, such as silhouette,
    growth or wear; a recolour or flip alone still looks like a copy. Shows the whole family side by side."""
    seed = core.load_spec(name)
    if seed["kind"] != "sprite":
        raise core.AssetError("Variants are made from still sprites. For tiles, use 'from' inside create_tileset.")
    palette, made = core.load_palette(), []
    for suffix, change in variants.items():
        spec = core.apply_edits(seed, change.get("edits", []))
        spec.update(name=core.check_name(f"{name}_{suffix}"), family=seed.get("family", name), size=change.get("size", spec["size"]))
        swap = {**spec.get("recolor", {}), **change.get("recolor", {})}
        if swap:
            spec["recolor"] = swap
        if change.get("flip"):
            spec["flip"] = not spec.get("flip", False)
        sprites.to_image(sprites.render_sprite(spec)[0], palette)
        made.append(spec)
    for spec in made:
        core.save_spec(spec)
    seed["family"] = seed.get("family", name)
    core.save_spec(seed)
    return preview_family(name)


@tool
def preview_family(name: str, scale: int = 5) -> list:
    """See a sprite beside all its variations, to judge whether they differ enough and still belong together."""
    family, palette = core.load_spec(name).get("family", name), core.load_palette()
    members = [s for s in (core.load_spec(n) for n, kind in core.list_specs().items() if kind == "sprite") if s.get("family", s["name"]) == family]
    images = [(s["name"], sprites.to_image(sprites.render_sprite(s)[0], palette)) for s in members]
    notes = [f"{a} and {b} look identical." for i, (a, x) in enumerate(images) for b, y in images[i + 1 :] if x.size == y.size and x.tobytes() == y.tobytes()]
    return [{"family": [n for n, _ in images], "suggestions": notes}, picture(sprites.contact_sheet([images[i : i + 6] for i in range(0, len(images), 6)], max(1, min(scale, 10))))]


def _save_tileset(spec: dict) -> list:
    result = summary(spec)
    if result["errors"]:
        raise core.AssetError("Not saved. " + " ".join(result["errors"]))
    core.save_spec(spec)
    return [result, picture(tiles.tileset_sheet(spec, core.load_palette()))]


@tool
def create_tileset(name: str, tiles_by_name: dict[str, Any], blends: dict[str, Any] | None = None, solid: list[str] = [], size: int = 16) -> list:
    """Draw ground tiles, and get natural edges where terrains meet.

    tiles_by_name: {"grass_1": {"parts": {...}}, "grass_tuft": {"from": "grass_1", "parts": {"tuft": {...}}}}
      Parts work as in create_sprite. "from" starts from another tile, which is the quick way to make variations.
      "overlay": true marks a see-through tile that sits on others.
    blends: {"path": {"fill": ["dirt_1", "dirt_2"], "edge": ["v"], "top_edge": ["l", "v"], "rim": "d", "wobble": 1}}
      Makes the 15 edge and corner tiles for that terrain lying on any other. fill: its tiles, the first used most.
      edge: colours from the border inward. top_edge: used where the border faces the viewer, such as a river bank.
      rim: one pixel outside the border. wobble: 0 straight, 1 natural, 2 rough.
      They are named path_1 to path_14. Bits: 1 top-left, 2 top-right, 4 bottom-left, 8 bottom-right.
    solid: tiles nobody can walk on. The preview repeats each tile 3x3, so seams and obvious repeats show up."""
    return _save_tileset({"kind": "tileset", "name": core.check_name(name), "size": size, "tiles": tiles_by_name, "blends": blends or {}, "solid": solid})


def _save_map(spec: dict) -> list:
    image, counts = tiles.map_image(spec, core.load_palette())
    core.save_spec(spec)
    core.write_json(core.game_path("design", "maps", spec["name"] + ".json"), tiles.layout(spec))
    path = core.game_path("previews", spec["name"] + ".png")
    path.parent.mkdir(parents=True, exist_ok=True)
    big = image.convert("RGB").resize((image.width * 2, image.height * 2), 0)
    big.save(path)
    return [{"objects": counts, "suggestions": hints.hints_for(spec), "picture": str(path), "cells": f"design/maps/{spec['name']}.json"}, picture(big)]


@tool
def preview_map(name: str, tileset: str, zones: list[str], ground: dict[str, float], blends: dict[str, str] | None = None,
                accents: dict[str, Any] | None = None, scatter: list[dict[str, Any]] | None = None, place: list[list] | None = None, seed: int = 1) -> list:
    """Compose a map from your own patterns and see it at 2x. Change it afterwards with patch_sprite.

    zones: the plan, one character per 16-pixel cell, with letters you choose: ["..pp....", "..pp~~~~"]
    ground: tile weights used everywhere, {"grass_1": 8, "grass_2": 3}
    accents: showier ground in soft patches, {"tiles": {"flowers": 1}, "cover": 0.2, "patch": 4}
    blends: which zone letters each blend covers, drawn in order: {"path": "p", "water": "~"}
    scatter: [{"sprites": {"tree": 3, "tree_old": 1}, "on": ".", "density": 0.1, "cluster": 0.7, "patch": 4, "gap": 1, "margin": 1, "jitter": 3}]
      cluster: 0 even to 1 clumped. gap: free cells around each. margin: distance from other zones. Rules run in order, so list big things first.
    place: landmarks positioned by hand, [["house", x, y]] in pixels, at the bottom centre of the sprite.
    Same seed, same map. Resolved cells are saved for building the scene in Godot."""
    return _save_map({"kind": "map", "name": core.check_name(name), "tileset": tileset, "seed": seed, "zones": zones, "ground": ground,
                      "blends": blends or {}, "accents": accents or {}, "scatter": scatter or [], "place": place or []})


@tool
def preview_sprite(name: str, scale: int = 10, grid: bool = True) -> list:
    """Look at an asset enlarged. Grid lines are every 4 pixels, darker every 8. Also try scale=2, close to how players see it."""
    spec, scale = core.load_spec(name), max(1, min(scale, 16))
    if spec["kind"] == "character":
        palette = core.load_palette()
        cells = [(v, sprites.to_image(animation.render_frame(spec, v)[0], palette)) for v in animation.views_of(spec)]
    elif spec["kind"] == "effect":
        return _save_effect(spec)
    elif spec["kind"] == "font":
        return _save_font(spec)
    elif spec["kind"] == "tileset":
        return [summary(spec), picture(tiles.tileset_sheet(spec, core.load_palette()))]
    elif spec["kind"] == "map":
        return _save_map(spec)
    else:
        cells = [(name, sprites.to_image(sprites.render_sprite(spec)[0], core.load_palette()))]
    return [summary(spec), picture(sprites.contact_sheet([cells], scale, grid))]


@tool
def animate_character(name: str, animations: dict[str, Any]) -> list:
    """Add or replace animations on a character. Others are kept. Every view is animated.

    {"walk": {"loop": true, "frames": [{"ms": 120, "all": [0, 0], "move": {"leg_l": [0, -1]}}, ...],
              "views": {"right": [...]}}}
    Frame fields, all optional:
      ms        how long it shows
      all       moves the whole character; move: moves named parts, as [dx, dy]
      pose      switches a part's drawing, {"weapon": "raised"}; hide: ["cape"]; z: {"arm_r": 9} changes draw order
      draw      extra rows or shapes for this frame only, outlined with the body
      overlay   the same, but without an outline and on top: swing smears, glints. underlay: the same, behind the body
      recolor   {"*": "w"} for a white hurt flash
    "frames" is shared by all views. Use "views" where a direction needs its own motion; side walks nearly always do.
    A left view mirrored from right mirrors its motion too, so write side motion for the drawn view only.
    If a move needs more room than the canvas (a sword, a leap), enlarge it with patch_sprite: set "size" to [48, 48]
    and "origin" to [8, 8]. Origin shifts every part, so nothing has to be redrawn.
    Use "idle" or "walk" with the value "starter" for a basic beginning to adjust."""
    spec = core.load_spec(name)
    if spec["kind"] != "character":
        raise core.AssetError(f"'{name}' is a still sprite. Make it with create_character to animate it.")
    for anim, data in animations.items():
        core.check_name(anim)
        if data == "starter":
            if anim not in animation.STARTERS:
                raise core.AssetError(f"No starter for '{anim}'. Starters: {', '.join(animation.STARTERS)}.")
            data = animation.STARTERS[anim]
        spec["animations"][anim] = data
    result = _save_character(spec)
    return [*result, picture(animation.animation_sheet(spec, core.load_palette(), list(animations), list(spec["views"]), "frames", 4))]  # mirrored views would only repeat these


@tool
def preview_animation(name: str, animations: list[str] | None = None, views: list[str] | None = None,
                      mode: Literal["frames", "onion"] = "frames", scale: int = 5) -> list:
    """See animation frames side by side. "onion" lays each frame over a ghost of the previous one, to check the motion.

    Also saves a moving GIF in previews/ for a person to watch."""
    spec, palette = core.load_spec(name), core.load_palette()
    if spec["kind"] != "character":
        raise core.AssetError(f"'{name}' is a still sprite. Use preview_sprite.")
    gif = core.game_path("previews", f"{name}.gif")
    animation.save_gif(spec, palette, gif)
    image = animation.animation_sheet(spec, palette, animations, views, mode, max(1, min(scale, 12)))
    return [{**summary(spec), "gif": str(gif)}, picture(image)]


def _save_effect(spec: dict) -> list:
    palette = core.load_palette()
    result = summary(spec)
    if result["errors"]:
        raise core.AssetError("Not saved. " + " ".join(result["errors"][:4]))
    core.save_spec(spec)
    cells = [(f"{i} {ms}ms", sprites.to_image(c, palette)) for i, (c, ms, _) in enumerate(sprites.render_effect(spec))]
    return [result, picture(sprites.contact_sheet([cells[i : i + 8] for i in range(0, len(cells), 8)], 5))]


@tool
def create_effect(name: str, size: list[int], frames: list[dict[str, Any]], loop: bool = False, outline: str | None = None) -> list:
    """Draw a short effect animation: hit spark, slash trail, explosion, dust, spell charge, healing glow.

    frames: [{"ms": 40, "parts": {...}}, ...]. Parts work as in create_sprite; burst, ring and dots are the useful shapes here.
    Think in three beats. Start: small and bright. Peak: large, brief, simple. Fade: thinner, darker, breaking into dots.
    Loop only things that persist, such as a projectile or a burning patch.
    You decide what each hit, spell or action deserves. get_guide('effects') covers layering, after-effects and restraint.
    Exports a SpriteFrames whose animation is called "default"."""
    return _save_effect({"kind": "effect", "name": core.check_name(name), "size": size, "loop": loop, "outline": outline, "frames": frames})


def _save_font(spec: dict, sample: str = "") -> list:
    result = summary(spec)
    if result["errors"]:
        raise core.AssetError("Not saved. " + " ".join(result["errors"]))
    core.save_spec(spec)
    scale = int((spec.get("style") or {}).get("scale", 1))
    text = sample or ("GAME OVER" if scale > 1 else "WAVE 12 CLEAR!\nPress J to retry.")
    letters = "".join(fonts.glyph_rows(spec))
    rows = "\n".join(letters[i : i + 13] for i in range(0, len(letters), 13))
    palette, zoom = core.load_palette(), 4 if scale == 1 else 3
    return [result, picture(sprites.contact_sheet([[("sample", fonts.render_text(spec, text, palette))], [("glyphs", fonts.render_text(spec, rows, palette))]], zoom))]


@tool
def create_font(name: str, glyphs: dict[str, list[str]] | None = None, from_font: str | None = None, style: dict[str, Any] | None = None,
                spacing: int = 1, sample: str = "") -> list:
    """Make a pixel font for messages, numbers and titles. Exported as a Godot font for Labels.

    glyphs: {"A": [".#.", "#.#", "###", "#.#", "#.#"]}. Every glyph has the same height; widths may differ. '.' is empty.
      Draw capitals, digits and the punctuation you use. Missing small letters borrow the capitals.
    from_font: take the letters from a font already made. Draw one small font, then derive title lettering from it.
    style, all optional:
      "fill": ["w", "Q", "q", "R"]   palette keys from the top of the letter to the bottom
      "scale": 3                     enlarges with smooth curves, for titles
      "outline": "k", "outline_width": 1, "shine": "w" (lights the upper edges)
      "shadow": "r", "shadow_offset": [0, 2]
    sample: text to preview. Look at the words you will really show."""
    return _save_font({"kind": "font", "name": core.check_name(name), "from": from_font, "glyphs": glyphs or {}, "style": style or {}, "spacing": spacing}, sample)


@tool
def import_sheet(name: str, file: str, frame_size: list[int], animations: dict[str, Any], credit: str,
                 facing: Literal["left", "right", "down"] = "right", colors: dict[str, str] | None = None) -> list:
    """Turn a ready-made sprite sheet into an editable character that follows this project's palette.

    Only use art whose licence you have checked. credit records author, source link and licence.
    file: a PNG inside the game folder, such as "assets/third_party/slime/sheet.png".
    animations: {"idle": {"loop": true, "frames": [0, 1, 2], "ms": 150}}. Frames count left to right, top to bottom.
      ms may be a list with one value per frame.
    facing: the way the art looks. The other side is mirrored.
    colors: {"#3a5b94": "O"} chooses a palette key for a source colour. Others go to the nearest palette colour.
    The result works with patch_sprite and animate_character: each source frame is a pose (f0, f1, ...) of the part "art",
    so you can add parts, retime it, or import it again under another name with other colours."""
    from PIL import Image as Pil
    path, palette = core.game_path(file), core.load_palette()
    if not path.is_file():
        raise core.AssetError(f"No file at {file} inside the game folder.")
    if len(credit.strip()) < 8:
        raise core.AssetError("Give a credit with the author, source and licence.")
    sheet, (w, h) = Pil.open(path).convert("RGBA"), frame_size
    table = {bytes.fromhex(k.lstrip("#")): v for k, v in (colors or {}).items()}

    def key(rgba) -> str:
        if rgba[3] < 128:
            return "."
        rgb = bytes(rgba[:3])
        if rgb not in table:
            r, g, b = rgb  # weighted distance, closer to how eyes compare colours
            table[rgb] = min(palette, key=lambda k: 3 * (palette[k][0] - r) ** 2 + 4 * (palette[k][1] - g) ** 2 + 2 * (palette[k][2] - b) ** 2)
        return table[rgb]

    columns, poses, anims = sheet.width // w, {}, {}
    for anim, data in animations.items():
        times = data.get("ms", 120)
        shots = []
        for i, index in enumerate(data["frames"]):
            x, y = index % columns * w, index // columns * h
            if y + h > sheet.height:
                raise core.AssetError(f"Frame {index} is outside the sheet, which has {columns} columns of {w}x{h}.")
            if f"f{index}" not in poses:
                poses[f"f{index}"] = {"rows": ["".join(key(sheet.getpixel((x + i2, y + j))) for i2 in range(w)) for j in range(h)]}
            shots.append({"ms": times[i] if isinstance(times, list) else times, "pose": {"art": f"f{index}"}})
        anims[core.check_name(anim)] = {"loop": bool(data.get("loop")), "frames": shots}
    first = next(iter(poses.values()))
    spec = {"kind": "character", "name": core.check_name(name), "size": frame_size, "outline": None, "credit": credit,
            "views": {facing: {"parts": {"art": {"at": [0, 0], "rows": first["rows"], "poses": poses}}}}, "animations": anims}
    result = _save_character(spec)
    result[0]["colors"] = {"#" + k.hex(): v for k, v in table.items()}
    return [*result, picture(animation.animation_sheet(spec, palette, None, [facing], "frames", 4))]


@tool
def lint_asset(name: str) -> dict:
    """List every problem found. Errors mean broken output. Suggestions are advice: apply your own judgement."""
    spec = core.load_spec(name)
    result = lint.lint(spec, core.load_palette())
    result["suggestions"] = hints.hints_for(spec) + result["suggestions"]
    return result


@tool
def export_to_godot(name: str | list[str]) -> dict:
    """Write Godot files: a PNG and, for characters, a SpriteFrames resource with animations named like walk_down. Fonts become a .fnt.

    name may be a list, to export many at once. Assign the .tres to an AnimatedSprite2D. Export again after every change. Suggestions never prevent export."""
    if isinstance(name, list):
        return {"exported": {n: export_to_godot_one(n) for n in name}}
    return export_to_godot_one(name)


def export_to_godot_one(name: str) -> dict:
    spec = core.load_spec(name)
    result = summary(spec)
    if result["errors"]:
        raise core.AssetError("Broken output: " + " ".join(result["errors"][:4]))
    return {**export.export(spec, core.load_palette()), "suggestions": result["suggestions"],
            "next": "check_project imports the new files. Then look at the asset in the running game with play_start."}


# --- Ready-made requests, which clients can show in a menu -----------------------

_HOW = (" Start with get_guide('plain-requests'), then the guides it points to. I may not know game or programming terms, so make the technical decisions yourself. "
        "Play the result, fix what feels wrong, and tell me in plain words what I can do now and how to try it.")


@mcp.prompt()
def make_a_game(idea: str) -> str:
    """Describe a game in your own words and get a first version you can play."""
    return f"Make this game, starting with a small version that can be played from beginning to end: {idea}." + _HOW


@mcp.prompt()
def change_my_game(wish: str) -> str:
    """Say what you want added, changed or fixed, however you would say it to a friend."""
    return f"Change the game in this project. What I want: {wish}." + _HOW


@mcp.prompt()
def draw_something(what: str) -> str:
    """Ask for a character, creature, object, spell effect or place in the game's art style."""
    return (f"Draw this for the game in this project, matching its art style: {what}. Animate it if it is something that moves. "
            "Show me a preview, improve the first draft, and put it in the game if it is clear where it belongs." + _HOW)


@mcp.prompt()
def try_my_game() -> str:
    """Have the game played and get an honest opinion with a short list of improvements."""
    return ("Play the game in this project as a new player would, then use feel_report and play_bots. Tell me in plain words what works, what is unfair, confusing or dull, "
            "and the three changes that would help most. Don't change anything yet.")


# --- Building and checking -----------------------------------------------------

@slow_tool
def check_project() -> dict:
    """Import new files and load every script and scene, listing errors. Godot has no separate compile step: this is it.

    Run after each batch of edits, before playing or testing. Takes a few seconds."""
    return engine.check_project()


@slow_tool
def run_tests(pattern: str = "test_*.gd") -> dict:
    """Run the game's tests in game/tests at the same time, without a window, faster than real time.

    A test is a script that extends SceneTree, prints failures and ends with quit(1) if anything failed.
    Script errors count as failures even when the test says it passed. Each test has its own empty save folder."""
    return engine.run_tests(pattern)


@slow_tool
def export_game(preset: str = "Windows", output: str = "game.exe") -> dict:
    """Build a standalone game into the build folder, using a preset from export_presets.cfg."""
    return engine.export_game(preset, output)


@mcp.tool(structured_output=False)
async def open_editor() -> dict:
    """Open this project in the Godot editor and wait until the editor tools can be used. Harmless if it is open already."""
    try:
        return await godot_editor.open()
    except core.AssetError as e:
        raise ToolError(str(e)) from e


@mcp.tool(structured_output=False)
def close_editor() -> dict:
    """Close the editor that open_editor started. Save scenes first. An editor opened by a person is left alone."""
    return godot_editor.close()


# --- Playing -------------------------------------------------------------------

def _session() -> playtest.Session:
    if playing is None or playing.process.poll() is not None:
        raise core.AssetError("No game is running. Call play_start first.")
    return playing


def _seen(answer: dict) -> list:
    """Turn a session's answer into text and pictures."""
    from PIL import Image as Pil
    shots = [Pil.open(p) for p in answer.pop("shots", []) if p and Path(p).exists()]
    story = playtest.tell_story(answer.pop("events", []))
    answer.pop("frame", None)
    if playing and "player" in answer.get("state", {}):
        answer["state"]["player"] = playing.news(answer["state"]["player"])
    if story:
        answer["what_happened"] = story
    return [{k: v for k, v in answer.items() if v not in ([], {})}, *[picture(s) for s in shots]]


@slow_tool
def play_start(scene: str = "", setup: str = "", seed: int = 1) -> list:
    """Start the game in a window you control, stopped at the first moment. Replaces any game already started this way.

    Time only passes when you call play_step, so take as long as you like to think.
    scene: "res://scenes/shop.tscn" to begin somewhere else; empty for the main scene.
    setup: GDScript run once after loading, to jump to the part you want: "scene._restart(9)" or "player.health = 1".
      It can use scene (the current scene), player (first node in the group "player") and tree.
    The same seed and the same steps give the same result. Saves go to an empty private folder, never the person's own.
    Returns the state (player variables, foes, text on screen) and a picture. Later answers list only the player variables that changed."""
    global playing
    if playing:
        playing.close()
        playing = None
    session = playtest.Session(scene, seed)
    first = session.send(cmd="eval", code=setup or "pass")
    playing = session
    shot = session.look()
    shot["events"] = first.get("events", []) + shot.get("events", [])
    if first.get("problems"):
        shot["problems"] = first["problems"] + shot.get("problems", [])
    return _seen(shot)


@slow_tool
def play_step(seconds: float = 0.5, hold: list[str] = [], tap: list[str] = [], until: str = "", watch: dict[str, str] = {},
              every: float = 0.1, looks: list[float] = [], look_at_end: bool = True, bot: bool = False) -> list:
    """Let the game run for a moment, pressing buttons, then freeze it again and see what happened.

    hold: pressed throughout and kept down until a step that doesn't list it: ["move_right"]
    tap: pressed briefly at the start: ["attack"]. Input actions, key names ("Escape") or "click:640,360" all work.
    until: stop early when a GDScript expression becomes true: "player.health < 3", "tree.get_nodes_in_group('mobs').is_empty()"
    watch: values to record as they change, every so many seconds: {"x": "player.position.x", "anim": "player.sprite.animation"}
    looks: moments to photograph, in seconds: [0.1, 0.2, 0.3] shows an attack frame by frame.
    bot: true lets tests/playtest_bot.gd press the buttons, so you can watch what it does and where it gets stuck.
    Expressions can use scene, player and tree. Damage, foes, new text and scene changes are reported by themselves."""
    session = _session()
    if len(looks) > 8:
        raise core.AssetError("Take at most 8 pictures in one step.")
    answer = session.step(seconds, until, hold, tap, watch, every, looks, bot)
    if look_at_end and not any(abs(t - seconds) < 0.02 for t in looks):
        answer["shots"] = answer.get("shots", []) + session.look()["shots"]
    return _seen(answer)


@slow_tool
def play_run_code(code: str) -> list:
    """Run GDScript inside the frozen game: read anything, or set up a situation to test.

    One expression returns its value: "player.inventory". Several lines need "return" to give a value back.
    scene, player and tree are available. 'await' is not: change something, then use play_step to let time pass."""
    return _seen(_session().send(cmd="eval", code=code))


@slow_tool
def feel_report() -> dict:
    """Measure the session so far: warning time before each kind of damage, freeze, shake and push on hits, quiet stretches.

    Use after playing a fight or a few minutes. Numbers show where to look; get_guide('playtesting') explains how to judge them."""
    return playtest.feel_report(_session().events)


@slow_tool
def play_stop() -> dict:
    """Close the game started by play_start, and get a last feel_report."""
    global playing
    report = playtest.feel_report(_session().events)
    playing.close()
    playing = None
    return report


@slow_tool
def play_bots(label: str, runs: int = 8, seconds: float = 300, scene: str = "", setup: str = "", compare_to: str = "") -> dict:
    """Let the project's bot play many runs at once, much faster than real time, and see where it loses health and fails.

    The bot is a script you write, tests/playtest_bot.gd; get_guide('playtesting') shows the three functions it needs.
    seconds: game time allowed for each run, at most 1200. setup: as in play_start, for example to begin at a boss.
    label: saves the result under this name. compare_to: an earlier label, to see whether a change helped.
    Bots find spikes and broken parts. They can't tell you whether it is fun, and a bad bot makes a fair fight look hard."""
    if not 1 <= runs <= 24 or not 1 <= seconds <= 1200:
        raise core.AssetError("Use 1 to 24 runs of 1 to 1200 seconds.")
    return playtest.run_bots(runs, seconds, scene, setup, label, compare_to)


if __name__ == "__main__":
    mcp.run()
