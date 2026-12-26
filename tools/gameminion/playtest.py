"""Plays the game under control: frozen-time sessions, scripted scenarios, bots and what they measured."""
import json
import re
import socket
import statistics
import subprocess
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import core
import engine

DEFAULTS = {"scene": "", "foes": "mobs", "health": "health", "bot": "res://tests/playtest_bot.gd"}
QUICK_REACTION = 0.25  # Seconds. Most people need about this long to react to something they expected.


def config() -> dict:
    path = core.game_path("design", "playtest.json")
    return {**DEFAULTS, **(json.loads(path.read_text(encoding="utf-8")) if path.exists() else {})}


def main_scene() -> str:
    for line in core.game_path("project.godot").read_text(encoding="utf-8").splitlines():
        if line.startswith("run/main_scene="):
            return line.split("=", 1)[1].strip('"')
    raise core.AssetError("The project has no main scene. Pass scene, or set one in the project settings.")


class Session:
    """One running copy of the game, stopped between commands."""

    def __init__(self, scene: str = "", seed: int = 1, headless: bool = False):
        engine.ensure_imported()
        settings = config()
        self.folder = tempfile.TemporaryDirectory(ignore_cleanup_errors=True)
        self.log = Path(self.folder.name) / "log.txt"
        self.read_to = 0
        self.shots = 0
        self.events: list[dict] = []
        self.told: dict = {}
        listener = socket.socket()
        listener.bind(("127.0.0.1", 0))
        listener.listen(1)
        listener.settimeout(40)
        screen = ["--headless"] if headless else ["--windowed", "--position", "-3000,100", "--disable-vsync", "--audio-driver", "Dummy"]
        command = [engine.godot(), *screen, "--path", str(core.GAME), "--log-file", str(self.log), "--fixed-fps", "60", "--script", str(engine.HERE / "driver.gd"),
                   "--", str(listener.getsockname()[1]), scene or settings["scene"] or main_scene(), str(seed), settings["foes"], settings["health"]]
        self.process = subprocess.Popen(command, env=engine.private_env(self.folder.name), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        try:
            self.link = listener.accept()[0]
        except TimeoutError:
            found = self.problems()
            self.close()
            raise core.AssetError("The game did not start. " + (" ".join(found[:5]) or "Run check_project to look for errors."))
        finally:
            listener.close()
        self.reader = self.link.makefile("r", encoding="ascii")

    def send(self, seconds: float = 120, **command) -> dict:
        self.link.settimeout(seconds)
        try:
            self.link.sendall((json.dumps(command) + "\n").encode())
            line = self.reader.readline()
        except TimeoutError:
            self.close()
            raise core.AssetError(f"The game stopped answering for {seconds:.0f} s, so it was closed. Look for an endless loop.")
        except OSError:
            line = ""
        if not line:
            found = self.problems()
            self.close()
            raise core.AssetError("The game closed. " + " ".join(found[:5]))
        answer = json.loads(line)
        self.events += answer.get("events", [])
        found = self.problems()
        if found:
            answer["problems"] = found
        return answer

    def problems(self) -> list[str]:
        """What the engine complained about since the last time we asked."""
        if not self.log.exists():
            return []
        text = self.log.read_text(encoding="utf-8", errors="replace")
        fresh, self.read_to = text[self.read_to:], len(text)
        return engine.problems(fresh, 10)

    def step(self, seconds: float, until: str, hold: list[str], tap: list[str], watch: dict[str, str], every: float, looks: list[float], bot: bool = False) -> dict:
        frames = max(1, round(seconds * 60))
        if frames > 60 * 180:
            raise core.AssetError("Step at most 180 seconds at a time.")
        self.shots += 1
        pattern = str(Path(self.folder.name) / f"s{self.shots}_%05d.png")
        return self.send(cmd="step", frames=frames, until=until, hold=hold, tap=tap, watch=watch, every=max(1, round(every * 60)),
                         shots=[min(frames, max(1, round(t * 60))) for t in looks], path=pattern, bot=config()["bot"] if bot else "")

    def news(self, player: dict) -> dict:
        """What changed about the player since the last answer; the full list is only useful once."""
        fresh = {k: v for k, v in player.items() if self.told.get(k, self) != v or k in ("at", "animation")}
        self.told = player
        return fresh

    def look(self) -> dict:
        self.shots += 1
        return self.send(cmd="look", path=str(Path(self.folder.name) / f"look{self.shots}.png"))

    def close(self) -> None:
        try:
            self.link.close()
        except (OSError, AttributeError):
            pass
        try:
            self.process.wait(1)
        except subprocess.TimeoutExpired:
            self.process.kill()
            self.process.wait()
        self.folder.cleanup()


def _move(attacker: dict) -> str:
    """A foe's move, the same name whichever way it faces."""
    return f"{attacker['who']} / {re.sub(r'_(left|right|up|down)$', '', attacker['move'])}"


def _middle(values: list[float]) -> float:
    return round(statistics.median(values), 2)


def feel_report(events: list[dict]) -> dict:
    """Sum up what a session recorded: what hurt the player, how hits felt, and where nothing happened."""
    hurts = [e for e in events if e["kind"] == "player_hurt"]
    hits = [e for e in events if e["kind"] == "hit_feedback"]
    report: dict = {"hits_taken": len(hurts), "hits_landed": len(hits), "foes_beaten": sum(e["kind"] == "foe_gone" for e in events)}
    notes = []
    sources: dict[str, list[float]] = {}
    unexplained = 0
    for hurt in hurts:
        if hurt["attackers"]:
            first = hurt["attackers"][0]
            sources.setdefault(_move(first), []).append(first["warning"])
        else:
            unexplained += 1
    report["warning_before_damage_s"] = {k: {"times": len(v), "shortest": min(v), "typical": _middle(v)} for k, v in sources.items()}
    for name, times in sources.items():
        if min(times) < QUICK_REACTION:
            notes.append(f"{name} hurt the player {min(times)} s after its move began. People need about {QUICK_REACTION} s even when ready. Is the tell visible earlier? See get_guide('mob-behaviour').")
    if unexplained:
        notes.append(f"{unexplained} hit(s) came while no foe was in a move: a projectile, hazard or contact. Check that the player could see it coming.")
    if hits:
        report["feedback_per_hit"] = {k: {"typical": _middle([h[k] for h in hits]), "most": max(h[k] for h in hits)} for k in ("freeze_ms", "shake_px", "push_px", "new_nodes")}
        silent = [k for k, v in report["feedback_per_hit"].items() if v["most"] == 0]
        if silent:
            notes.append(f"No hit produced any {', '.join(silent)}. That can be right for a light hit, but see get_guide('combat-impact').")
    times = [e["t"] for e in events if e["kind"] != "text"]
    if len(times) > 1:
        gap, at = max((b - a, a) for a, b in zip(times, times[1:]))
        report["longest_quiet_stretch"] = {"seconds": round(gap, 1), "from": at}
    report["notes"] = notes
    report["remember"] = "These are measurements. Whether it is fun is still a person's call."
    return report


def tell_story(events: list[dict], limit: int = 40) -> list[str]:
    """Events as short lines, for reading."""
    lines = []
    for e in events:
        k = e["kind"]
        if k == "player_hurt":
            why = ", ".join(f"{a['who']} {a['move']} began {a['warning']} s ago, {a['distance']} px away" for a in e["attackers"]) or "no foe mid-move"
            lines.append(f"{e['t']}s player lost {e['lost']} (now {e['health']}): {why}")
        elif k == "foe_hurt":
            lines.append(f"{e['t']}s {e['who']} lost {e['lost']} (now {e['health']})")
        elif k == "text":
            lines.append(f"{e['t']}s text: {e['text']}")
        elif k == "scene":
            lines.append(f"{e['t']}s scene: {e['path']}")
        elif k in ("foe_new", "foe_gone"):
            lines.append(f"{e['t']}s {e['who']} {'appeared' if k == 'foe_new' else 'is gone'}")
    return lines if len(lines) <= limit else lines[: limit // 2] + [f"... {len(lines) - limit} more ..."] + lines[-limit // 2 :]


def _saved(label: str) -> Path:
    return core.game_path(".playtest", core.check_name(label) + ".json")


def run_bots(runs: int, seconds: float, scene: str, setup: str, label: str, compare_to: str) -> dict:
    script = config()["bot"]
    if not core.game_path(script.removeprefix("res://")).exists():
        raise core.AssetError(f"There is no bot at {script}. get_guide('playtesting') shows the three functions it needs.")
    before = None
    if compare_to:
        if not _saved(compare_to).exists():
            raise core.AssetError(f"No saved result called '{compare_to}'.")
        before = json.loads(_saved(compare_to).read_text(encoding="utf-8"))

    def one(seed: int) -> dict:
        session = Session(scene, seed, headless=True)
        try:
            if setup:
                ready = session.send(cmd="eval", code=setup)
                if ready.get("problems"):
                    return {"outcome": "setup failed", "stages": [], "hurts": [], "problems": ready["problems"]}
            return session.send(170, cmd="bot", script=script, frames=round(seconds * 60))
        except core.AssetError as e:
            return {"outcome": "crashed", "stages": [], "hurts": [], "problems": [str(e)]}
        finally:
            session.close()

    engine.ensure_imported()  # Once here, rather than by every run at the same time.
    began = time.time()
    with ThreadPoolExecutor(engine.WORKERS) as pool:
        results = list(pool.map(one, range(1, max(1, min(runs, 24)) + 1)))
    outcomes: dict[str, int] = {}
    stages: dict[str, dict] = {}
    blame: dict[str, float] = {}
    ends: dict[str, int] = {}
    stuck = []
    for seed, r in enumerate(results, 1):
        name = r.get("outcome") or r.get("error", "?")
        outcomes[name] = outcomes.get(name, 0) + 1
        for s in r.get("stages", []):
            seen = stages.setdefault(s["stage"], {"visits": 0, "lost": [], "seconds": []})
            seen["visits"] += 1
            seen["lost"].append(s["lost"])
            seen["seconds"].append(s.get("seconds", 0))
        if r.get("stages") and name not in ("won", "finished"):
            ends[r["stages"][-1]["stage"]] = ends.get(r["stages"][-1]["stage"], 0) + 1
            state = r.get("state", {})
            stuck.append({"seed": seed, "outcome": name, "stage": r["stages"][-1]["stage"], "seconds_there": r["stages"][-1].get("seconds"), "player_at": state.get("player", {}).get("at"), "foes_left": state.get("foe_count"), "text": state.get("text", [])[:4]})
        for h in r.get("hurts", []):
            who = _move(h["attackers"][0]) if h["attackers"] else "projectile, hazard or contact"
            blame[who] = blame.get(who, 0) + h["lost"]
    summary = {
        "runs": len(results), "outcomes": outcomes, "runs_that_ended_at": ends,
        "stages": {k: {"visits": v["visits"], "health_lost": round(statistics.mean(v["lost"]), 1), "seconds": round(statistics.mean(v["seconds"]), 1)} for k, v in stages.items()},
        "health_lost_to": {k: round(v / len(results), 1) for k, v in sorted(blame.items(), key=lambda x: -x[1])[:8]},
        "took_seconds": round(time.time() - began),
    }
    if stuck:
        summary["unfinished"] = stuck[:6]
        summary["to_see_why"] = "play_start with that seed and the same setup, then play_step with bot=true."
    found = {p: 1 for r in results for p in r.get("problems", [])}
    if found:
        summary["problems"] = list(found)[:10]
    core.write_json(_saved(label), summary)
    if before:
        summary["compared_with"] = {
            "label": compare_to, "outcomes_before": before["outcomes"],
            "health_lost_change": {k: round(v["health_lost"] - before["stages"][k]["health_lost"], 1) for k, v in summary["stages"].items() if k in before["stages"]},
        }
    if len(results) < 6:
        summary["caution"] = "Few runs, so differences may be luck. Use 8 or more before trusting a comparison."
    return summary
