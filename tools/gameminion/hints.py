"""Short, situational advice added to results. The agent decides whether it applies."""
import fonts
from animation import views_of
from sprites import render_effect


def hints_for(spec: dict) -> list[str]:
    tips = []
    if spec["kind"] == "character":
        views, anims = views_of(spec), spec.get("animations", {})
        missing = [v for v in ("down", "up", "right") if v not in views]
        if missing and not spec.get("credit"):
            tips.append(f"Missing views: {', '.join(missing)}. A character that moves needs down, up and a side view; the other side is mirrored for you.")
        if not spec.get("credit") and "left" not in spec["views"] and "right" in spec["views"]:
            tips.append("Left mirrors right. If the design is asymmetric (sword hand, eye patch, sash), draw a left view so details don't swap sides.")
        if not anims:
            tips.append("Next: animate_character. Idle and walk make it feel alive; fighters usually also need attack, hurt and defeat. See get_guide('character-animation').")
        elif "walk" in anims and not any(a.startswith("attack") for a in anims):
            tips.append("If this character fights, plan attack, hurt and defeat too. Bystanders don't need them.")
        elif sum(a.startswith("attack") for a in anims) == 1 and not spec.get("credit"):
            tips.append("There is one attack animation, so repeated attacks will look identical. Consider a chain of different strikes. See get_guide('attack-combos').")
        for name, data in anims.items():
            times = {f.get("ms", 120) for f in data["frames"]}
            if name.startswith("attack") and len(times) == 1 and len(data["frames"]) > 2:
                tips.append(f"'{name}' has even timing. Holding the impact frame longer than the swing usually gives it weight.")
    elif spec["kind"] == "effect":
        frames = spec["frames"]
        if len(frames) == 1:
            tips.append("One frame will pop in and out. A start, a peak and a fade make it read as an event.")
        elif len(frames) > 2 and not spec.get("loop"):
            sizes = [int((c != "").sum()) for c, _, _ in render_effect(spec)]
            if sizes[-1] >= max(sizes) * 0.8:
                tips.append("The last frame is about as big as the peak, so it will vanish abruptly. Let it thin out or break apart.")
        if not spec.get("loop"):
            tips.append("Seen often? Make two or three versions, or rotate and flip it in the game, so hits don't look identical. See get_guide('effects').")
    elif spec["kind"] == "font":
        glyphs, style = fonts.glyph_rows(spec), spec.get("style") or {}
        missing = [c for c in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,!?'" if not fonts.lookup(c, glyphs)]
        if missing:
            tips.append(f"No glyph for {' '.join(missing)}. Text using them will show gaps.")
        if not style.get("outline"):
            tips.append("Without an outline, this will be hard to read over grass or effects. Fine on a solid panel.")
        if not spec.get("from"):
            tips.append("Derive title lettering from this font with from_font and a style. See get_guide('game-messages') for when and how to show it.")
    elif spec["kind"] == "tileset":
        grounds = [n for n, t in spec["tiles"].items() if not t.get("overlay")]
        if len(grounds) == 1:
            tips.append(f"'{grounds[0]}' is the only ground tile, so large areas will show a grid. Add quiet variations, plus a few showier ones to use rarely.")
        if len(grounds) > 1 and not spec.get("blends"):
            tips.append("Two terrains meeting in straight tile edges look artificial. 'blends' draws all 15 edge and corner tiles for you.")
    elif spec["kind"] == "map":
        for rule in spec.get("scatter", []):
            if len(rule["sprites"]) == 1:
                tips.append(f"'{next(iter(rule['sprites']))}' is scattered as identical copies. Consider create_variants, then mix them by weight.")
        if spec.get("scatter") and not spec.get("place"):
            tips.append("Nothing is placed by hand. A landmark or two gives players something to steer by.")
    elif spec.get("repeats") and not spec.get("family"):
        tips.append("This will repeat in the world, so one static copy will look stamped. Design a few purposeful variations (wear, growth, silhouette) and mix them. See get_guide('art-direction').")
    return tips[:3]
