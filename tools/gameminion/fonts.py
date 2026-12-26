"""Pixel fonts: plain letters, and styled lettering derived from them. Exported as BMFont, which Godot imports as a font."""
import numpy as np
from PIL import Image

import core
from core import AssetError
from sprites import blank, to_image

COLUMNS = 12


def glyph_rows(spec: dict) -> dict:
    """The drawn letters. A styled font borrows them from the font named in "from"."""
    rows = dict(core.load_spec(spec["from"])["glyphs"]) if spec.get("from") else {}
    rows.update(spec.get("glyphs") or {})
    if not rows:
        raise AssetError("Draw some glyphs, or name a font to start 'from'.")
    height = len(next(iter(rows.values())))
    for char, drawing in rows.items():
        if len(char) != 1:
            raise AssetError(f"Glyph '{char}' must be a single character.")
        if len(drawing) != height or len({len(r) for r in drawing}) != 1:
            raise AssetError(f"Glyph '{char}' must have {height} rows of equal length, like the others.")
    return rows


def _grow(mask: np.ndarray) -> np.ndarray:
    m = np.pad(mask, 1)
    return m | np.roll(m, 1, 0) | np.roll(m, -1, 0) | np.roll(m, 1, 1) | np.roll(m, -1, 1)


def render_glyph(rows: list[str], style: dict) -> np.ndarray:
    scale, fill = int(style.get("scale", 1)), style.get("fill", "w")
    mask = np.array([[c not in ". " for c in row] for row in rows])
    if scale > 1:  # enlarge with real curves and diagonals; plain doubling would show fat square pixels
        size = (mask.shape[1] * scale, mask.shape[0] * scale)
        soft = Image.fromarray(np.pad(mask, 1).astype(np.uint8) * 255).resize((size[0] + 2 * scale, size[1] + 2 * scale), Image.BICUBIC)
        mask = np.asarray(soft)[scale:-scale, scale:-scale] > 118
    h, w = mask.shape
    pad, (sx, sy) = int(style.get("outline_width", 1)) if style.get("outline") else 0, style.get("shadow_offset", [0, 1]) if style.get("shadow") else (0, 0)
    body = mask
    for _ in range(pad):
        body = _grow(body)
    canvas = blank(w + 2 * pad + sx, h + 2 * pad + sy)
    if style.get("shadow"):
        for step in range(1, max(sx, sy) + 1):  # filled all the way, so it reads as thickness
            ox, oy = min(step, sx), min(step, sy)
            canvas[oy : oy + body.shape[0], ox : ox + body.shape[1]][body] = style["shadow"]
    if pad:
        canvas[: body.shape[0], : body.shape[1]][body] = style["outline"]
    bands = np.array([fill[y * len(fill) // h] for y in range(h)])  # colours from top to bottom
    ys, xs = np.nonzero(mask)
    canvas[ys + pad, xs + pad] = bands[ys]
    if style.get("shine"):  # light catches the upper edges
        above = np.pad(mask, ((1, 0), (0, 0)))[:-1]
        ys, xs = np.nonzero(mask & ~above)
        canvas[ys + pad, xs + pad] = style["shine"]
    return canvas


def render_font(spec: dict) -> dict:
    return {c: render_glyph(rows, spec.get("style") or {}) for c, rows in sorted(glyph_rows(spec).items())}


def metrics(spec: dict) -> dict:
    style = spec.get("style") or {}
    scale, rows = int(style.get("scale", 1)), glyph_rows(spec)
    return {"scale": scale, "height": len(next(iter(rows.values()))) * scale, "pad": int(style.get("outline_width", 1)) if style.get("outline") else 0,
            "advance": {c: (len(r[0]) + spec.get("spacing", 1)) * scale for c, r in rows.items()}, "space": spec.get("space", 3) * scale}


def lookup(char: str, glyphs: dict) -> str | None:
    return next((c for c in (char, char.upper(), char.lower()) if c in glyphs), None)


def render_text(spec: dict, text: str, palette: dict) -> Image.Image:
    glyphs, m = render_font(spec), metrics(spec)
    lines = text.split("\n")
    spots, x, y, width = [], 0, 0, 1
    for line in lines:
        x = 0
        for char in line:
            key = lookup(char, glyphs)
            if key:
                spots.append((key, x, y))
            x += m["advance"][key] if key else m["space"]
        width, y = max(width, x), y + m["height"] + 2 * m["pad"] + 2 * m["scale"]
    image = Image.new("RGBA", (width + 2 * m["pad"] + 4, y + 4))
    for key, gx, gy in spots:
        image.alpha_composite(to_image(glyphs[key], palette), (gx, gy))
    return image


def export_font(spec: dict, palette: dict) -> dict:
    name, glyphs, m = spec["name"], render_font(spec), metrics(spec)
    folder = core.game_path("assets", "fonts")
    folder.mkdir(parents=True, exist_ok=True)
    cell_w, cell_h = max(g.shape[1] for g in glyphs.values()) + 1, max(g.shape[0] for g in glyphs.values()) + 1
    sheet = Image.new("RGBA", (cell_w * COLUMNS, cell_h * -(-len(glyphs) // COLUMNS)))
    lines = {}
    for i, (char, canvas) in enumerate(glyphs.items()):
        x, y = i % COLUMNS * cell_w, i // COLUMNS * cell_h
        sheet.paste(to_image(canvas, palette), (x, y))
        lines[ord(char)] = f"x={x} y={y} width={canvas.shape[1]} height={canvas.shape[0]} xoffset={-m['pad']} yoffset=0 xadvance={m['advance'][char]}"
    for code in range(32, 127):  # a missing small letter borrows its capital, and the other way round
        twin = lookup(chr(code), glyphs)
        if twin and code not in lines:
            lines[code] = lines[ord(twin)]
    lines.setdefault(32, f"x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance={m['space']}")
    sheet.save(folder / f"{name}.png")
    line = cell_h - 1 + m["scale"]
    (folder / f"{name}.fnt").write_text(
        f'info face="{name}" size={cell_h - 1} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0\n'
        f"common lineHeight={line} base={m['height'] + m['pad']} scaleW={sheet.width} scaleH={sheet.height} pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0\n"
        f'page id=0 file="{name}.png"\nchars count={len(lines)}\n'
        + "".join(f"char id={code} {data} page=0 chnl=15\n" for code, data in sorted(lines.items())), encoding="utf-8", newline="\n")
    return {"font": f"res://assets/fonts/{name}.fnt", "font_size": cell_h - 1,
            "use": f"Set it as the label's font with font size {cell_h - 1}, exactly: other sizes blur or distort pixel letters. Colours are baked in, so keep font_color white."}
