class_name Agency
extends RefCounted
## The player's intelligence agency: the player plays the agency, not one man.
## Its name, its directorates (data/directorates.json, levels 0..MAX_LEVEL) and
## its chiefs come and go. The current chief's background
## (data/chief_backgrounds.json) shapes how it works. Saved with the session.

const MAX_LEVEL := 4
const START_LEVEL := 1
## Points to spend on directorates when the agency is founded.
const FOUNDING_POINTS := 3
## After this many chiefs dismissed, the government dissolves the agency.
const MAX_DISMISSALS := 3

var name: String = "State Intelligence Service"
var levels: Dictionary = {}          ## directorate id -> level
var chief_background: String = ""
## Past and present chiefs: [{character_id, name, background, from, to (tick or -1), reason}]
var chiefs: Array[Dictionary] = []
var dismissals: int = 0
## Candidates offered for the chief's post while one must be chosen (character ids).
var candidates: Array[String] = []
## Candidate id -> background id.
var candidate_backgrounds: Dictionary = {}
## The deputy offered as successor after a fall (tainted), or "".
var tainted_deputy: String = ""
## Combined effects of the directorates and the chief (see recompute).
var mods: Dictionary = {}


func level(directorate_id: String) -> int:
	return int(levels.get(directorate_id, START_LEVEL))


## Recomputes the effects. A directorate at the starting level is "normal";
## each level above or below changes its effects (data: per_level).
## chief: the Director; his own skills shape the whole agency.
func recompute(data: DataRegistry, chief: Character = null) -> void:
	mods.clear()
	if chief != null and chief.has_attribute("analysis"):
		_add("noise_mult", -(chief.get_attribute("analysis") - 50) / 250.0)
		_add("home_risk_mult", -(chief.get_attribute("tradecraft") - 50) / 300.0)
		_add("foreign_risk_mult", -(chief.get_attribute("tradecraft") - 50) / 300.0)
		_add("man_hours", (chief.get_attribute("management") - 50) / 5.0)
	for d in data.get_all("directorates"):
		var steps := level(str(d["id"])) - START_LEVEL
		for key in d.get("per_level", {}):
			_add(key, float(d["per_level"][key]) * steps)
	var bg := data.get_entry("chief_backgrounds", chief_background)
	for key in bg.get("effects", {}):
		if key in ["money", "trust"]:
			continue   # applied once, when the chief takes office
		_add(key, float(bg["effects"][key]))


## Multipliers are stored as factors (1 + sum of changes); the rest as sums.
func _add(key: String, value: float) -> void:
	if key.ends_with("_mult"):
		mods[key] = float(mods.get(key, 1.0)) + value
	else:
		mods[key] = float(mods.get(key, 0.0)) + value


func current_chief() -> Dictionary:
	for c in chiefs:
		if int(c["to"]) < 0:
			return c
	return {}


func to_dict() -> Dictionary:
	return {
		"name": name, "levels": levels.duplicate(), "chief_background": chief_background,
		"chiefs": chiefs.duplicate(true), "dismissals": dismissals, "candidates": candidates.duplicate(), "candidate_backgrounds": candidate_backgrounds.duplicate(),
		"mods": mods.duplicate(), "tainted_deputy": tainted_deputy,
	}


func load_dict(d: Dictionary) -> void:
	name = str(d.get("name", name))
	levels.clear()
	var l: Dictionary = d.get("levels", {})
	for key in l:
		levels[str(key)] = int(l[key])
	chief_background = str(d.get("chief_background", ""))
	chiefs.clear()
	for c in d.get("chiefs", []):
		var entry: Dictionary = c.duplicate()
		entry["from"] = int(entry.get("from", 0))
		entry["to"] = int(entry.get("to", -1))
		chiefs.append(entry)
	dismissals = int(d.get("dismissals", 0))
	candidates.clear()
	for id in d.get("candidates", []):
		candidates.append(str(id))
	candidate_backgrounds.clear()
	var cb: Dictionary = d.get("candidate_backgrounds", {})
	for key in cb:
		candidate_backgrounds[str(key)] = str(cb[key])
	tainted_deputy = str(d.get("tainted_deputy", ""))
	mods.clear()
	var m: Dictionary = d.get("mods", {})
	for key in m:
		mods[str(key)] = float(m[key])
