# Cuando vuelva la luz

**A first-person psychological horror game set on Havana’s Malecón.**

It’s 2:37 a.m. You’re driving a 1955 Chevrolet along the seawall. Your father’s voice comes through the radio. The child watching you in the rearview mirror is you at eight years old.

![Cockpit artwork: rain on the windshield, Havana’s waterfront ahead and a child reflected in the rearview mirror](art/cockpit.png)

You have five laps to get home. Learn the street on the first lap. On the next, watch for what’s changed. Flash your headlights to tell your father when something looks wrong.

[Play](#play) · [Controls](#controls) · [Player guide](PLAYER_GUIDE.txt) · [Development](#development) · [MIT license](LICENSE)

## Play

1. Download [Godot 4.8](https://godotengine.org/download/) and clone or download this repository.
2. In the Godot Project Manager, choose **Import** and select [`project.godot`](project.godot). Open the project and wait for the first import to finish.
3. Press **F5**, choose a trip, then hold **W** to pull away.

| Menu option | Key | Approx. time | What to expect |
| --- | --- | --- | --- |
| Arrancar | `Enter` | 9–10 min | The full journey, with all the dialogue |
| Prueba corta | `T` | 2–3 min | The same 15 story events, with shorter stretches of road and less dialogue |

The game runs offline without plugins. Menus, dialogue and subtitles are in **Spanish**. The [English player guide](PLAYER_GUIDE.txt) walks you through the first minute.

**Seeing an empty scene in the editor?** That’s expected. The game builds the street, cockpit and interface at runtime.

## Controls

| Action | Keyboard or mouse |
| --- | --- |
| Accelerate / brake | `W` / `S` or `↑` / `↓` |
| Steer | `A` / `D` or `←` / `→` |
| Flash headlights | `Space` or left-click |
| Look closer at the mirror | Hold `R` or the right mouse button |
| Move your head | Move the mouse or use the trackpad |
| Wipe the windshield / honk | `L` / `H` |
| Pause / return to the menu | `Esc` or `P` to pause, then `Q` for the menu |
| Toggle indicators / mute audio | `V` / `M` |
| Toggle fullscreen | `F` or `F11` |

The game includes brief flashes, sudden lighting changes and camera movement. Press **`N`** to reduce motion.

<details>
<summary>Stuck on the same lap? (Gameplay spoilers)</summary>

Missing an anomaly or flashing without a reason makes you repeat the lap. Check the sky, streetlights, parked cars, speedometer and the people sitting on the seawall. Look in the mirror again after you’ve looked away. If the back seat is empty, **stop and wait** for the child to return. After two failed attempts, the next attempt has no anomaly.

</details>

## Development

Run these commands from the repository root with `godot` on your `PATH`. To use a different executable, pass `GODOT=/path/to/Godot` to `make`. If your system lacks `timeout`, pass `T=` (for example, `make T= run`).

```sh
make run        # Import assets and launch the game
make test       # Import assets and run all four test suites
make typecheck  # Check GDScript syntax and types with Godot
make lint       # Run gdlint
make format     # Format GDScript files in place
make help       # List all targets
```

Linting and formatting use [uv](https://docs.astral.sh/uv/) to run the pinned version of `gdtoolkit`. If `gdlint` and `gdformat` are already installed, use `make GDTOOLKIT= lint` or `make GDTOOLKIT= format`.

### How the game works

[`game.gd`](scripts/game.gd) reads input and advances the simulation at 60 ticks per second. The simulation uses `RefCounted` classes independent of the scene tree and wall clock. The same seed and inputs reproduce the same drive. Rendering interpolates between the two latest snapshots.

| Area | Where to start |
| --- | --- |
| Driving | Tune steering, grip and braking in [`driving.tres`](data/driving.tres). [`vehicle.gd`](scripts/vehicle.gd) applies those settings to a three-speed car with a kinematic bicycle model. |
| Road and traffic | [`road.gd`](scripts/road.gd) defines the curves and lanes shared by the simulation, camera and shaders. [`traffic.gd`](scripts/traffic.gd) controls other drivers. [`collisions.gd`](scripts/collisions.gd) resolves impacts and scrapes. |
| Story | [`journey.gd`](scripts/journey.gd) manages laps and checkpoints. [`story_events.gd`](scripts/story_events.gd) tracks three encounters per lap. [`anomalies.gd`](scripts/anomalies.gd) decides what changes and whether the lap repeats. |
| Street and cockpit | [`waterfront.gd`](scripts/waterfront.gd) builds the street. [`street_life.gd`](scripts/street_life.gd) places the same people on every lap: anglers and couples on the seawall, smokers under the arcades and, in the blackout, neighbours in their doorways. The [street shader](shaders/street.gdshader) lights lamps and televisions behind the shutters, and candles when the power fails. [`cockpit.gd`](scripts/cockpit.gd) animates the wheel, arms and instruments. The [windshield shader](shaders/windshield.gdshader) clears rain only where the blades pass. |
| Rearview mirror | [`child.gd`](scripts/child.gd) reacts to driving and eye contact. [`mirror_child.gd`](scripts/mirror_child.gd) poses the 3D model in a dedicated viewport. Vowels and pauses in the subtitles guide his mouth movements. |
| Audio | [`sound.gd`](scripts/sound.gd) lowers the engine, road and weather sounds during speech. [`dialogue.gd`](scripts/dialogue.gd) contains the driver's and child's lines. The [voice guide](voice/README.txt) lists the recording paths. |

To rebuild the cockpit layers after editing [`art/cockpit.png`](art/cockpit.png), run `make layers`. The [extraction tool](tools/extract_layers.gd) writes to [`art/layers/`](art/layers/) and leaves the source image intact.

Edit the child in [Blender](art/blender/child.blend) and export as [glTF Binary](art/child.glb) with shape keys and the packed texture. Keep the object and shape key names intact. Godot animates the eyes, head, shoulders and facial expressions at runtime. Blender is optional for running the game.

### Run individual tests

Run `make import` first on a fresh checkout. Each test runs headless.

| Command | What it checks |
| --- | --- |
| [`make simulation`](tests/simulation.gd) | Vehicle handling, hazards, collision recovery, story outcomes and repeatable routes using the [test driver](tests/test_driver.gd) |
| [`make street-life`](tests/street_life.gd) | The people along the Malecón stay in place on every lap, and the seawall turns around only far ahead of the car |
| [`make integration`](tests/integration.gd) | Keyboard input, cockpit animation, audio, pause, replay and a complete short trip in the main scene |
| [`make frame-rate`](tests/frame_rate.gd) | Identical final position, heading and speed at 30, 60 and 120 FPS |

### Export for macOS

Install the Godot 4.8 macOS export templates and run `make export`. The [export preset](export_presets.cfg) builds a universal app for Apple Silicon and Intel at `build/0.2.0/Cuando vuelva la luz.app`. The app is signed locally for testing and has no Apple notarization.

## License

Cuando vuelva la luz is released under the [MIT License](LICENSE). Copyright © 2026 Reinier Hernández.

Third-party components retain their own licenses:

- [Godot Engine and dependency notices](Godot.txt)
- [Bebas Neue](art/fonts/bebas-neue-OFL.txt), [DM Mono](art/fonts/dm-mono-OFL.txt) and [Inter](art/fonts/inter-OFL.txt) — SIL Open Font License 1.1
