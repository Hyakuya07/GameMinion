"""Tilesets, blended terrain edges, and map layouts described by the agent's own patterns."""
import random

import numpy as np
from PIL import Image

from core import AssetError, load_spec
from sprites import blank, contact_sheet, draw_part, render_sprite, to_image


def tile_canvas(ts: dict, name: str) -> np.ndarray:
    tile = ts["tiles"].get(name)
    if tile is None:
        raise AssetError(f"Tileset '{ts['name']}' has no tile '{name}'. It has: {', '.join(ts['tiles'])}.")
    if tile.get("from") == name:
        raise AssetError(f"Tile '{name}' cannot be based on itself.")
    size = ts["size"]
    canvas = tile_canvas(ts, tile["from"]) if tile.get("from") else blank(size, size)
    for part_name, part in tile.get("parts", {}).items():
        draw_part(canvas, part, where=f"{name}/{part_name}")
    if tile.get("flip"):
        canvas = canvas[:, ::-1].copy()
    return canvas


def blend_canvas(ts: dict, name: str, corners: int) -> np.ndarray:
    """One of 16 edge tiles. Corner bits: 1 top-left, 2 top-right, 4 bottom-left, 8 bottom-right."""
    blend, n = ts["blends"][name], ts["size"]
    fill = tile_canvas(ts, blend["fill"][0])
    if corners == 15:
        return fill
    tl, tr, bl, br = (float(corners >> i & 1) for i in range(4))
    ys, xs = (np.mgrid[0:n, 0:n] + 0.5) / n
    level = (tl * (1 - xs) + tr * xs) * (1 - ys) + (bl * (1 - xs) + br * xs) * ys
    # The wobble repeats every tile and is level at the joins, so neighbouring borders always meet.
    cos = lambda k, axis: np.cos(2 * np.pi * k * axis)
    wave = 0.8 * cos(2, xs) + 0.6 * cos(2, ys) * cos(1, xs) + 0.5 * cos(3, xs) * cos(1, ys) - 0.5 * cos(3, ys)
    level = level + blend.get("wobble", 1) / n * wave * 0.7
    inside = level > 0.5
    canvas = np.where(inside, fill, "")
    faces_up = (bl + br) > (tl + tr)  # land above, blend below: its upper edge is visible
    edge = blend.get("top_edge") if faces_up and blend.get("top_edge") else blend.get("edge", [])
    for i in reversed(range(len(edge))):
        canvas[inside & (level <= 0.5 + (i + 1) / n)] = edge[i]
    if blend.get("rim"):
        canvas[~inside & (level > 0.5 - 1 / n)] = blend["rim"]
    return canvas


def atlas_entries(ts: dict) -> list[tuple[str, np.ndarray]]:
    items = [(name, tile_canvas(ts, name)) for name in ts["tiles"]]
    for name in ts.get("blends", {}):
        items += [(f"{name}_{c}", blend_canvas(ts, name, c)) for c in range(1, 16)]
    return items


def tileset_sheet(ts: dict, palette: dict, scale: int = 4) -> Image.Image:
    """Plain tiles repeated 3x3, which exposes seams, then each blend's edges."""
    cells = []
    for name in ts["tiles"]:
        im = to_image(tile_canvas(ts, name), palette)
        big = Image.new("RGBA", (im.width * 3, im.height * 3))
        for i in range(9):
            big.paste(im, (i % 3 * im.width, i // 3 * im.height))
        cells.append((name, big))
    rows = [cells[i : i + 6] for i in range(0, len(cells), 6)]
    for name in ts.get("blends", {}):
        rows += [[(f"{name} {c}", to_image(blend_canvas(ts, name, c), palette)) for c in part] for part in (range(1, 9), range(9, 16))]
    return contact_sheet(rows, scale)


def seam_notes(ts: dict, palette: dict) -> list[str]:
    notes = []
    for name in ts["tiles"]:
        grey = np.asarray(to_image(tile_canvas(ts, name), palette).convert("RGB"), dtype=float).mean(axis=2)
        for axis, side in ((1, "left and right"), (0, "top and bottom")):
            inner = np.abs(np.diff(grey, axis=axis)).mean()
            wrap = np.abs(np.take(grey, 0, axis) - np.take(grey, -1, axis)).mean()
            if wrap > 12 and wrap > 2.5 * inner:
                notes.append(f"{name}: a seam may show where its {side} edges meet.")
    return notes


# --- maps -----------------------------------------------------------------

def smooth_noise(w: int, h: int, scale: float, rng: random.Random) -> np.ndarray:
    """Soft random patches in 0..1; larger scale gives larger patches."""
    gw, gh = int(w / scale) + 3, int(h / scale) + 3
    grid = np.array([[rng.random() for _ in range(gw)] for _ in range(gh)])
    ys, xs = np.mgrid[0:h, 0:w] / scale
    y0, x0 = ys.astype(int), xs.astype(int)
    fy, fx = ys - y0, xs - x0
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    top = grid[y0, x0] * (1 - fx) + grid[y0, x0 + 1] * fx
    low = grid[y0 + 1, x0] * (1 - fx) + grid[y0 + 1, x0 + 1] * fx
    return top * (1 - fy) + low * fy


def pick(weights: dict, rng: random.Random, avoid=()) -> str:
    options = {k: v for k, v in weights.items() if k not in avoid and v > 0} or weights
    return rng.choices(list(options), list(options.values()))[0]


def layout(spec: dict) -> dict:
    """Resolve the agent's patterns into cells. The same spec always gives the same map."""
    zones = spec["zones"]
    h, w = len(zones), len(zones[0])
    if any(len(row) != w for row in zones):
        raise AssetError(f"Every row of 'zones' must have the same length ({w}, from the first row).")
    ts, rng = load_spec(spec["tileset"]), random.Random(spec.get("seed", 1))
    ground = [[""] * w for _ in range(h)]
    accents = spec.get("accents", {})
    patches = smooth_noise(w, h, accents.get("patch", 4), rng)
    limit = np.quantile(patches, 1 - accents.get("cover", 0.25))
    for y in range(h):
        for x in range(w):
            near = {ground[y - 1][x] if y else "", ground[y][x - 1] if x else ""}
            if accents and patches[y, x] >= limit:
                ground[y][x] = pick(accents["tiles"], rng, near)
            else:
                ground[y][x] = pick(spec["ground"], rng)
    blends = {}
    for name, chars in spec.get("blends", {}).items():
        if name not in ts.get("blends", {}):
            raise AssetError(f"Tileset '{ts['name']}' has no blend '{name}'. It has: {', '.join(ts.get('blends', {}))}.")
        at = lambda x, y: zones[min(max(y, 0), h - 1)][min(max(x, 0), w - 1)] in chars
        fills = ts["blends"][name]["fill"]
        rows = []
        for y in range(h + 1):
            row = []
            for x in range(w + 1):
                bits = at(x - 1, y - 1) | at(x, y - 1) << 1 | at(x - 1, y) << 2 | at(x, y) << 3
                row.append("" if not bits else rng.choices(fills, [4] + [1] * (len(fills) - 1))[0] if bits == 15 else f"{name}_{bits}")
            rows.append(row)
        blends[name] = rows
    objects = [(name, int(x), int(y)) for name, x, y in spec.get("place", [])]
    taken = {}
    for name, x, y in objects:  # keep scattered things off hand-placed ones
        size = load_spec(name)["size"]
        for cy in range(int((y - size[1]) // 16), int(y // 16) + 1):
            for cx in range(int((x - size[0] / 2) // 16), int((x + size[0] / 2 - 1) // 16) + 1):
                taken[cx, cy] = name
    for rule in spec.get("scatter", []):
        gap, margin = rule.get("gap", 1), rule.get("margin", 0)
        near_zone = lambda x, y: all(zones[min(max(y + j, 0), h - 1)][min(max(x + i, 0), w - 1)] in rule["on"] for j in range(-margin, margin + 1) for i in range(-margin, margin + 1))
        cells = [(x, y) for y in range(h) for x in range(w) if near_zone(x, y)]
        noise = smooth_noise(w, h, rule.get("patch", 4), rng)
        clump = rule.get("cluster", 0.5)
        cells.sort(key=lambda c: -(clump * noise[c[1], c[0]] + (1 - clump) * rng.random()))
        goal, placed = round(len(cells) * rule.get("density", 0.1)), 0
        for x, y in cells:
            if placed >= goal:
                break
            around = {taken.get((x + i, y + j)) for i in range(-gap, gap + 1) for j in range(-gap, gap + 1)} - {None}
            if (x, y) in taken or (gap and around):
                continue
            close = {taken.get((x + i, y + j)) for i in range(-gap - 1, gap + 2) for j in range(-gap - 1, gap + 2)}
            name = pick(rule["sprites"], rng, close)
            jitter = rule.get("jitter", 3)
            objects.append((name, x * 16 + 8 + rng.randint(-jitter, jitter), y * 16 + 14 + rng.randint(-jitter, min(jitter, 2))))
            taken[x, y] = name
            placed += 1
    prints = {n: load_spec(n).get("footprint") for n in {o[0] for o in objects}}
    return {"tileset": spec["tileset"], "size": [w, h], "ground": ground, "blends": blends, "objects": sorted(objects, key=lambda o: o[2]),
            "footprints": {n: f for n, f in sorted(prints.items()) if f}}


def map_image(spec: dict, palette: dict) -> tuple[Image.Image, dict]:
    plan, ts = layout(spec), load_spec(spec["tileset"])
    n, (w, h) = ts["size"], plan["size"]
    cache = {}

    def tile(name: str) -> Image.Image:
        if name not in cache:
            blend, _, bits = name.rpartition("_")
            canvas = blend_canvas(ts, blend, int(bits)) if name not in ts["tiles"] and blend in ts.get("blends", {}) else tile_canvas(ts, name)
            cache[name] = to_image(canvas, palette)
        return cache[name]

    image = Image.new("RGBA", (w * n + n, h * n + n))
    for y, row in enumerate(plan["ground"]):
        for x, name in enumerate(row):
            image.alpha_composite(tile(name), (x * n + n // 2, y * n + n // 2))
    for rows in plan["blends"].values():
        for y, row in enumerate(rows):
            for x, name in enumerate(row):
                if name:
                    image.alpha_composite(tile(name), (x * n, y * n))
    image = image.crop((n // 2, n // 2, w * n + n // 2, h * n + n // 2))
    sprites = {}
    for name, x, y in plan["objects"]:
        if name not in sprites:
            thing = load_spec(name)
            sprites[name] = to_image(render_sprite(thing)[0], palette)
        im = sprites[name]
        layer = Image.new("RGBA", image.size)
        layer.paste(im, (x - im.width // 2, y - im.height))
        image.alpha_composite(layer)
    counts = {}
    for name, *_ in plan["objects"]:
        counts[name] = counts.get(name, 0) + 1
    return image, counts
