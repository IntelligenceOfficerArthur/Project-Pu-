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

# --- The intelligence community (GDD section 29) --------------------------------
## Where the service came from (data/agency_origins.json).
var origin: String = ""
## One to three branches, each a separate agency with its own form, duties and
## tradecraft: [{name, form, duties: Array[String], tradecraft: float}].
## Duties: home, foreign, military, signals; each duty belongs to one branch.
var branches: Array[Dictionary] = []
## Capability id -> level 0..MAX_CAPABILITY (data/capabilities.json).
var capabilities: Dictionary = {}
## Programmes under way: [{kind: capability|training|hiring, target, branch, done, cost}].
var programmes: Array[Dictionary] = []
## Capability id -> tick by which it must be renewed, or it loses a level.
var renewals: Dictionary = {}
## Man-hours cut by the government (downsizing), kept until rebuilt by hiring.
var cut_hours: int = 0
## Hiring campaigns add officers (man-hours) per branch index.
var hired_hours: int = 0
## The government's demand for cuts, while it waits for an answer: {since}.
var downsizing: Dictionary = {}
var last_downsizing: int = -1000000
var reforms: int = 0
var restructured: int = -1000000

const MAX_CAPABILITY := 3
const DUTIES := ["home", "foreign", "military", "signals"]
const DUTY_NAMES := {"home": "security at home", "foreign": "intelligence abroad", "military": "military intelligence", "signals": "signals"}


func capability(id: String) -> int:
	return int(capabilities.get(id, 0))


## The branch that holds a duty (index), or 0.
func branch_for(duty: String) -> int:
	for i in branches.size():
		if (branches[i]["duties"] as Array).has(duty):
			return i
	return 0


func tradecraft_for(duty: String) -> float:
	if branches.is_empty():
		return 50.0
	return float(branches[branch_for(duty)]["tradecraft"])


## A scandal lands on one branch; the more branches, the less it sinks the whole.
func scandal_factor() -> float:
	return [1.0, 1.0, 0.8, 0.65][clampi(branches.size(), 0, 3)]


## The Director's five attributes (0..100, 50 is ordinary) each touch several
## mechanics a little. -1..1 below is how far from ordinary.
const DIRECTOR_ATTRIBUTES := ["standing", "staying_power", "ingenuity", "flair", "judgement"]


func _director_mods(chief: Character) -> void:
	var x := func(id: String) -> float: return (chief.get_attribute(id, 50) - 50) / 50.0
	var standing: float = x.call("standing")
	_add("praise_mult", 0.25 * standing)
	_add("silence_cost_mult", -0.15 * standing)
	_add("source_mult", 0.1 * standing)
	_add("blame_mult", -0.25 * float(x.call("staying_power")))
	var ingenuity: float = x.call("ingenuity")
	_add("budget_mult", 0.1 * ingenuity)
	_add("programme_mult", -0.2 * ingenuity)
	if ingenuity > 0.0:
		_add("illicit_income", 15.0 * ingenuity)
	var flair: float = x.call("flair")
	_add("op_risk_mult", -0.12 * flair)
	_add("op_readiness_mult", 0.1 * flair)
	_add("ci_speed_mult", 0.15 * flair)
	var judgement: float = x.call("judgement")
	_add("foreign_cost_mult", -0.08 * judgement)
	_add("home_cost_mult", -0.08 * judgement)
	_add("noise_mult", -0.1 * judgement)
	_add("man_hours", 6.0 * judgement)


func level(directorate_id: String) -> int:
	return int(levels.get(directorate_id, START_LEVEL))


## Recomputes the effects. A directorate at the starting level is "normal";
## each level above or below changes its effects (data: per_level).
## chief: the Director; his own skills shape the whole agency.
func recompute(data: DataRegistry, chief: Character = null) -> void:
	mods.clear()
	if chief != null and chief.has_attribute("standing"):
		_director_mods(chief)
	elif chief != null and chief.has_attribute("analysis"):
		_add("noise_mult", -(chief.get_attribute("analysis") - 50) / 250.0)
		_add("home_risk_mult", -(chief.get_attribute("tradecraft") - 50) / 300.0)
		_add("foreign_risk_mult", -(chief.get_attribute("tradecraft") - 50) / 300.0)
		_add("man_hours", (chief.get_attribute("management") - 50) / 5.0)
	for d in data.get_all("directorates"):
		var steps := level(str(d["id"])) - START_LEVEL
		for key in d.get("per_level", {}):
			_add(key, float(d["per_level"][key]) * steps)
	_community_mods(data)
	var bg := data.get_entry("chief_backgrounds", chief_background)
	for key in bg.get("effects", {}):
		if key in ["money", "trust"]:
			continue   # applied once, when the chief takes office
		_add(key, float(bg["effects"][key]))


## Origin, branch forms and tradecraft, capabilities, and overheads.
func _community_mods(data: DataRegistry) -> void:
	var o := data.get_entry("agency_origins", origin)
	for key in o.get("mods", {}):
		_add(key, float(o["mods"][key]))
	for b: Dictionary in branches:
		var form := data.get_entry("agency_forms", str(b["form"]))
		var duties: Array = b["duties"]
		for scope in ["any"] + DUTIES:
			if scope != "any" and not duties.has(scope):
				continue
			var part: Dictionary = form.get(scope, {})
			for key in part:
				_add(key, float(part[key]))
		_add("budget_mult", float(form.get("budget_mult", 0.0)) / maxf(branches.size(), 1.0))
		var craft := (float(b["tradecraft"]) - 50.0) / 300.0
		if duties.has("home"):
			_add("home_risk_mult", -craft)
		if duties.has("foreign"):
			_add("foreign_risk_mult", -craft)
			_add("op_risk_mult", -craft * 0.5)
		if duties.has("military"):
			_add("escalation_insight", craft * 0.5)
		if duties.has("signals"):
			_add("confirm_bonus", craft * 0.1)
	# Each extra branch: its own legal mandate (a warrant), its own overheads,
	# and one more door for foreign services to knock on.
	var extra := maxi(branches.size() - 1, 0)
	_add("red_tape", extra)
	_add("man_hours", -4 * extra + hired_hours - cut_hours)
	_add("recruit_mult", 0.05 * extra)
	for c in data.get_all("capabilities"):
		var lvl := capability(str(c["id"]))
		for key in c.get("per_level", {}):
			_add(key, float(c["per_level"][key]) * lvl)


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
		"origin": origin, "branches": branches.duplicate(true), "capabilities": capabilities.duplicate(),
		"programmes": programmes.duplicate(true), "renewals": renewals.duplicate(), "cut_hours": cut_hours,
		"hired_hours": hired_hours, "downsizing": downsizing.duplicate(), "last_downsizing": last_downsizing, "reforms": reforms, "restructured": restructured,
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
	origin = str(d.get("origin", ""))
	branches.clear()
	for b in d.get("branches", []):
		var duties: Array[String] = []
		for x in b.get("duties", []):
			duties.append(str(x))
		branches.append({"name": str(b.get("name", "")), "form": str(b.get("form", "independent")),
				"duties": duties, "tradecraft": float(b.get("tradecraft", 50.0))})
	capabilities.clear()
	var caps: Dictionary = d.get("capabilities", {})
	for key in caps:
		capabilities[str(key)] = int(caps[key])
	programmes.clear()
	for p in d.get("programmes", []):
		var entry: Dictionary = p.duplicate()
		entry["done"] = int(entry.get("done", 0))
		entry["branch"] = int(entry.get("branch", 0))
		entry["cost"] = int(entry.get("cost", 0))
		programmes.append(entry)
	renewals.clear()
	var r: Dictionary = d.get("renewals", {})
	for key in r:
		renewals[str(key)] = int(r[key])
	cut_hours = int(d.get("cut_hours", 0))
	hired_hours = int(d.get("hired_hours", 0))
	downsizing = {}
	var ds: Dictionary = d.get("downsizing", {})
	if not ds.is_empty():
		downsizing = {"since": int(ds.get("since", 0))}
	last_downsizing = int(d.get("last_downsizing", -1000000))
	reforms = int(d.get("reforms", 0))
	restructured = int(d.get("restructured", -1000000))
