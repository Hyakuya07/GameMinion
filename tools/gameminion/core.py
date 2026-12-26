"""Paths, palette and spec storage shared by every tool."""
import copy
import json
import os
import re
from pathlib import Path



def find_game() -> Path:
    """The Godot project to work on: the one named in GAMEMINION_PROJECT, else the one in the folder the agent was opened in."""
    if os.environ.get("GAMEMINION_PROJECT"):
        return Path(os.environ["GAMEMINION_PROJECT"]).resolve()
    here = Path(os.environ.get("CLAUDE_PROJECT_DIR") or Path.cwd()).resolve()
    for folder in (here, here / "game"):
        if (folder / "project.godot").exists():
            return folder
    nearby = [p for depth in ("*", "*/*", "*/*/*") for p in here.glob(depth + "/project.godot") if not any(part.startswith(".") for part in p.relative_to(here).parts)]
    return nearby[0].parent if len(nearby) == 1 else here


GAME = find_game()
VIEWS = ("down", "up", "left", "right")


class AssetError(ValueError):
    """A problem the agent can fix. The message says how."""


def game_path(*parts: str) -> Path:
    path = GAME.joinpath(*parts).resolve()
    if not path.is_relative_to(GAME):
        raise AssetError(f"Path {'/'.join(parts)} is outside the game folder.")
    return path


def check_name(name: str) -> str:
    if not re.fullmatch(r"[a-z][a-z0-9_]{0,47}", name):
        raise AssetError(f"Name '{name}' must be snake_case: a-z, 0-9 and _, starting with a letter.")
    return name


def write_json(path: Path, data) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(_pretty(data) + "\n", encoding="utf-8", newline="\n")


def _pretty(data, indent: int = 0) -> str:
    """JSON with short values on one line, and pixel rows stacked so a drawing can be read in the file."""
    flat = json.dumps(data, ensure_ascii=False)
    is_drawing = isinstance(data, list) and len(data) > 1 and all(isinstance(v, str) for v in data)
    if not data or not isinstance(data, (dict, list)) or (len(flat) + indent <= 110 and not is_drawing):
        return flat
    pad = " " * (indent + 1)
    if isinstance(data, dict):
        items = [f"{pad}{json.dumps(k, ensure_ascii=False)}: {_pretty(v, indent + 1)}" for k, v in data.items()]
        return "{\n" + ",\n".join(items) + "\n" + " " * indent + "}"
    return "[\n" + ",\n".join(pad + _pretty(v, indent + 1) for v in data) + "\n" + " " * indent + "]"


def spec_path(name: str) -> Path:
    return game_path("design", "specs", check_name(name) + ".json")


def load_spec(name: str) -> dict:
    path = spec_path(name)
    if not path.exists():
        known = sorted(p.stem for p in path.parent.glob("*.json"))
        raise AssetError(f"No asset named '{name}'. Existing assets: {', '.join(known) or 'none yet'}.")
    return json.loads(path.read_text(encoding="utf-8"))


def save_spec(spec: dict) -> None:
    write_json(spec_path(spec["name"]), spec)


def list_specs() -> dict:
    folder = game_path("design", "specs")
    return {p.stem: json.loads(p.read_text(encoding="utf-8"))["kind"] for p in sorted(folder.glob("*.json"))}


def load_palette() -> dict:
    """Return {key: (r, g, b, 255)}."""
    path = game_path("design", "palette.json")
    if not path.exists():
        raise AssetError("No palette yet. Call set_palette first; get_guide('art-direction') explains how to choose one.")
    colors = json.loads(path.read_text(encoding="utf-8"))["colors"]
    return {k: (*bytes.fromhex(v["hex"].lstrip("#")), 255) for k, v in colors.items()}


def save_palette(colors: dict) -> dict:
    clean = {}
    for key, value in colors.items():
        value = value if isinstance(value, dict) else {"hex": value}
        if len(key) != 1 or key in ". ":
            raise AssetError(f"Palette key '{key}' must be one character, and not '.' or space (both mean transparent).")
        if not re.fullmatch(r"#?[0-9a-fA-F]{6}", value.get("hex", "")):
            raise AssetError(f"Colour '{key}' needs a hex value such as '#3a5f8b'.")
        clean[key] = {"hex": "#" + value["hex"].lstrip("#").lower(), "use": value.get("use", "")}
    if not 2 <= len(clean) <= 64:
        raise AssetError("Use 2 to 64 colours; about 32 suits a 16-bit look.")
    write_json(game_path("design", "palette.json"), {"colors": clean})
    return clean


def apply_edits(spec: dict, edits: list[dict]) -> dict:
    """Edits are {"path": "views/down/parts/hair/at", "value": ...}; a null value deletes the entry."""
    spec = copy.deepcopy(spec)
    for edit in edits:
        keys = edit["path"].strip("/").split("/")
        node = spec
        for i, key in enumerate(keys[:-1]):
            if isinstance(node, list):
                node = node[_index(node, key, edit["path"])]
            else:
                node = node.setdefault(key, {})
            if not isinstance(node, (dict, list)):
                raise AssetError(f"'{'/'.join(keys[: i + 1])}' is a plain value, so '{edit['path']}' does not exist.")
        last = keys[-1]
        if isinstance(node, list):
            index = _index(node, last, edit["path"], extra=1)
            if edit.get("value") is None:
                node.pop(index)
            elif index == len(node):
                node.append(edit["value"])
            else:
                node[index] = edit["value"]
        elif edit.get("value") is None:
            node.pop(last, None)
        else:
            node[last] = edit["value"]
    return spec


def _index(items: list, key: str, path: str, extra: int = 0) -> int:
    if not key.isdigit() or int(key) >= len(items) + extra:
        raise AssetError(f"In '{path}', '{key}' must be an index from 0 to {len(items) - 1 + extra}.")
    return int(key)
