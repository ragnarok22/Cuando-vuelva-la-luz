# Cuando vuelva la luz

A first-person psychological horror game set on Havana’s Malecón. It’s 2:37 a.m. You’re driving a 1955 Chevrolet, and there’s a child in the rearview mirror.

The [player guide](PLAYER_GUIDE.txt) covers the story, controls and first minute of driving. The game’s menus, subtitles and voice recordings are in Spanish.

## Run the game

Open `project.godot` in Godot 4.8 and press F5, or run `make run` from the project root. The main scene, `waterfront.tscn`, builds its geometry, UI and audio layers at startup, so the editor canvas looks empty. The game runs offline without plugins.

Press **Enter** for the full journey or **T** for the short trip. Both use the same driving physics. Press **W** to start moving.

## Development

Put Godot 4.8 on your `PATH` or set `GODOT=/path/to/Godot`. The Makefile uses `timeout` for noninteractive tasks. Set `T=` to run without it.

```sh
make help         # List all targets
make run          # Import assets and launch the game
make format       # Format GDScript files in place
make lint         # Run gdlint
make typecheck    # Check syntax and types with Godot
make test         # Import assets and run all three tests (default)
make simulation   # Test the simulation
make integration  # Test the game scene
make frame-rate   # Compare driving at 30, 60 and 120 FPS
make layers       # Rebuild the cockpit artwork layers
```

`format`, `lint` and `typecheck` cover `scripts/`, `tests/` and `tools/`. The formatter and linter use [uv](https://docs.astral.sh/uv/). `uvx` downloads `gdtoolkit` on first use. If `gdformat` and `gdlint` are already on your `PATH`, use `make GDTOOLKIT= format` or `make GDTOOLKIT= lint`.

## Architecture

The simulation runs in `RefCounted` classes with no direct access to nodes, input devices or the wall clock. `_physics_process` advances it in 1/60 s steps. Rendering interpolates between the two most recent snapshots.

### Driving and story

- `scripts/road.gd` defines the centerline, lanes, seawall (−6.55 m) and curb (+7.45 m). The simulation, camera and shaders share these coefficients.
- `scripts/vehicle.gd` uses a kinematic bicycle model in world coordinates. It models progressive pedals, three gears, interruptions in power during shifts, drag, braking on wet asphalt, steering play and lag, speed-dependent steering and reduced grip in puddles. The car has no reverse gear. Edit `data/driving.tres` to tune the parameters defined in `scripts/driving_settings.gd`.
- `scripts/collisions.gd` resolves contact with road edges, cars and traffic islands using oriented rectangles and substeps of at most 0.3 m. Scrapes slow the car. Severe impacts return it to a safe spot. Continuous contact counts once.
- `scripts/traffic.gd` controls the red Chevrolet and the Ladas, including following distance, braking, lane changes and light signals.
- `scripts/journey.gd` coordinates the five laps, road hazards, waves, windshield, checkpoints and sound cues. A seed makes each drive reproducible.
- `scripts/story_events.gd` runs three story events per lap. The player responds to visual cues with normal driving controls. The game records the outcome and the child comments on it. Crashing or driving past the house can send the player back to a checkpoint.
- `scripts/anomalies.gd` chooses whether a lap has an anomaly. The sky can turn red, streetlights can go dark around the car, a parked copy of Dad’s car can appear, rain can stop or the speedometer can freeze. In the mirror, the child may stare or disappear. The back seat changes only while the driver looks away.

Flash the headlights to report an anomaly. If the back seat is empty, stop and wait. Missing an anomaly or flashing without a reason repeats the lap. The first lap has no anomaly, and two consecutive failures guarantee a clear attempt.

### Rendering and sound

- `scripts/game.gd` connects the simulation to the input map, suspension, sound and graphics. `scripts/hud.gd` draws the interface.
- `scripts/waterfront.gd` builds the street, storefronts, cars, bus stop, bicycle and traffic island. The red car uses the original rear texture. The camera sits at the driver’s eye, and the headlights follow the car’s heading.
- `scripts/cockpit.gd` combines a fixed dashboard, rotating steering wheel, articulated arms, mirror, wipers and a speedometer calibrated to the painted dial. `tools/extract_layers.gd` rebuilds `art/layers/` from `art/cockpit.png` without modifying the original.
- `scripts/child.gd` animates the child at a fixed rate using a seed. He leans outward on bends, reacts to braking and bumps, breathes, blinks and shifts in his seat. His eyes lead his head toward the radio, a wave, the cinema or home. Hold **R** and he leans closer and returns your gaze. His expression changes during the blackout, and the vowels and pauses in his subtitles guide his mouth movements.
- The cockpit projects the child onto a mesh with depth so the nose, cheeks and ears move through different arcs. `shaders/face.gdshaderinc` animates eyes, eyelids, brows, lips and chin in the original crop coordinates.
- `shaders/windshield.gdshader` accumulates rain and splashes. Each blade clears only its swept arc, which gradually gets wet again.
- `scripts/sound.gd` mixes the Ogg recordings in `audio/`. Engine pitch and volume respond to rpm, load, shifts and engine braking. Wet tires, splashes, potholes, scrapes and impacts have distinct sounds. The sea is on the left and the arcades on the right. A limiter prevents clipping, and the mix ducks under the radio. The six recordings of Dad are in [voice/](voice/README.txt). The game can also finish without them.

## Tests

- `tests/simulation.gd` checks acceleration, top speed, wet braking, coasting, steering at rest, brief corrections, consistent movement and recovery from collisions. It compares three approaches to the same pothole, drives both routes using `tests/test_driver.gd` and checks the child’s gestures, anomalies and repeated laps.
- `tests/integration.gd` exercises the real scene, input map, animated mirror, steering wheel, needle, head movement, headlights, audio, pause and focus loss. It completes a short trip using keyboard inputs and verifies the final voice clip, replay, menu and full journey selection.
- `tests/frame_rate.gd` drives the game using the engine’s main loop. `make frame-rate` compares the final position, heading and speed across three fixed frame rates.

## Export to macOS

Install the Godot 4.8 macOS export templates and run `make export`. The included preset produces `build/0.2.0/Cuando vuelva la luz.app`, a universal app with a local test signature and no Apple notarization.

See [Godot.txt](Godot.txt) for engine and dependency notices and [art/fonts/](art/fonts/) for font licenses.
