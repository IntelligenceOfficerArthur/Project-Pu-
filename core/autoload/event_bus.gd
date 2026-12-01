extends Node
## Global signals. Systems emit here; the UI listens here.
## Keeps the simulation from knowing about specific UI nodes.

signal game_started(seed_value: int)
signal game_loaded()
signal phase_changed(old_phase: int, new_phase: int)
signal turn_advanced(turn: int, date: GameDate)
