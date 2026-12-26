"""Characters: layered parts per view, moved by poses to make frames."""
import numpy as np
from PIL import Image

from core import VIEWS, AssetError
from sprites import add_outline, blank, contact_sheet, cut_outline, draw_part, to_image

# Optional starting points. Part names not present in a character are ignored.
# Offsets are [dx, dy]. In side views the legs swing along x; in front/back views they lift along y.
STARTERS = {
    "idle": {"loop": True, "frames": [{"ms": 400}, {"ms": 400, "move": {"head": [0, 1], "hair": [0, 1], "body": [0, 1], "arm_l": [0, 1], "arm_r": [0, 1]}}]},
    "walk": {"loop": True, "frames": [
        {"ms": 120, "all": [0, 0], "move": {"leg_l": [0, -1], "arm_r": [0, -1]}},
        {"ms": 100, "all": [0, -1], "move": {"leg_l": [0, 1], "leg_r": [0, 1]}},
        {"ms": 120, "all": [0, 0], "move": {"leg_r": [0, -1], "arm_l": [0, -1]}},
        {"ms": 100, "all": [0, -1], "move": {"leg_l": [0, 1], "leg_r": [0, 1]}}]},
}


def views_of(spec: dict) -> list[str]:
    drawn = spec["views"]
    return [v for v in VIEWS if v in drawn or (v in ("left", "right") and ("left" in drawn or "right" in drawn))]


def frames_for(spec: dict, anim: str, view: str) -> list[dict]:
    """Frames for one view: the shared frames, or the view's own list under "views"."""
    data = spec["animations"][anim]
    own = data.get("views", {})
    other = {"left": "right", "right": "left"}.get(view)
    return own.get(view) or (own.get(other) if view not in spec["views"] else None) or data["frames"]


def render_frame(spec: dict, view: str, frame: dict | None = None) -> tuple[np.ndarray, int]:
    frame = frame or {}
    if view not in spec["views"]:
        source = {"left": "right", "right": "left"}.get(view)
        if source not in spec["views"]:
            raise AssetError(f"'{spec['name']}' has no '{view}' view. Drawn views: {', '.join(spec['views'])}.")
        canvas, lost = render_frame(spec, source, frame)
        return canvas[:, ::-1].copy(), lost
    parts = spec["views"][view]["parts"]
    canvas, lost = blank(*spec["size"]), 0
    ax, ay = frame.get("all", [0, 0])
    ox, oy = spec.get("origin", [0, 0])
    ax, ay = ax + ox, ay + oy
    hidden, poses, moves, order = (frame.get(k, d) for k, d in (("hide", []), ("pose", {}), ("move", {}), ("z", {})))
    ranked = sorted(parts.items(), key=lambda kv: order.get(kv[0], kv[1].get("z", 0)))
    for name, part in ranked:
        pose = poses.get(name)
        if name in hidden or (part.get("hidden") and not pose):
            continue
        if pose:
            if pose not in part.get("poses", {}):
                raise AssetError(f"Part '{name}' ({view}) has no pose '{pose}'. It has: {', '.join(part.get('poses', {})) or 'none'}.")
            part = {"at": part.get("at", [0, 0]), **part["poses"][pose]}
        dx, dy = moves.get(name, [0, 0])
        lost += draw_part(canvas, part, ax + dx, ay + dy, f"{view}/{name}")
    if frame.get("draw"):  # one-off pixels or shapes for this frame only
        lost += draw_part(canvas, frame["draw"], ox, oy, f"{view} frame draw")
    outline = frame.get("outline", spec.get("outline"))
    lost += cut_outline(canvas, outline)
    canvas = add_outline(canvas, outline)
    if frame.get("recolor"):  # e.g. a white hurt flash: {"*": "w"}
        swap = frame["recolor"]
        source = canvas.copy()
        for key in np.unique(source):
            if key and (key in swap or "*" in swap):
                canvas[source == key] = swap.get(key, swap.get("*"))
    if frame.get("overlay"):
        lost += draw_part(canvas, frame["overlay"], ox, oy, f"{view} overlay")
    if frame.get("underlay"):
        below = blank(*spec["size"])
        lost += draw_part(below, frame["underlay"], ox, oy, f"{view} underlay")
        canvas = np.where(canvas == "", below, canvas)
    return canvas, lost


def render_all(spec: dict) -> dict[tuple[str, str], list[tuple[np.ndarray, int, int]]]:
    """{(animation, view): [(canvas, ms, lost pixels), ...]}. Without animations, a still of each view."""
    out = {}
    for anim in spec.get("animations") or {"still": None}:
        for view in views_of(spec):
            frames = frames_for(spec, anim, view) if anim != "still" or spec.get("animations") else [{}]
            out[anim, view] = []
            for frame in frames:
                canvas, lost = render_frame(spec, view, frame)
                out[anim, view].append((canvas, int(frame.get("ms", 120)), lost))
    return out


def animation_sheet(spec: dict, palette: dict, anims: list[str] | None, views: list[str] | None, mode: str, scale: int) -> Image.Image:
    rows = []
    for (anim, view), frames in render_all(spec).items():
        if (anims and anim not in anims) or (views and view not in views):
            continue
        images = [to_image(c, palette) for c, _, _ in frames]
        if mode == "onion":
            cells = []
            for i, im in enumerate(images):
                ghost = images[i - 1].copy()
                ghost.putalpha(ghost.getchannel("A").point(lambda a: a * 2 // 5))
                ghost.alpha_composite(Image.blend(Image.new("RGBA", im.size), im, 0.75))
                cells.append((f"{anim} {view} {i} over {(i - 1) % len(images)}", ghost))
            rows.append(cells)
        else:
            rows.append([(f"{anim} {view} {i} {ms}ms", im) for i, (im, (_, ms, _)) in enumerate(zip(images, frames))])
    if not rows:
        raise AssetError("Nothing matches those animations and views.")
    return contact_sheet(rows, scale)


def save_gif(spec: dict, palette: dict, path, scale: int = 6) -> None:
    """One looping GIF with every view of each animation in turn, on a ground colour."""
    everything, timeline = render_all(spec), []
    views = views_of(spec)
    for anim in dict.fromkeys(a for a, _ in everything):
        length = max(sum(ms for _, ms, _ in everything[anim, v]) for v in views)
        loops = max(1, round(1800 / length))
        for t in range(0, length * loops, 20):
            shot = []
            for v in views:
                frames, clock = everything[anim, v], t % sum(ms for _, ms, _ in everything[anim, v])
                for index, (_, ms, _) in enumerate(frames):
                    if clock < ms:
                        break
                    clock -= ms
                shot.append(index)
            if timeline and timeline[-1][:2] == [anim, shot]:
                timeline[-1][2] += 20
            else:
                timeline.append([anim, shot, 20])
    w, h = spec["size"]
    images = []
    for anim, shot, _ in timeline:
        strip = Image.new("RGBA", (w * len(views), h), (98, 125, 93, 255))
        for i, (view, index) in enumerate(zip(views, shot)):
            strip.alpha_composite(to_image(everything[anim, view][index][0], palette), (i * w, 0))
        images.append(strip.convert("RGB").resize((strip.width * scale, strip.height * scale), Image.NEAREST))
    path.parent.mkdir(parents=True, exist_ok=True)
    images[0].save(path, save_all=True, append_images=images[1:], duration=[d for *_, d in timeline], loop=0, disposal=1)
