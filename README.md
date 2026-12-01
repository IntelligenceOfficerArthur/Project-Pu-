# PUČ

A Cold War intelligence-service sandbox. You are the chief of your country's intelligence
service in a fictional world, from January 1978 to a fixed end date: run agents across the
globe, judge reports that may be false, launch covert operations, hunt moles and keep your
government's trust. Turn-based (one week per turn), with real-time crises.

Built with **Godot 4.6** (GDScript).

## Documents
- [Game design document](docs/game-design-document.md)
- [Characters: attributes, traits and factions](docs/characters-traits-factions.md)
- [Research: how coups work](docs/coup-research.md) (for the secondary coup system)
- [Research: failed coups and their aftermath](docs/failed-coups-and-aftermath.md)
- [Archived: the earlier coup-focused design](docs/archive/coup-game-design-v0.3.md)

## Running the game
1. Install [Godot 4.6](https://godotengine.org/download) (standard version, not .NET).
2. In the Godot project manager choose **Import** and select `project.godot` in this folder.
3. Press **F5** (Run Project).

## Running the tests
From this folder:

```bash
godot --headless --import
```

```bash
godot --headless --script res://tests/run_tests.gd
```

The first command is needed once after cloning (it builds Godot's class cache). The
second prints `PASS`/`FAIL` per test and exits with code 1 if anything fails. Use the
name of your Godot executable instead of `godot` if it differs.

To add tests, create `tests/unit/test_<something>.gd` that extends
`"res://tests/test_case.gd"` and define methods starting with `test_`.

## Project structure
```
core/            Simulation and game logic. No UI code here.
  autoload/      Global singletons: EventBus, Data, GameState, PhaseManager
  util/          GameRandom (seeded RNG), GameDate
  session/       GameSession: all state of one run, saveable
  phases/        Phase definitions; later one folder per phase
  data/          DataRegistry: loads JSON content
  world/ characters/ military/ plot/ generation/ events/   (filled from milestone M1)
data/            Game content as JSON (traits, regime types, blocs...)
ui/              Screens and widgets
scenes/          Scene files (.tscn)
tests/           Test runner and unit tests
docs/            Design and research documents
```

## Tools
- `python3 tools/generate_content_docs.py` regenerates `docs/characters-traits-factions.md`
  from `data/`. Run it after editing traits, attributes or factions.

## Rules of the codebase
- **Simulation is separate from presentation.** `core/` must not depend on `ui/`. The UI
  reads state and sends commands; systems announce changes through `EventBus`.
- **All randomness goes through `GameSession.rng`** (a `GameRandom`), never the global
  `randi()`/`randf()`/`Array.shuffle()`. Same seed + same commands = same run.
- **Content lives in `data/*.json`**, not in code. When exporting the game, add `*.json`
  to the export resource filter.
- Large integers (seeds, RNG state) are saved as strings, because JSON numbers lose precision.
