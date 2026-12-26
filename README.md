# GameMinion

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE) ![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white) ![Claude Code plugin](https://img.shields.io/badge/Claude_Code-plugin-D97757)

**An AI game-building helper: the support MCP for vibe coders who want to make games in Godot.**

Describe the game you want in your own words. Your AI agent draws it, builds it, plays it and improves it.

GameMinion extends the [Godot AI](https://github.com/hi-godot/godot-ai) MCP server with what an agent needs to make a *good* game, not just a working one:

- **Art tools** to draw and animate characters, creatures, effects, maps and lettering, with no image generator
- **Playtesting tools** to play the game, measure whether fights are fair, and send in bots
- **Game design guides** on combat, enemies, bosses, controls, balance and more
- **Plain-language requests**, so you never need to know the technical terms

Godot AI gives the agent hands inside the Godot editor. GameMinion gives it an art kit, a playtester and a design coach. Both come through one server.

It's made for 16-bit style, top-down 2D games, and set up for Claude Code.

![The hero fighting Bram, the stone guardian](docs/images/boss-fight.gif)

*From Emberheart, a game made with GameMinion. A test bot is playing.*

## Just say what you want

| You say | What Claude does |
|---|---|
| "Hitting things feels weak" | Adds a short freeze, sparks, shake and knockback, then measures a real hit |
| "The attacks are boring" | Draws a chain of different sword strikes |
| "Add a big stone monster" | Draws and animates it, gives it fair attacks, then fights it |
| "It's too hard near the end" | Has a bot play many runs, finds the spike, changes it and compares |
| "Let me send it to a friend" | Builds a Windows `.exe` |

You won't be asked about code or settings. Claude looks up the right design guide, does the work, tries it in the running game, and tells you in plain words what changed and how to try it.

Not sure how to start? Type `/` in Claude Code and look for these `gameminion` prompts:

- **make_a_game**: describe an idea and get a small version you can play
- **change_my_game**: add, change or fix something
- **draw_something**: a character, creature, object, spell or place
- **try_my_game**: have your game played, and get an honest opinion

## Emberheart: a game made with GameMinion

![Title screen, dialogue, choosing an upgrade, and the ending](docs/images/emberheart-scenes.png)

While building GameMinion, we tested its art and combat tools by making a small arena: a hero, some monsters, two bosses and 20 waves of fights.

Then we gave that arena, code and art included, to a fresh Claude Opus 5.6 agent that had never seen the project. It got GameMinion and one short brief: turn this into a complete game, with a basic story, upgrades to choose between, items to find, and slots for different spells. The design was left to the agent, and nobody helped while it worked.

**39 minutes later it had made Emberheart**, a short adventure from title screen to ending.

| Already in the arena | Added by the agent |
|---|---|
| Hero, movement, sword combo, dodge roll, fire bolt | A story with dialogue, two villagers and an ending |
| Six monsters and two bosses | A journey through a village and 10 battle places, two of its regions with new scenery |
| 20 waves of fights | Four more spells, with two spell slots and a third to unlock |
| Meadow scenery, some village art | 15 upgrades, 7 charms and 3 kinds of supplies |
| Health and mana bars, game messages | Inventory, menus, saving and sound effects |

**Villagers with something to say.** Maren tells you why the lantern went dark, and the story moves on each time you return.

![Maren explains that the Emberheart has broken](docs/images/npc-talk.gif)

**Conversations that change your game.** Pip has a gift for you, and you can only pick one.

![Walking up to Pip, talking, and choosing a charm](docs/images/npc-gift.gif)

**New spells, each with its own job.** Frost slows a crowd, spark jumps between foes, and gale throws them back.

![Casting frost, spark and gale at a group of slimes](docs/images/spells.gif)

**New places to fight in.** Here the test bot takes on the Cold Hollow.

![The bot fighting beside a frozen lake](docs/images/emberheart-hollow.gif)

**An ending worth reaching.** The flame is shared, one lantern at a time.

![Lanterns light up around the village at night](docs/images/ending.gif)

*All clips are the real game. The bot plays the two fights with Bram and by the lake; the others follow a short script, and the spell clip has its health and mana topped up.*

It also tested its own work: 658 automatic checks, and a bot that finished 15 of 16 full runs. It found and fixed problems such as fights that were too short and two spells that were far too strong. We repeated those checks and got the same results.

For developers, `HISTORY.json` holds the whole build in order: the brief, each tool call and what came back. Personal details are masked, long results are shortened, and the agent's private reasoning is left out.

What it isn't: polished by people. Nobody had played it through by hand when this was written, the sound effects were made by an agent that can't hear, and there's no music.

**[Read the exact prompt](preview/emberheart/PROMPT.md)** · **[Read the agent's report](preview/emberheart/REPORT.md)** · **[See every step it took](preview/emberheart/HISTORY.json)** · **[Play it](#play-emberheart)**

## It makes the art too

No image generator and no art subscription. Claude draws pixel art with the server's drawing tools, looks at the result and revises it. Every drawing stays editable, so "make the crown bigger" changes the crown and nothing else.

**Characters that turn, walk, fight and cast**

![The hero walking in four directions](docs/images/hero-walk.gif) ![The hero's sword strikes, spell and roll](docs/images/hero-moves.gif)

**Creatures and bosses**, with a visible warning before every attack

![A bat and a boar attacking](docs/images/creatures.gif)

![The Slime King and the Stone Golem](docs/images/bosses.gif)

**Hits, explosions and magic**

![Hit sparks, a fire burst, breaking rock and smoke](docs/images/effects.gif)

**Natural variety**, so a forest isn't one tree copied fifty times

![Variations of trees, rocks, bushes and fences](docs/images/variations.png)

**Your own or free art**, turned into editable, animated characters in your game's colours

![Four slime creatures made from one free sprite sheet](docs/images/imported.gif)

*These four started from one free [slime by rvros](https://opengameart.org/content/pixel-art-animated-slime) (CC0). Everything else shown here was drawn with the server's tools.*

## It plays what it makes

An AI can write code that runs and still be no fun to play. So Claude can test the game the way a player meets it:

- **Play in frozen time.** The game waits while Claude looks, thinks and presses the next button.
- **Measure fairness and feel.** How much warning came before that hit? Did the sword blow land with any weight?
- **Send in bots.** Many runs at once show where players would get stuck, before and after a change.
- **Check everything.** Scripts, scenes and the game's own tests.

These tools find problems. Whether the game is *fun* is still your call, so play it and say what you think.

## Get started

You need:

- [Claude Code](https://claude.com/claude-code)
- [uv](https://docs.astral.sh/uv/getting-started/installation/), which installs everything else GameMinion needs
- [Godot 4.8](https://godotengine.org/download), the standard version. Put the program beside your game folder, or set `GODOT` to its full path.

### Add GameMinion to your own game

In Claude Code, type:

```
/plugin marketplace add Hyakuya07/GameMinion
/plugin install gameminion@gameminion
```

Then open your game's folder in a new Claude Code session and say what you want. GameMinion finds the Godot project in that folder. If you keep several games side by side, open the one you mean, or set `GAMEMINION_PROJECT` to its path.

Only want the server, without the plugin? Download the project, then add it from inside that folder:

```
git clone https://github.com/Hyakuya07/GameMinion.git
cd GameMinion
claude mcp add --scope user gameminion -- uv run --project "$PWD/tools/gameminion" python "$PWD/tools/gameminion/server.py"
```

Drawing, playing and checking work straight away. The Godot editor tools also need the Godot AI plugin: from this repository, copy `preview/emberheart/game/addons/godot_ai` into your project's `addons` folder and enable it in Godot.

### Play Emberheart

Download this repository, open `preview/emberheart/game/project.godot` in Godot and press **F5**.

| Move | Sword | Spells | Use supply | Roll | Talk, open | Satchel | Pause |
|---|---|---|---|---|---|---|---|
| WASD | J | K, L | U | Space | E | Tab | Esc |

The game shows its controls as you go, including the ones for arrow keys. A gamepad is set up but hasn't been tried.

Want to change it? Open this folder in Claude Code, allow the `gameminion` server when asked, and say what you'd like.

**Good to know**
- It isn't meant for 3D games.
- It has no tools for music or sound yet.
- So far it has been tested on Windows only.
- Exporting a game needs Godot's export templates and an export preset. Emberheart already has a Windows preset.

## What's inside

69 tools and 17 design guides behind one server:

| | |
|---|---|
| **Draw** | Characters, animation, effects, tiles, maps, fonts, variations, imported sprite sheets |
| **Build** | Scenes, scripts, UI and more in the Godot editor; project check; tests; export |
| **Play** | Controlled play sessions, feel report, bots with before-and-after comparison |
| **Know how** | Guides on art, animation, combat, enemies, bosses, controls, story, menus, balance and more |

The guides advise and Claude decides, so games don't all come out the same. See [FOLDER_STRUCTURE.md](FOLDER_STRUCTURE.md) for where everything is.

## Licence

GameMinion and Emberheart are free to use, change and share under the [MIT licence](LICENSE). The parts made by others keep their own licences, listed below.

## Credits

GameMinion builds on [Godot AI](https://github.com/hi-godot/godot-ai) (MIT licence), which provides the 40 Godot editor tools. It is an independent project, not endorsed by the Godot AI authors. See [CREDITS.md](tools/gameminion/CREDITS.md) for details, and the [art credits](preview/emberheart/game/assets/third_party/CREDITS.md) for the slime artwork.

GameMinion is not affiliated with or endorsed by the Godot Foundation.
