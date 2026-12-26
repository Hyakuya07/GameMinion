"""Write Godot-ready files: a PNG sheet and, for characters, a SpriteFrames resource."""
import re

from PIL import Image

import fonts
from animation import render_all
from core import AssetError, game_path, write_json
from sprites import render_effect, render_sprite, to_image
from tiles import atlas_entries


def known_uid(path) -> str:
    """Godot gives each resource an id and scenes refer to it, so exporting again must not lose it."""
    found = re.search(r' uid="uid://\w+"', path.read_text(encoding="utf-8").split("]", 1)[0]) if path.exists() else None
    return found.group(0) if found else ""


def export(spec: dict, palette: dict) -> dict:
    name = spec["name"]
    if spec["kind"] == "map":
        raise AssetError("A map is a layout, not an image asset. Build it in Godot from preview_map's saved cells.")
    if spec["kind"] == "font":
        return fonts.export_font(spec, palette)
    if spec["kind"] == "tileset":
        return export_tileset(spec, palette)
    if spec["kind"] == "sprite":
        png = game_path("assets", "sprites", name + ".png")
        png.parent.mkdir(parents=True, exist_ok=True)
        to_image(render_sprite(spec)[0], palette).save(png)
        return {"texture": f"res://assets/sprites/{name}.png"}
    effect = spec["kind"] == "effect"
    kind = "effects" if effect else "characters"
    folder = game_path("assets", kind)
    folder.mkdir(parents=True, exist_ok=True)
    w, h = spec["size"]
    rows = {("default", ""): render_effect(spec)} if effect else render_all(spec)
    sheet = Image.new("RGBA", (w * max(map(len, rows.values())), h * len(rows)))
    atlases, animations = [], []
    for r, ((anim, view), frames) in enumerate(rows.items()):
        entries = []
        for c, (canvas, ms, _) in enumerate(frames):
            sheet.paste(to_image(canvas, palette), (c * w, r * h))
            ident = f"{anim}_{view}_{c}"
            atlases.append(f'[sub_resource type="AtlasTexture" id="{ident}"]\natlas = ExtResource("sheet")\nregion = Rect2({c * w}, {r * h}, {w}, {h})\n')
            # speed is 10 fps, so a duration of 1.0 is 100 ms
            entries.append(f'{{\n"duration": {ms / 100},\n"texture": SubResource("{ident}")\n}}')
        loop = str(bool(spec.get("loop") if effect else spec.get("animations", {}).get(anim, {}).get("loop", False))).lower()
        full_name = f"{anim}_{view}".rstrip("_")
        animations.append(f'{{\n"frames": [{", ".join(entries)}],\n"loop": {loop},\n"name": &"{full_name}",\n"speed": 10.0\n}}')
    sheet.save(folder / f"{name}.png")
    text = (f'[gd_resource type="SpriteFrames" load_steps={len(atlases) + 2} format=3{known_uid(folder / f"{name}.tres")}]\n\n'
            f'[ext_resource type="Texture2D" path="res://assets/{kind}/{name}.png" id="sheet"]\n\n'
            + "\n".join(atlases) + f'\n[resource]\nanimations = [{", ".join(animations)}]\n')
    (folder / f"{name}.tres").write_text(text, encoding="utf-8", newline="\n")
    return {"texture": f"res://assets/{kind}/{name}.png", "sprite_frames": f"res://assets/{kind}/{name}.tres",
            "animations": [f"{a}_{v}".rstrip("_") for a, v in rows]}


def export_tileset(spec: dict, palette: dict, columns: int = 8) -> dict:
    """Atlas PNG plus a TileSet. Tiles listed under "solid" get a full-tile collision shape."""
    name, n, entries = spec["name"], spec["size"], atlas_entries(spec)
    folder = game_path("assets", "tiles")
    folder.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (columns * n, -(-len(entries) // columns) * n))
    half, coords, lines = n / 2, {}, []
    square = f"PackedVector2Array({-half}, {-half}, {half}, {-half}, {half}, {half}, {-half}, {half})"
    for i, (tile, canvas) in enumerate(entries):
        x, y = i % columns, i // columns
        coords[tile] = [x, y]
        sheet.paste(to_image(canvas, palette), (x * n, y * n))
        lines.append(f"{x}:{y}/0 = 0")
        if tile in spec.get("solid", []):
            lines.append(f"{x}:{y}/0/physics_layer_0/polygon_0/points = {square}")
    sheet.save(folder / f"{name}.png")
    (folder / f"{name}.tres").write_text(
        f'[gd_resource type="TileSet" load_steps=3 format=3{known_uid(folder / f"{name}.tres")}]\n\n'
        f'[ext_resource type="Texture2D" path="res://assets/tiles/{name}.png" id="sheet"]\n\n'
        f'[sub_resource type="TileSetAtlasSource" id="atlas"]\ntexture = ExtResource("sheet")\ntexture_region_size = Vector2i({n}, {n})\n'
        + "\n".join(lines) + f'\n\n[resource]\ntile_size = Vector2i({n}, {n})\nphysics_layer_0/collision_layer = 1\nsources/0 = SubResource("atlas")\n',
        encoding="utf-8", newline="\n")
    write_json(folder / f"{name}.json", coords)  # tile name -> atlas position, for map-building scripts
    return {"texture": f"res://assets/tiles/{name}.png", "tile_set": f"res://assets/tiles/{name}.tres", "atlas_coords": coords}
