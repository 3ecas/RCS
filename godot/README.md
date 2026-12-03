# TopHop 3D (Godot 4.7)

TopHop rebuilt in 3D for Godot 4.7 (Forward+, Jolt). Same game as the web version — climb the endless pastel
tower before the screen catches you — with real lighting, shadows, depth and particles. The camera faces the
tower; you move in the screen's plane exactly like the 2D game, with the same rules and numbers (1 m in 3D =
40 px in the web game).

## Open it

1. Godot 4.7 → **Import** → pick `project.godot` in this folder (or copy this folder over your TOPHOP3D project).
2. Press **F5**. The first run imports the font; everything else is built in code (no models or textures to import).

## Controls

| | Player 1 | Player 2 |
|---|---|---|
| Move | A / D (or a gamepad's stick / d-pad) | ← / → |
| Jump | W or Space (gamepad A) | ↑ |
| Drop through a platform | S | ↓ |
| Wall jump | jump while pushing away from the wall | same |

Esc / P pauses, R or Enter restarts after a run, M switches sound on and off. In the start scene player 2
joins by pressing an arrow key. Climb off the floor to start the run.

## What's in it

- **Movement:** running with acceleration, variable jump height, coyote time and jump buffering, one-way platforms,
  dropping through, wall slide and wall jump (not off the same wall twice running), springs.
- **The tower:** generated row by row, every platform within reach of the last, with side platforms as other ways
  up; moving platforms, springs, spikes on part of a platform, shurikens on tracks, lightning beams that warn
  then switch on, and fireballs from 100 m (with a warning at the top). Six colour regions, every 50 m.
- **The screen:** climbs faster as you go higher and catches up when you climb fast; it waits at the start until
  someone reaches the middle. Fall below it or touch an obstacle and you're out.
- **Look and feel:** pastel materials, soft shadows, ambient occlusion, glow, brick walls, height markers, your
  best height as a dashed line, rising background shapes, the danger band of shapes when you're near the bottom,
  dust on jumps and landings, bursts on knock-outs, BOING!, GO!, "50 m!", NEW BEST!, screen shake, generated sounds.
- **Best height** is saved (`user://tophop.cfg`).

Not in the 3D version yet: online races, the wardrobe, music, seesaws, flamethrowers and water columns.

## Files

- `main.tscn` — one node; `scripts/main.gd` builds the scene and runs the game (states, tower, camera, HUD)
- `scripts/player.gd` — a cube's movement and look
- `scripts/platform.gd` — platforms (normal, moving, spring, spikes)
- `scripts/obstacles.gd` — shuriken, lightning, fireball
- `scripts/art.gd` — materials, meshes, the brick texture, particle bursts
- `scripts/sfx.gd` — sound effects generated in code
- `scripts/conf.gd` — the numbers and colours
