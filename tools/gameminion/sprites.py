"""Turn part specs into pixels. A canvas is a 2D array of palette keys; '' is transparent."""
import math
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFont

from core import AssetError


def blank(w: int, h: int) -> np.ndarray:
    return np.full((h, w), "", dtype="<U1")


def draw_part(canvas: np.ndarray, part: dict, dx: int = 0, dy: int = 0, where: str = "part") -> int:
    """Draw rows then shapes at the part's position. Returns how many pixels fell outside the canvas."""
    ox, oy = part.get("at", [0, 0])
    ox, oy, lost = int(ox) + dx, int(oy) + dy, 0
    pixels = []
    for y, row in enumerate(part.get("rows", [])):
        pixels += [(x, y, c) for x, c in enumerate(row) if c not in ". "]
    for shape in part.get("shapes", []):
        pixels += shape_pixels(shape, where)
    h, w = canvas.shape
    for _ in range(int(part.get("turn", 0)) // 90 % 4):  # clockwise, about the drawing's own box
        height = max(max((p[1] for p in pixels), default=0) + 1, len(part.get("rows", [])))
        pixels = [(height - 1 - y, x, c) for x, y, c in pixels]
    if part.get("flip"):
        width = max((p[0] for p in pixels), default=0) + 1
        width = max(width, 0 if part.get("turn") else max((len(r) for r in part.get("rows", [])), default=0))
        pixels = [(width - 1 - x, y, c) for x, y, c in pixels]
    for x, y, c in pixels:
        x, y = x + ox, y + oy
        if 0 <= x < w and 0 <= y < h:
            canvas[y, x] = "" if c == "!" else c
        elif c != "!":
            lost += 1
    return lost


def shape_pixels(shape: dict, where: str) -> list[tuple[int, int, str]]:
    kind, color = shape.get("type"), shape.get("color", "")
    if kind == "pixels":
        return [(int(x), int(y), shape.get("color") or c[0]) for x, y, *c in shape["points"]]
    if len(color) != 1:
        raise AssetError(f"{where}: shape '{kind}' needs a one-character palette 'color'.")
    mask = Image.new("1", (256, 256))
    d = ImageDraw.Draw(mask)
    off = 64  # lets shapes start at negative coordinates
    if kind in ("rect", "ellipse"):
        x, y, w, h = shape["box"]
        if w < 1 or h < 1:
            raise AssetError(f"{where}: a {kind} has the box {shape['box']}. Width and height (the last two numbers) must be at least 1.")
        box = [x + off, y + off, x + off + w - 1, y + off + h - 1]
        (d.rectangle if kind == "rect" else d.ellipse)(box, fill=1 if shape.get("fill", True) else None, outline=1)
    elif kind in ("line", "polygon"):
        pts = [(x + off, y + off) for x, y in shape["points"]]
        d.line(pts, fill=1, width=shape.get("width", 1)) if kind == "line" else d.polygon(pts, fill=1, outline=1)
    elif kind in ("ring", "burst", "dots"):
        _radial(d, shape, off)
    else:
        raise AssetError(f"{where}: unknown shape '{kind}'. Use rect, ellipse, line, polygon, pixels, ring, burst or dots.")
    ys, xs = np.nonzero(np.asarray(mask))
    return [(int(x) - off, int(y) - off, color) for x, y in zip(xs, ys)]


def _radial(d: ImageDraw.ImageDraw, shape: dict, off: int) -> None:
    """Shapes around a centre, for effects. A seed makes the randomness repeatable."""
    cx, cy = (v + off for v in shape["center"])
    squash = shape.get("squash", 1.0)  # below 1 flattens it, as if lying on the ground
    if shape["type"] == "ring":
        r = shape["radius"]
        d.ellipse([cx - r, cy - r * squash, cx + r, cy + r * squash], outline=1, width=shape.get("width", 1))
        return
    rng, count = random.Random(shape.get("seed", 1)), shape["count"]
    inner, outer, jitter = shape.get("inner", 0), shape["outer"], shape.get("jitter", 0.3)
    for i in range(count):
        angle = math.radians(shape.get("turn", 0)) + 2 * math.pi * (i + jitter * rng.uniform(-1, 1)) / count
        ux, uy = math.cos(angle), math.sin(angle)
        if shape["type"] == "burst":  # tapered rays
            tip, half = outer * (1 - jitter * rng.random()), shape.get("width", 2) / 2
            base = [(cx + ux * inner - uy * half * s, cy + (uy * inner + ux * half * s) * squash) for s in (-1, 1)]
            d.polygon([*base, (cx + ux * tip, cy + uy * tip * squash)], fill=1, outline=1)
        else:
            r, size = rng.uniform(inner, outer), shape.get("size", 1)
            x, y = round(cx + ux * r), round(cy + uy * r * squash)
            d.rectangle([x, y, x + size - 1, y + size - 1], fill=1)


def render_effect(spec: dict) -> list[tuple[np.ndarray, int, int]]:
    """[(canvas, ms, lost pixels), ...] for each frame of an effect."""
    out = []
    for frame in spec["frames"]:
        canvas, lost = render_sprite({**spec, "parts": frame["parts"]})
        out.append((canvas, int(frame.get("ms", 50)), lost))
    return out


def add_outline(canvas: np.ndarray, outline) -> np.ndarray:
    """Outline the silhouette. A dict such as {"default": "k", "s": "S"} picks a colour per neighbouring colour."""
    if not outline:
        return canvas
    rules = {"default": outline} if isinstance(outline, str) else outline
    out, (h, w) = canvas.copy(), canvas.shape
    for y, x in zip(*np.nonzero(canvas == "")):
        for ny, nx in ((y + 1, x), (y, x - 1), (y, x + 1), (y - 1, x)):
            if 0 <= ny < h and 0 <= nx < w and canvas[ny, nx]:
                out[y, x] = rules.get(canvas[ny, nx], rules.get("default", ""))
                break
    return out


def cut_outline(canvas: np.ndarray, outline) -> int:
    """Pixels touching the canvas edge, where the outline has no room."""
    if not outline:
        return 0
    edge = np.ones(canvas.shape, dtype=bool)
    edge[1:-1, 1:-1] = False
    return int(((canvas != "") & edge).sum())


def render_sprite(spec: dict) -> tuple[np.ndarray, int]:
    canvas, lost = blank(*spec["size"]), 0
    for name, part in spec["parts"].items():
        lost += draw_part(canvas, part, where=name)
    lost += cut_outline(canvas, spec.get("outline"))
    for key, new in spec.get("recolor", {}).items():
        canvas[canvas == key] = new
    if spec.get("flip"):
        canvas = canvas[:, ::-1].copy()
    return add_outline(canvas, spec.get("outline")), lost


def to_image(canvas: np.ndarray, palette: dict) -> Image.Image:
    unknown = sorted(set(np.unique(canvas)) - {""} - set(palette))
    if unknown:
        raise AssetError(f"Colours {unknown} are not in the palette. Available keys: {''.join(palette)}")
    rgba = np.zeros((*canvas.shape, 4), dtype=np.uint8)
    for key in np.unique(canvas):
        if key:
            rgba[canvas == key] = palette[key]
    return Image.fromarray(rgba, "RGBA")


def backdrop(size, cell: int) -> Image.Image:
    ys, xs = np.mgrid[0 : size[1], 0 : size[0]]
    check = ((xs // cell + ys // cell) % 2)[..., None]
    rgb = np.where(check, np.uint8([106, 134, 100]), np.uint8([98, 125, 93]))
    return Image.fromarray(rgb.astype(np.uint8), "RGB").convert("RGBA")


def contact_sheet(cells: list[list[tuple[str, Image.Image]]], scale: int, grid: bool = False) -> Image.Image:
    """Rows of (label, sprite) enlarged on a muted ground colour, with labels."""
    cw = max(im.width for row in cells for _, im in row) * scale + 6
    tops = [0]
    for row in cells:
        tops.append(tops[-1] + max(im.height for _, im in row) * scale + 18)
    sheet = Image.new("RGBA", (cw * max(len(r) for r in cells), tops[-1]), (40, 40, 46, 255))
    draw, font = ImageDraw.Draw(sheet), ImageFont.load_default(size=11)
    for r, row in enumerate(cells):
        for c, (label, im) in enumerate(row):
            x, y = c * cw + 3, tops[r] + 15
            big = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
            tile = backdrop(big.size, 8 * scale)
            tile.alpha_composite(big)
            sheet.paste(tile, (x, y))
            draw.text((x, y - 14), label, fill=(235, 235, 235), font=font)
            if grid:
                for g in range(0, im.width + 1, 4):
                    draw.line([(x + g * scale, y), (x + g * scale, y + big.height)], fill=(0, 0, 0, 255) if g % 8 == 0 else (70, 90, 66, 255))
                for g in range(0, im.height + 1, 4):
                    draw.line([(x, y + g * scale), (x + big.width, y + g * scale)], fill=(0, 0, 0, 255) if g % 8 == 0 else (70, 90, 66, 255))
    return sheet.convert("RGB")
