# World building: tiles, variations and maps that don't look stamped

## Plan the place first
Say what the place is, who uses it, and what a player should notice first. Then block it out as zones: walkable ground, paths, water, dense scenery. Paths should lead the eye from the entrance to something interesting.

## Work in layers
1. **Quiet ground.** Most tiles should be nearly plain. If you notice the ground, it is too busy.
2. **Accents** in soft patches: flowers, worn earth, pebbles. A tile with one obvious feature shows the grid, so use it rarely.
3. **Edges** between terrains, from `blends`.
4. **Large scenery** (trees, rocks) in clumps, with clearings between.
5. **Small filler** near large things: bushes at tree edges, stones beside water.
6. **Landmarks**, placed by hand and drawn once.

## Designing variations
Draw one good seed, then ask what could differ in this place: age, damage, growth, season, how many, what someone left there. Give each variation one clear difference in outline or mass. Compare them with `preview_family`: they should look like siblings, not clones or strangers.

Suggested exposure, to adjust: ground 4-8 tiles; trees 3-5; bushes and rocks 3-4; fences and barrels 2-3; landmarks 1.

## Mixing them
- Unequal weights look natural: one common, some occasional, one rare.
- Raise `cluster` for plants, lower it for man-made things. People place things in rows, pairs and by doors.
- Use `gap` for walking room and `margin` to keep trees off paths.
- Try a few seeds and pick one, then fix what bothers you by hand.

## Readability
- Characters must stand out from the ground: less saturation and contrast below, more above.
- What blocks movement should look solid. What doesn't should look flat or soft.
- Keep the area around doors, signs and people clear.

## Check
Look at the whole map small, then walk it in the game. Can you see where to go? Can you spot a repeated tile within a second? Does anything hide the player?

Sources: Unity's [tilemap article](https://discussions.unity.com/t/how-to-create-art-and-gameplay-with-2d-tilemaps/1643416) for rule-based edges with variations. The counts, layering order and landmark advice are our own working guidance.
