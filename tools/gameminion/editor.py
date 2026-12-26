"""Passes the Godot AI plugin's editor tools through this server, connecting only when one is first used.

Run `python editor.py` with an editor open to renew godot_ai_tools.json after changing the pinned version."""
import asyncio
import json
import os
import shutil
import socket
import subprocess
from pathlib import Path

from mcp import ClientSession, StdioServerParameters
from mcp.client.stdio import stdio_client
from mcp.types import CallToolResult

import core
import engine

VERSION = "4.6.2"
TOOLS = Path(__file__).parent / "godot_ai_tools.json"
# Left out: 3D-only tools, a second test system, and changes to the person's client settings.
SKIP = {"client_manage", "gridmap_manage", "csg_manage", "test_run", "test_manage", "editor_reload_plugin", "session_activate"}


def tool_list() -> list[dict]:
    return json.loads(TOOLS.read_text(encoding="utf-8"))


def editor_is_open() -> bool:
    """The plugin listens on this port. Asking first avoids a 40 s wait when no editor is running."""
    try:
        socket.create_connection(("127.0.0.1", int(os.environ.get("GODOT_AI_PORT", "8642"))), 1).close()
        return True
    except OSError:
        return False


class Editor:
    def __init__(self):
        self.session: ClientSession | None = None
        self.keeper: asyncio.Task | None = None
        self.stop = asyncio.Event()
        self.lock = asyncio.Lock()
        self.process: subprocess.Popen | None = None

    def _params(self) -> StdioServerParameters:
        uvx = shutil.which("uvx")
        if not uvx:
            raise core.AssetError("uvx was not found. Install uv to use the editor tools.")
        env = {**os.environ, "GODOT_AI_DISABLE_TELEMETRY": "true", "PYTHONIOENCODING": "utf-8"}
        return StdioServerParameters(command=uvx, env=env, args=["--python", "3.13", f"godot-ai=={VERSION}", "attach", "--port", env.get("GODOT_AI_PORT", "8642"),
                                                                 "--ws-port", env.get("GODOT_AI_WS_PORT", "9500"), "--disable-telemetry"])

    async def _keep(self, ready: asyncio.Future) -> None:
        # One task opens and closes the connection, as the library requires.
        try:
            async with stdio_client(self._params()) as (r, w), ClientSession(r, w) as session:
                await session.initialize()
                self.session = session
                ready.set_result(None)
                await self.stop.wait()
        except BaseException as e:
            if not ready.done():
                ready.set_exception(core.AssetError(f"Could not reach the Godot AI bridge: {e}"))
            elif isinstance(e, asyncio.CancelledError):
                raise
        finally:
            self.session = None

    async def connect(self) -> ClientSession:
        async with self.lock:
            if self.session is None:
                self.stop.clear()
                ready = asyncio.get_running_loop().create_future()
                self.keeper = asyncio.create_task(self._keep(ready))
                await asyncio.wait_for(asyncio.shield(ready), 100)
            return self.session

    async def call(self, name: str, arguments: dict, seconds: float = 90) -> CallToolResult:
        if not editor_is_open():
            raise core.AssetError("No Godot editor is open. Call open_editor, or work on the files directly.")
        session = await self.connect()
        try:
            return await asyncio.wait_for(session.call_tool(name, arguments), seconds)
        except TimeoutError:
            raise core.AssetError(f"{name} took longer than {seconds:.0f} s. Is the editor open? Call open_editor.")

    async def state(self) -> dict | None:
        """The editor's state, or None if none is open."""
        if not editor_is_open():
            return None
        try:
            result = await self.call("editor_state", {}, 20)
        except core.AssetError:
            return None
        if result.is_error:
            return None
        try:
            return json.loads(result.content[0].text)
        except (ValueError, IndexError):
            return None

    async def open(self) -> dict:
        now = await self.state()
        if now:
            return {"already_open": True, "state": now}
        env = {**os.environ, "GODOT_AI_DISABLE_TELEMETRY": "true"}
        self.process = subprocess.Popen([engine.godot(), "--editor", "--path", str(core.GAME)], env=env, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(45):
            await asyncio.sleep(2)
            now = await self.state()
            if now:
                return {"opened": True, "state": now}
            if self.process.poll() is not None:
                raise core.AssetError("The editor closed while starting. Run check_project to look for errors.")
        raise core.AssetError("The editor opened but the Godot AI plugin did not connect. Is it enabled in project.godot?")

    def close(self) -> dict:
        """Close only the editor this server opened."""
        if self.process is None or self.process.poll() is not None:
            return {"closed": False, "why": "No editor was opened by this server. One opened by a person is left alone."}
        self.process.terminate()
        self.process.wait(20)
        self.process = None
        return {"closed": True}

    async def shut_down(self) -> None:
        self.stop.set()
        if self.keeper:
            await asyncio.wait([self.keeper], timeout=5)
        if self.process and self.process.poll() is None:
            self.process.terminate()


async def _renew() -> None:
    editor = Editor()
    session = await editor.connect()
    tools = [t.model_dump(by_alias=True, exclude_none=True, mode="json") for t in (await session.list_tools()).tools if t.name not in SKIP]
    keep = [{"name": t["name"], "description": t.get("description", ""), "inputSchema": t["inputSchema"]} for t in tools]
    TOOLS.write_text(json.dumps(keep, indent=1, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(len(keep), "tools saved")
    await editor.shut_down()


if __name__ == "__main__":
    asyncio.run(_renew())
