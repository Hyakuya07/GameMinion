# Art direction: palette, readability, variations and patterns

You decide the look. These are reasons and starting points, not rules to follow blindly.

## Start with a few seeds
Draw a small set that settles the style: one character, one ground tile, one prop. Judge them together at game size. Only then derive the rest. It is cheaper to change three seeds than thirty assets.

## Palette
- About 32 shared colours in ramps of 3-4 steps per material.
- Shift hue along a ramp: shadows towards blue or purple, highlights towards yellow. Ramps that only change brightness look flat.
- Characters need more contrast and saturation than the ground they stand on.

## Shape and light
- The silhouette comes first. If it is unclear as a solid blob, details won't save it.
- Pick one light direction (upper left is usual) and keep it everywhere.
- Shade in clusters of pixels. Avoid lone pixels, and avoid shading evenly around every edge.
- Outlines: dark, but softer where light hits. A dark version of the neighbouring colour often beats black.
- At 32x32 a face is a few pixels. Eyes and hair shape carry the identity.

## Variations instead of copies
One repeated static asset makes a grid the eye picks out at once. For anything that repeats, design variations:
- **Change something meaningful:** wear, growth, density, size, silhouette, a small story detail. Recolouring alone still looks like a copy.
- **Keep the family resemblance:** same palette ramp, light, and scale.
- **How many?** Judge by exposure. Ground covering the screen may want 4-8, mostly quiet with a few showy ones; a barrel seen three times may want 2-3.
- **When not to:** unique landmarks, important items and interactive objects should stay consistent so players recognise them.

## Using variations in patterns
- Use weights: plain versions most of the time, distinctive ones rarely. Distinctive tiles are what reveal repetition.
- Group them. Flowers, rocks and trees grow in clusters with gaps, not at even spacing.
- Let places explain patterns: worn ground on paths, moss near water, tall grass away from feet.
- Leave quiet areas so characters and exits stand out.
- Place landmarks by hand. Fill the rest with rules.

## Check
Look at game size (scale 2), in greyscale if unsure, and beside existing assets.

Sources: our own working guidance. Unity's [tilemap article](https://discussions.unity.com/t/how-to-create-art-and-gameplay-with-2d-tilemaps/1643416) supports automatic edge rules plus variations of them, and simpler tiles for background areas.
