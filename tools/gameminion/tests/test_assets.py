import json

import numpy as np
import pytest
from PIL import Image

import animation, core, export, fonts, hints, lint, sprites, tiles

PALETTE = {"k": "#201820", "s": "#e0a070", "b": "#4060a0"}


@pytest.fixture(autouse=True)
def game(tmp_path, monkeypatch):
    monkeypatch.setattr(core, "GAME", tmp_path.resolve())
    core.save_palette(PALETTE)
    return tmp_path


def hero(**extra):
    view = {"parts": {"leg_l": {"at": [12, 24], "rows": ["bb", "bb"]}, "leg_r": {"at": [18, 24], "rows": ["bb", "bb"]},
                      "body": {"at": [10, 8], "shapes": [{"type": "rect", "box": [0, 0, 12, 16], "color": "s"}]}}}
    side = json.loads(json.dumps(view))
    side["parts"]["nose"] = {"at": [22, 12], "rows": ["s"]}
    return {"kind": "character", "name": "hero", "size": [32, 32], "outline": "k",
            "views": {"down": view, "up": view, "right": side}, "animations": {"walk": animation.STARTERS["walk"]}, **extra}


def test_same_spec_gives_same_files(game):
    export.export(hero(), core.load_palette())
    files = [(game / "assets/characters" / f"hero.{e}") for e in ("png", "tres")]
    first = [f.read_bytes() for f in files]
    export.export(hero(), core.load_palette())
    assert first == [f.read_bytes() for f in files]


def test_sheet_layout_and_regions(game):
    result = export.export(hero(), core.load_palette())
    assert Image.open(game / "assets/characters/hero.png").size == (32 * 4, 32 * 4)
    assert result["animations"] == ["walk_down", "walk_up", "walk_left", "walk_right"]
    text = (game / "assets/characters/hero.tres").read_text()
    assert text.count("region = ") == 16 and "Rect2(96, 96, 32, 32)" in text and '"duration": 1.2' in text


def test_missing_side_is_mirrored():
    left, right = (animation.render_frame(hero(), v)[0] for v in ("left", "right"))
    assert np.array_equal(left, right[:, ::-1]) and not np.array_equal(left, right)


def test_unknown_colour_is_an_error():
    spec = hero()
    spec["views"]["down"]["parts"]["leg_l"]["rows"] = ["zz"]
    assert "not in the palette" in lint.lint(spec, core.load_palette())["errors"][0]


def test_suggestions_never_block_export():
    spec = hero(animations={})
    del spec["views"]["up"], spec["views"]["right"]
    assert hints.hints_for(spec) and not lint.lint(spec, core.load_palette())["errors"]
    assert export.export(spec, core.load_palette())["animations"] == ["still_down"]


def test_unique_sprite_gets_no_variation_hint():
    spec = {"kind": "sprite", "name": "statue", "size": [16, 16], "parts": {"a": {"rows": ["kk"]}}}
    assert hints.hints_for(spec) == [] and hints.hints_for({**spec, "repeats": True})


def test_clipping_and_stray_pixels_are_reported():
    spec = {"kind": "sprite", "name": "x", "size": [8, 8], "parts": {"a": {"at": [6, 0], "rows": ["kkkk"]}, "b": {"at": [1, 6], "rows": ["k"]}}}
    notes = " ".join(lint.lint(spec, core.load_palette())["suggestions"])
    assert "2 pixels (or their outline)" in notes and "(1, 6)" in notes


def test_edits_change_only_their_target_and_reject_bad_paths():
    spec = hero()
    new = core.apply_edits(spec, [{"path": "views/down/parts/body/at", "value": [9, 8]}, {"path": "views/up/parts/leg_l", "value": None}])
    assert new["views"]["down"]["parts"]["body"]["at"] == [9, 8] and "leg_l" not in new["views"]["up"]["parts"]
    assert spec["views"]["down"]["parts"]["body"]["at"] == [10, 8]
    with pytest.raises(core.AssetError):
        core.apply_edits(spec, [{"path": "views/down/parts/leg_l/rows/9", "value": "bb"}])


@pytest.mark.parametrize("name", ["../evil", "A", "a/b", ""])
def test_names_cannot_escape_the_game_folder(name):
    with pytest.raises(core.AssetError):
        core.spec_path(name)


def test_outline_uses_neighbour_rules():
    canvas = sprites.blank(5, 5)
    canvas[2, 2] = "s"
    out = sprites.add_outline(canvas, {"default": "k", "s": "b"})
    assert out[1, 2] == "b" and out[1, 1] == "" and out[2, 2] == "s"


def test_pose_hidden_part_and_recolour():
    spec = hero()
    spec["views"]["down"]["parts"]["sword"] = {"hidden": True, "at": [2, 2], "poses": {"out": {"rows": ["bbb"]}}}
    assert animation.render_frame(spec, "down")[0][2, 2] == ""
    assert animation.render_frame(spec, "down", {"pose": {"sword": "out"}})[0][2, 2] == "b"
    assert set(np.unique(animation.render_frame(spec, "down", {"recolor": {"*": "s"}})[0])) == {"", "s"}


def test_outline_cut_by_the_edge_is_reported():
    spec = {"kind": "sprite", "name": "x", "size": [8, 8], "outline": "k", "parts": {"a": {"at": [0, 3], "rows": ["ss"]}}}
    assert "cut off" in " ".join(lint.lint(spec, core.load_palette())["suggestions"])


def test_turn_rotates_clockwise():
    canvas = sprites.blank(4, 4)
    sprites.draw_part(canvas, {"turn": 90, "rows": ["ks", "bb"]})
    assert canvas[0, 0] == "b" and canvas[0, 1] == "k" and canvas[1, 1] == "s"


def test_origin_makes_room_without_redrawing():
    small, big = hero(), hero(size=[48, 48], origin=[8, 8])
    for view in core.VIEWS:
        assert np.array_equal(animation.render_frame(small, view)[0], animation.render_frame(big, view)[0][8:40, 8:40])


def test_overlay_is_not_outlined_and_underlay_stays_behind():
    mark = {"at": [0, 10], "rows": ["b" * 32]}
    plain = animation.render_frame(hero(), "down")[0]
    over, under = (animation.render_frame(hero(), "down", {k: mark})[0] for k in ("overlay", "underlay"))
    assert (over[10] == "b").all() and np.array_equal(over[9], plain[9])
    assert under[10, 16] == plain[10, 16] and under[10, 0] == "b"


def test_saved_specs_load_back_unchanged():
    core.save_spec(hero())
    assert core.load_spec("hero") == hero()


def tileset(**extra):
    solid = lambda c: {"parts": {"base": {"shapes": [{"type": "rect", "box": [0, 0, 16, 16], "color": c}]}}}
    return {"kind": "tileset", "name": "ground", "size": 16, "tiles": {"grass": solid("b"), "dirt": solid("s"), "tuft": {"from": "grass", "parts": {"t": {"at": [4, 4], "rows": ["k"]}}}},
            "blends": {"path": {"fill": ["dirt"], "edge": ["k"], "wobble": 2}}, "solid": ["dirt"], **extra}


def a_map(**extra):
    core.save_spec(tileset())
    for n in ("rock", "rock_big"):
        core.save_spec({"kind": "sprite", "name": n, "size": [8, 8], "parts": {"a": {"rows": ["kk"]}}})
    return {"kind": "map", "name": "field", "tileset": "ground", "seed": 3, "zones": ["....pp......"] * 8, "ground": {"grass": 1}, "blends": {"path": "p"},
            "accents": {"tiles": {"tuft": 1}, "cover": 0.2}, "scatter": [{"sprites": {"rock": 1, "rock_big": 1}, "on": ".", "density": 0.2, "gap": 1}], "place": [], **extra}


def test_blend_edges_meet_their_neighbours():
    """Wherever two edge tiles share corners, the border must continue across the join."""
    ts = tileset()
    inside = {c: tiles.blend_canvas(ts, "path", c) != "" for c in range(1, 16)}
    inside[0] = np.zeros((16, 16), dtype=bool)
    for a in range(16):
        for b in range(16):
            if (a >> 1 & 1, a >> 3 & 1) == (b & 1, b >> 2 & 1):
                assert (inside[a][:, 15] != inside[b][:, 0]).sum() <= 2, (a, b, "side")
            if (a >> 2 & 1, a >> 3 & 1) == (b & 1, b >> 1 & 1):
                assert (inside[a][15] != inside[b][0]).sum() <= 2, (a, b, "below")


def test_map_repeats_exactly_and_seed_changes_it():
    assert tiles.layout(a_map()) == tiles.layout(a_map())
    assert tiles.layout(a_map()) != tiles.layout(a_map(seed=4))


def test_scatter_respects_zone_gap_and_landmarks():
    plan = tiles.layout(a_map(place=[["rock", 24, 30]]))
    cells = [((x - 8) / 16, (y - 14) / 16) for _, x, y in plan["objects"][0:]]
    scattered = [(round(x), round(y)) for x, y in cells]
    assert len(scattered) > 4 and all(x not in (4, 5) for x, _ in scattered)
    assert all(max(abs(a[0] - b[0]), abs(a[1] - b[1])) > 1 for i, a in enumerate(scattered) for b in scattered[i + 1 :])


def test_tileset_export_has_every_tile_and_collision(game):
    result = export.export(tileset(), core.load_palette())
    text = (game / "assets/tiles/ground.tres").read_text()
    assert len(result["atlas_coords"]) == 3 + 15 and text.count("/0 = 0") == 18 and text.count("polygon_0/points") == 1


def test_lone_ground_tile_and_clones_get_hints():
    one = tileset(tiles={"grass": tileset()["tiles"]["grass"]}, blends={})
    assert "only ground tile" in hints.hints_for(one)[0]
    spec = a_map()
    spec["scatter"][0]["sprites"] = {"rock": 1}
    assert any("identical copies" in h for h in hints.hints_for(spec))


def effect(**extra):
    frame = lambda r: {"ms": 40, "parts": {"b": {"shapes": [{"type": "burst", "center": [12, 12], "count": 6, "outer": r, "color": "s"}, {"type": "dots", "center": [12, 12], "count": 5, "inner": 2, "outer": r, "color": "k"}]}}}
    return {"kind": "effect", "name": "spark", "size": [24, 24], "frames": [frame(4), frame(10), frame(3)], **extra}


def test_effects_are_repeatable_and_export(game):
    a, b = sprites.render_effect(effect()), sprites.render_effect(effect())
    assert all(np.array_equal(x[0], y[0]) for x, y in zip(a, b))
    assert export.export(effect(), core.load_palette())["animations"] == ["default"]
    assert '&"default"' in (game / "assets/effects/spark.tres").read_text()


def test_effect_hints_and_errors():
    spec = effect()
    assert any("vanish abruptly" in h for h in hints.hints_for({**spec, "frames": spec["frames"][:2] + [spec["frames"][1]]}))
    assert "One frame" in hints.hints_for({**spec, "frames": spec["frames"][:1]})[0]
    assert not lint.lint(spec, core.load_palette())["errors"]


def test_import_sheet_becomes_editable_and_uses_the_palette(game):
    import server
    sheet = Image.new("RGBA", (8, 4))
    sheet.putpixel((1, 3), (0x43, 0x5F, 0xA2, 255))  # near palette b
    sheet.putpixel((5, 2), (255, 0, 0, 255))
    (game / "assets").mkdir()
    sheet.save(game / "assets/x.png")
    args = dict(name="blob", file="assets/x.png", frame_size=[4, 4], credit="Someone, CC0", facing="left", animations={"idle": {"frames": [0, 1], "ms": [100, 50]}}, colors={"#ff0000": "k"})
    server.import_sheet(**args)
    spec = core.load_spec("blob")
    frame = lambda view, i: animation.render_frame(spec, view, spec["animations"]["idle"]["frames"][i])[0]
    assert frame("left", 0)[3, 1] == "b" and frame("right", 0)[3, 2] == "b" and frame("left", 1)[2, 1] == "k"
    from mcp.server.mcpserver.exceptions import ToolError
    for bad in ({"file": "../x.png"}, {"credit": ""}, {"animations": {"idle": {"frames": [9]}}}):
        with pytest.raises(ToolError):
            server.import_sheet(**{**args, **bad})


FONT = {"kind": "font", "name": "tiny", "from": None, "glyphs": {"A": [".#.", "#.#", "###"], "I": ["#", "#", "#"]}, "style": {"fill": ["s", "b"], "outline": "k"}, "spacing": 1}


def test_font_export_measures_letters_and_shares_capitals(game):
    result = export.export(FONT, core.load_palette())
    text = (game / "assets/fonts/tiny.fnt").read_text()
    assert result["font_size"] == 5 and "char id=65 x=0 y=0 width=5 height=5 xoffset=-1 yoffset=0 xadvance=4" in text
    assert "char id=97 x=0 y=0 width=5" in text and "char id=32 " in text
    assert Image.open(game / "assets/fonts/tiny.png").getpixel((2, 1)) == (0xE0, 0xA0, 0x70, 255)


def test_title_font_borrows_letters_and_is_larger():
    core.save_spec(FONT)
    title = {**FONT, "name": "title", "from": "tiny", "glyphs": {}, "style": {"scale": 3, "outline": "k", "shadow": "b", "shadow_offset": [0, 2], "fill": "s"}}
    small, big = fonts.render_font(FONT)["A"], fonts.render_font(title)["A"]
    assert big.shape == (3 * 3 + 2 + 2, 3 * 3 + 2) and small.shape == (5, 5)
    assert "b" in big[-1] and (big == "s").sum() > 3 * (small != "k").sum() / 2


def test_uneven_glyph_is_explained():
    with pytest.raises(core.AssetError, match="'B' must have 3 rows"):
        fonts.glyph_rows({**FONT, "glyphs": {**FONT["glyphs"], "B": ["##"]}})


def test_impossible_shape_is_explained():
    with pytest.raises(core.AssetError, match="body: a rect has the box"):
        sprites.shape_pixels({"type": "rect", "box": [0, 0, 4, -1], "color": "s"}, "body")


def test_exporting_again_keeps_the_godot_id(game):
    path = game / "assets/characters/hero.tres"
    export.export(hero(), core.load_palette())
    path.write_text(path.read_text().replace("format=3]", 'format=3 uid="uid://abc123"]', 1))
    export.export(hero(), core.load_palette())
    assert path.read_text().split("\n")[0].endswith('format=3 uid="uid://abc123"]')
