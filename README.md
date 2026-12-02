# PUČ

A Cold War intelligence-service sandbox. You are the chief of your country's intelligence
service in a fictional world, from January 1978 to a fixed end date: run agents across the
globe, judge reports that may be false, launch covert operations, hunt moles and keep your
government's trust. Real time with pause, with zoomed-in crises.

Built with **Godot 4.6** (GDScript).

## Documents
- [Game design document](docs/game-design-document.md)
- [Characters: attributes, traits and factions](docs/characters-traits-factions.md)
- [Tools for making the world map](docs/world-map-tools.md)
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
godot --headless res://tests/run_tests.tscn
```

The first command is needed once after cloning (it builds Godot's class cache). The
second prints `PASS`/`FAIL` per test and exits with code 1 if anything fails. Use the
name of your Godot executable instead of `godot` if it differs.

The map converter has its own test (needs numpy and Pillow):

```bash
python3 tests/tools/test_import_azgaar.py
```

To add tests, create `tests/unit/test_<something>.gd` that extends
`"res://tests/test_case.gd"` and define methods starting with `test_`.

## Project structure
```
core/            Simulation and game logic. No UI code here.
  autoload/      Global singletons: EventBus, Data, GameState (session + real-time clock), PhaseManager
  engine/        Simulation (hour-step loop, systems, event handlers), Scheduler (future events)
  util/          GameRandom (seeded RNG), GameDate
  session/       GameSession: all state of one run, saveable
  phases/        Game modes: CAMPAIGN, CRISIS, GAME_OVER
  data/          DataRegistry: loads JSON content
  world/         World, Country
  characters/    Character
  generation/    Name, character and world generators
data/            Game content as JSON (traits, regime types, blocs...)
ui/              Screens and widgets
scenes/          Scene files (.tscn)
tests/           Test runner and unit tests
docs/            Design and research documents
```

## Tools
- `python3 tools/generate_placeholder_map.py [seed]` regenerates the placeholder world map in
  `assets/map/` (needs numpy and Pillow). Not needed once the real map exists.
- `python3 tools/import_azgaar.py export.json [--world world.json]` turns a map made in
  Azgaar's Fantasy Map Generator into the game's map (needs numpy and Pillow). See
  [the map tools](docs/world-map-tools.md).
- `python3 tools/generate_content_docs.py` regenerates `docs/characters-traits-factions.md`
  from `data/`. Run it after editing traits, attributes or factions.

## Controls
- **New Game:** four governments offer you the post of Director; read each dossier (strengths
  and weaknesses) and accept one.
- **Space**: pause / resume. **1–4**: speed (1, 4, 12 or 48 in-game hours per second).
- **World map** (opens when a game starts): drag to pan, mouse wheel to zoom, click a country.
  Map modes: Political, Blocs, Stability, Peoples (repressed minorities hatched). **Desk** opens the debug desk. The top bar shows funds,
  man-hours, warrants (left/granted this month, for intrusive work at home) and government
  trust; red notes pinned to the map mark recent events (click to open); clicking a country
  shows icons for its government, military, security, companies and people; the panel on the right shows case files waiting
  for a decision and the latest news. **Directive** opens the government's agenda as a
  dossier (it also opens by itself when a new directive or a review arrives).
- **Desk:** countries and their people, proposals (Approve/Reject), reports; every file opens
  as a typed document. **Directive** shows the government's agenda. **Map** goes back.
- **Case files** (desk, middle column): events open cases that need a decision (marked
  DECIDE); the choices appear as buttons under the file. Leads about the same suspect are
  kept together in "File: <name>".
- **Orders:** under a personal file, buttons to Arrest, Turn or Warn the leader appear when the
  service has grounds; under a report with a sign, Re-examine the source.
- **Archives** (desk): the world's chronicle, Peoples of the world, and Who's who, from 500
  years of generated history. Country briefs have each nation's own history and peoples.
- **F12** (debug builds only): developer view with the hidden truth and the Plots document.

## Rules of the codebase
- **Simulation is separate from presentation.** `core/` must not depend on `ui/`. The UI
  reads state and sends commands; systems announce changes through `EventBus`.
- **All randomness goes through `GameSession.rng`** (a `GameRandom`), never the global
  `randi()`/`randf()`/`Array.shuffle()`. Same seed + same commands = same run.
- **Content lives in `data/*.json`**, not in code. When exporting the game, add `*.json`
  to the export resource filter.
- Large integers (seeds, RNG state) are saved as strings, because JSON numbers lose precision.
