class_name ServiceState
extends RefCounted
## The player's service: its currencies, the government's trust, the current
## agenda and past reviews. Saved with the session. See GDD section 2.4.
##
## Currencies:
## - money: funds for sources, bribes and equipment (in thousands);
## - man-hours: officers' time per week. Not stored: the capacity comes from the
##   size of the Intelligence Officers group, and running leads tie it up;
## - red tape: authorisations and political goodwill, spent on intrusive leads.
## Trust is not spent: it decides the next budget and whether you keep the job.

const START_MONEY := 80
const START_RED_TAPE := 3
const START_TRUST := 50
## Weekly man-hours each officer can give to field work.
const HOURS_PER_OFFICER := 6

var money: int = START_MONEY
var red_tape: int = START_RED_TAPE
var trust: int = START_TRUST
## The current agenda (see AgendaSystem):
## {"started": tick, "review": tick, "priorities": [ids], "objectives": [ ... ]}
var agenda: Dictionary = {}
## Past reviews, oldest first.
var reviews: Array[Dictionary] = []
## Why the run ended early ("" while the Director is in office).
var end_reason: String = ""


## Weekly man-hours: the home Intelligence Officers group, commander included.
static func man_hours_capacity(world: World) -> int:
	for g: Group in world.groups_in(world.home_country_id):
		if g.type_id == "intelligence_officers":
			return g.size() * HOURS_PER_OFFICER
	return 0


func to_dict() -> Dictionary:
	return {
		"money": money, "red_tape": red_tape, "trust": trust,
		"agenda": agenda.duplicate(true), "reviews": reviews.duplicate(true),
		"end_reason": end_reason,
	}


func load_dict(data: Dictionary) -> void:
	money = int(data.get("money", START_MONEY))
	red_tape = int(data.get("red_tape", START_RED_TAPE))
	trust = int(data.get("trust", START_TRUST))
	agenda = _ints(data.get("agenda", {}), ["started", "review", "review_event"])
	var objectives: Array = []
	for o in agenda.get("objectives", []):
		objectives.append(_ints(o, ["id", "count"]))
	if agenda.has("objectives"):
		agenda["objectives"] = objectives
	reviews.clear()
	for r in data.get("reviews", []):
		reviews.append(_ints(r, ["tick", "met", "missed", "trust_change", "trust", "money", "red_tape"]))
	end_reason = str(data.get("end_reason", ""))


## JSON turns integers into floats; convert the given keys back.
static func _ints(d: Dictionary, keys: Array) -> Dictionary:
	var result := d.duplicate(true)
	for key in keys:
		if result.has(key):
			result[key] = int(result[key])
	return result
