"""Finds Godot and runs it for one-off jobs: checking, testing, exporting."""
import os
import re
import shutil
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import core

HERE = Path(__file__).parent / "godot"
WORKERS = max(1, min(6, (os.cpu_count() or 4) // 3))


def godot() -> str:
    """The engine: $GODOT, a binary in or a few folders above the game, or one on PATH."""
    names = [os.environ.get("GODOT"), *sorted(str(p) for folder in (core.GAME, *core.GAME.parents[:3]) for p in folder.glob("Godot_v*") if p.is_file() and "console" not in p.name), shutil.which("godot")]
    for name in names:
        if name and Path(name).is_file():
            return name
    raise core.AssetError("Godot was not found. Set the GODOT environment variable to the full path of the engine.")


def private_env(folder: str) -> dict:
    """Give the game its own empty user:// folder, so tests never touch a person's save files or each other's."""
    return {**os.environ, "APPDATA": folder, "XDG_DATA_HOME": folder}


def problems(log: str, limit: int = 25) -> list[str]:
    """Errors and warnings from an engine log, each with where it happened, without repeats."""
    found: dict[str, int] = {}
    lines = log.splitlines()
    for i, line in enumerate(lines):
        if re.match(r"\s*(SCRIPT ERROR|USER ERROR|ERROR|USER WARNING|WARNING|BROKEN|Parse Error)", line):
            where = lines[i + 1].strip() if i + 1 < len(lines) and lines[i + 1].strip().startswith("at:") else ""
            text = f"{line.strip()} {where}".strip()
            found[text] = found.get(text, 0) + 1
    return [t if n == 1 else f"{t} (x{n})" for t, n in found.items()][:limit]


def run(args: list[str], seconds: float, own_user_data: bool = True) -> tuple[int, str]:
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as folder:
        log = Path(folder) / "log.txt"
        env = private_env(folder) if own_user_data else dict(os.environ)
        command = [godot(), "--headless", "--path", str(core.GAME), "--log-file", str(log), *args]
        process = subprocess.Popen(command, env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            code = process.wait(seconds)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()
            code = -1
        return code, log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""


def ensure_imported() -> None:
    """A fresh copy of a project has no imported files yet, and the game can't start without them."""
    if not core.game_path("project.godot").exists():
        raise core.AssetError(f"There is no Godot project in {core.GAME}. Open the folder that holds project.godot, or set GAMEMINION_PROJECT to it. For a new game, create project.godot first.")
    if not core.game_path(".godot", "imported").exists():
        run(["--import"], 180)


def check_project() -> dict:
    _, imported = run(["--import"], 180)
    code, log = run(["--script", str(HERE / "check.gd")], 90)
    loaded = re.search(r"LOADED (\d+)", log)
    found = problems(imported + "\n" + log)
    return {"ok": not found and loaded is not None, "files_loaded": int(loaded[1]) if loaded else 0, "problems": found or ([] if loaded else [f"The check stopped early (exit code {code})."])}


def run_tests(pattern: str = "test_*.gd", seconds: int = 240) -> dict:
    files = sorted(core.game_path("tests").glob(pattern))
    if not files:
        raise core.AssetError(f"No tests match tests/{pattern}. A test is a script that extends SceneTree, prints what failed and calls quit(1) on failure.")

    ensure_imported()

    def one(path: Path) -> tuple[str, dict]:
        code, log = run(["--fixed-fps", "60", "--script", f"res://tests/{path.name}"], seconds)
        found = problems(log)
        output = [line for line in log.splitlines() if line.strip() and not line.startswith(("Godot Engine", "OpenGL", "   at:"))]
        broken = any(p.startswith(("SCRIPT ERROR", "Parse Error")) for p in found)
        result = "timed out" if code == -1 else "failed" if code or broken else "passed"
        return path.name, {"result": result, "output": output[-12:] if result != "passed" else output[-1:], **({"problems": found} if found else {})}

    with ThreadPoolExecutor(WORKERS) as pool:
        results = dict(pool.map(one, files))
    return {"ok": all(r["result"] == "passed" for r in results.values()), "tests": results}


def export_game(preset: str, output: str) -> dict:
    presets = core.game_path("export_presets.cfg")
    if not presets.exists() or f'name="{preset}"' not in presets.read_text(encoding="utf-8"):
        raise core.AssetError(f"No export preset called '{preset}' in export_presets.cfg.")
    target = (core.GAME.parent / "build" / output).resolve()
    if not target.is_relative_to(core.GAME.parent / "build"):
        raise core.AssetError("Exports go in the build folder beside the game.")
    target.parent.mkdir(exist_ok=True)
    before = target.stat().st_mtime if target.exists() else 0
    _, log = run(["--export-release", preset, str(target)], 240, own_user_data=False)  # Export templates live in the user's own folder.
    done = target.exists() and target.stat().st_mtime > before
    found = problems(log)
    broken = [p for p in found if p.startswith(("SCRIPT ERROR", "Parse Error"))]
    return {"ok": done and not broken, "file": str(target) if done else None, "megabytes": round(target.stat().st_size / 1e6, 1) if done else 0, "problems": found}
