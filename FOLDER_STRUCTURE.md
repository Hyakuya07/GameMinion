# Folder structure

```
.mcp.json                 The one MCP server Claude Code loads: gameminion
.claude-plugin/           Lets Claude Code install GameMinion as a plugin from this folder
.claude/agents/           game-builder: an agent that builds from a short brief using gameminion
CLAUDE.md                 Rules for working in this repo
LICENSE                   MIT licence
README.md                 What this is, for people who want to use it
CHANGELOGS.md             Core codebase changes, with commit hashes
Godot_v4.8-*.exe          Engine binaries (not in git)
preview/emberheart/       Emberheart, a game a fresh agent made with GameMinion
  PROMPT.md               Everything the agent was told
  REPORT.md               The agent's own report, and what was checked afterwards
  HISTORY.json            Every tool call the agent made and what came back, masked and shortened
  build/                  Exported game (not in git)
  game/                   The Godot 4.8 project (320x180, pixel-art settings)
    addons/godot_ai/      Godot AI plugin 4.6.2 (third-party, MIT)
    design/               emberheart.md (game design), palette, asset sources (specs/), map layouts (maps/)
    assets/               Generated art and fonts; third_party/ holds art from others, with CREDITS.md
    scenes/               title.tscn (main scene), journey.tscn (the game), hero, mobs, spells, UI
    scripts/player.gd     Moves, sword combo, roll, spells, supplies
    scripts/combat/       Mobs, bosses, hits, hazards, spells, Fx (freeze, shake, flash)
    scripts/game/         library.gd (all content tables), run.gd (progress, saving), sfx.gd (generated sounds)
    scripts/ui/           HUD, messages, title, dialogue, choices, satchel, menu
    scripts/world/        Map builder, the journey from place to place, pickups
    tests/                Headless tests, and the bot used by play_bots
docs/images/              Pictures for the README, made from Emberheart
tools/gameminion/         MCP server: art, Godot editing, playtesting and design advice
  .claude-plugin/         Plugin details and icon
  CREDITS.md              Godot AI, which provides the editor tools (MIT)
  server.py               Tools, their descriptions and the agent instructions
  core.py                 Paths, palette, spec storage and edits
  sprites.py              Parts, shapes, outlines and preview sheets
  animation.py            Character views, poses, frames and GIFs
  tiles.py                Tilesets, terrain edges and pattern-based map layouts
  fonts.py                Pixel fonts and title lettering
  lint.py, hints.py       Broken-output checks; design advice
  export.py               Godot files
  engine.py               Finds and runs Godot: project check, tests, game export
  playtest.py             Frozen-time play sessions, feel report, bot runs
  editor.py               Passes the Godot AI plugin's editor tools through (list in godot_ai_tools.json)
  godot/                  Scripts run inside the game: play driver, project check
  guides/                 Guides the agent reads on demand: art, animation, adding moves,
                          attack combos, controls, movement, combat impact, effects,
                          mob behaviour, boss fights, game messages, world building,
                          building a game, playtesting, balance,
                          story and menus, plain requests
  tests/                  Unit tests, a live server test and a played session
```
