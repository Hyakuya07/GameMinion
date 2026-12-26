"""Errors mean the output is broken. Suggestions are design advice and never block anything."""
import numpy as np

import fonts
import tiles
from animation import render_all, views_of
from core import AssetError
from sprites import render_effect, render_sprite, to_image


def lint(spec: dict, palette: dict) -> dict:
    errors, notes = [], []
    if spec["kind"] == "font":
        try:
            for canvas in fonts.render_font(spec).values():
                to_image(canvas, palette)
        except AssetError as e:
            errors.append(str(e))
        return {"errors": errors, "suggestions": []}
    if spec["kind"] == "tileset":
        try:
            for name, canvas in tiles.atlas_entries(spec):
                to_image(canvas, palette)
            for name in spec["tiles"]:
                if (tiles.tile_canvas(spec, name) == "").any() and not spec["tiles"][name].get("overlay"):
                    notes.append(f"{name} has transparent pixels. Ground tiles are normally solid; set \"overlay\": true if it is meant to sit on another tile.")
            return {"errors": [], "suggestions": merge(notes + tiles.seam_notes(spec, palette))}
        except AssetError as e:
            return {"errors": [str(e)], "suggestions": []}
    if spec["kind"] == "map":
        try:
            tiles.map_image(spec, palette)
        except AssetError as e:
            errors.append(str(e))
        return {"errors": errors, "suggestions": []}
    if spec["kind"] == "character":
        try:
            frames = render_all(spec)
        except AssetError as e:
            return {"errors": [str(e)], "suggestions": []}
    elif spec["kind"] == "effect":
        frames = {("effect", spec["name"]): render_effect(spec)}
    else:
        canvas, lost = render_sprite(spec)
        frames = {("sprite", "sprite"): [(canvas, 0, lost)]}
    for (anim, view), items in frames.items():
        feet, label = [], f"{anim}/{view}" if anim != "sprite" else spec["name"]
        for i, (canvas, _, lost) in enumerate(items):
            try:
                to_image(canvas, palette)
            except AssetError as e:
                errors.append(f"{label} frame {i}: {e}")
            rows = np.nonzero((canvas != "").any(axis=1))[0]
            if not len(rows):
                errors.append(f"{label} frame {i} is empty.")
                continue
            feet.append(int(rows[-1]))
            if lost:
                notes.append(f"{label} frame {i}: {lost} pixels (or their outline) are cut off by the canvas edge. Move the part or pose inward.")
            strays = [] if spec["kind"] == "effect" or spec.get("credit") else stray_pixels(canvas)
            if strays:
                notes.append(f"{label} frame {i}: isolated pixels at {strays[:4]}. Fine for sparkles; otherwise likely mistakes.")
        if anim in ("idle", "walk", "run") and feet and max(feet) - min(feet) > 1:
            notes.append(f"{label}: the lowest pixel moves between rows {min(feet)} and {max(feet)}, so the feet may appear to float or slide.")
        if len(items) > 1 and all(np.array_equal(items[0][0], c) for c, _, _ in items[1:]):
            notes.append(f"{label}: every frame is identical, so nothing will move.")
    return {"errors": list(dict.fromkeys(errors)), "suggestions": merge(notes)}


def merge(notes: list[str], limit: int = 12) -> list[str]:
    notes = list(dict.fromkeys(notes))
    return notes[:limit] + ([f"...and {len(notes) - limit} more similar notes."] if len(notes) > limit else [])


def stray_pixels(canvas: np.ndarray) -> list[tuple[int, int]]:
    solid = np.pad(canvas != "", 1)
    around = sum(np.roll(solid, (dy, dx), (0, 1)) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dx or dy)
    return [(int(x) - 1, int(y) - 1) for y, x in zip(*np.nonzero(solid & (around == 0)))]
