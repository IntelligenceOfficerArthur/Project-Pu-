extends Node
## Global signals. Systems emit here; the UI listens here.
## Keeps the simulation from knowing about specific UI nodes.

signal game_started(seed_value: int)
signal game_loaded()
signal phase_changed(old_phase: int, new_phase: int)
## The clock moved forward (emitted at most once per frame).
signal time_advanced(tick: int)
signal day_started(date: GameDate)
signal month_started(date: GameDate)
signal year_started(date: GameDate)
signal game_ended()
signal speed_changed(speed: int, paused: bool)
## The developer view (F12) was switched on or off.
signal debug_reveal_changed(on: bool)
## An intelligence report arrived.
signal report_received(report: Dictionary)
## The list of opportunities changed (new, expired, accepted, declined).
signal opportunities_changed()
## Case files opened, changed or closed.
signal threads_changed()
## Money, man-hours or red tape changed.
signal resources_changed()
## The government set a new agenda.
signal agenda_set(agenda: Dictionary)
## The government reviewed the service.
signal review_completed(review: Dictionary)
## The Director was dismissed: the run is over.
signal dismissed(reason: String)
## The chief was dismissed; the player must appoint a new one.
signal chief_needed(reason: String)
## Public news: a coup, an arrest, a leak.
signal news(report: Dictionary)
