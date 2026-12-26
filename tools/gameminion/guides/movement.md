# Movement: responsive and grounded

- **Start fast, stop slightly softer.** Reaching full speed in about 0.1 s feels immediate; stopping in about 0.12 s avoids a robotic halt.
- **Limit diagonals** to normal speed. Without this they are about 40% faster.
- **Remember facing** when input stops, and keep the current facing on exact diagonals so the sprite doesn't flicker.
- **Match feet to ground.** Scale walk playback by real speed, so feet don't slide, and stop walking when pushed against a wall.
- **Forgiving collisions.** Use a small box at the feet, not the whole sprite, so heads can overlap scenery behind them.
- **Dodges** cover a set distance in a committed direction: the held direction, or the facing if none. Start quickly, ease out, and let walls stop them.
- **Camera:** follow smoothly but stay on whole pixels. Look ahead only a little, and stop at map edges.
- **Contact frames** are where footstep dust and sounds belong.

Tune by playing: cross the screen, thread a one-tile gap, reverse quickly, and stop beside a door.

Sources: [GDQuest top-down movement](https://gdquest.com/tutorial/godot/2d/top-down-movement/) (diagonals, smoothed steering; its code is written for Godot 3). Other values are our own.
