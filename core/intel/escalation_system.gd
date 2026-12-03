class_name EscalationSystem
extends RefCounted
## THE ESCALATION LADDER between the great powers (GDD section 26).
##
## Each great power stands on a rung, 0..6 (LADDER). What it really does (REAL)
## and what it lets the world see (SHOWN) differ: a power bluffs to frighten its
## rival, or hides how far it has gone. Each month it moves a rung at most,
## towards what the rival shows and what the times demand, held back by the
## TABOO: the highest rung either side has ever crossed. Going past it is rare;
## once crossed, it is the new normal.
## The service reads the truth through its stations, sources and sections in the
## power; without them we know only what is shown. A dangle in place feeds us
## what they want. When a power suddenly shows more, the government asks the
## service: is it a bluff, is it real, or are they hiding more?

signal escalation_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const LADDER := ["At peace", "Watchful", "Rattling sabres", "Mobilising", "Forces forward", "Weapons readied", "On the brink"]
const TOP := 6
const MOVE_CHANCE := 0.5
const TABOO_BREAK := 0.1
const TABOO_BREAK_CRISIS := 0.3      ## in times of tension the old limits give way
const TABOO_FADE := 0.04
const BLUFFS := [-1, 0, 1, 2]
const BLUFF_WEIGHTS := [0.2, 0.6, 0.15, 0.05]
const BLUFF_CHANGE := 0.15           ## a month: a posture is kept for a while
const TENSION_PUSH := 3.0
const RIVAL_PULL := 0.7
const DANGLE_LIE := 2
const FOUND_TRUST := 4
const FOUND_NEED := 5.0
const ASK_LEVEL := 3
const ASK_COOLDOWN_DAYS := 180
const DANGER_LEVEL := 4
const ANSWER_DAYS := 14
const TRUST_RIGHT := 5
const NEED_RIGHT := 3.0
const TRUST_WRONG := -4
const TRUST_FALSE_ALARM := -6
const STABILITY_FALSE_ALARM := -2
const TRUST_SILENT := -2
const NEED_DANGER := 3.0
const ANSWERS := ["bluff", "real", "hiding"]
const DEADLINE_EVENT := "assessment_deadline"

var sim: Simulation
var data: DataRegistry
var stations: StationSystem = null
var sections: SectionSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data
	sim.register_handler(DEADLINE_EVENT, _on_deadline)


func _service() -> ServiceState:
	return sim.session.service


func powers() -> Array:
	var result: Array = []
	for c: Country in sim.session.world.countries.values():
		if c.is_superpower:
			result.append(c.id)
	result.sort()
	return result


func rival_of(country_id: String) -> String:
	for id in powers():
		if id != country_id:
			return id
	return ""


func state_of(country_id: String) -> Dictionary:
	var esc := _service().escalation
	if not esc.has(country_id):
		esc[country_id] = {"real": 1, "shown": 1, "estimate": 1.0, "taboo": 3, "found": -1, "asked": -999999}
	return esc[country_id]


# --- The powers move -------------------------------------------------------------------

func on_month(_sim: Simulation) -> void:
	var rng := sim.session.rng
	var tension := 1.0 if sim.session.story != null and sim.session.story.tension_until > sim.session.tick else 0.0
	var before := {}
	for id in powers():
		before[id] = int(state_of(id)["shown"])
	for id in powers():
		var s := state_of(id)
		var rival_shown := int(before.get(rival_of(id), 1))
		var target := clampi(roundi(RIVAL_PULL * rival_shown + TENSION_PUSH * tension + rng.rand_float_range(-1.0, 1.2)), 0, TOP)
		var real := int(s["real"])
		if target != real and rng.chance(MOVE_CHANCE):
			var step := 1 if target > real else -1
			if step > 0 and real + 1 > int(s["taboo"]) and not rng.chance(TABOO_BREAK_CRISIS if tension > 0.0 else TABOO_BREAK):
				step = 0   # the taboo holds
			real = clampi(real + step, 0, TOP)
		s["real"] = real
		_shared_taboo(real)
		if real < int(s["taboo"]) - 1 and rng.chance(TABOO_FADE):
			s["taboo"] = maxi(int(s["taboo"]) - 1, 2)
		if rng.chance(BLUFF_CHANGE):
			s["bluff"] = int(rng.weighted_pick(BLUFFS, BLUFF_WEIGHTS))
		s["shown"] = clampi(real + int(s.get("bluff", 0)), 0, TOP)
	for id in powers():
		_read(id)
		_maybe_ask(id, int(before[id]))
	if _danger():
		_service().need = minf(_service().need + NEED_DANGER, 100.0)
	escalation_changed.emit()


## Crossing a rung moves the taboo for both sides.
func _shared_taboo(real: int) -> void:
	for id in powers():
		var s := state_of(id)
		if real > int(s["taboo"]):
			s["taboo"] = real


func _danger() -> bool:
	for id in powers():
		if id != sim.session.world.home_country_id and int(state_of(id)["shown"]) >= DANGER_LEVEL:
			return true
	return false


# --- What we read ----------------------------------------------------------------------

## How much of the truth reaches us from this power, 0..1, and whether a dangle
## is feeding us.
func insight(country_id: String) -> Dictionary:
	if country_id == sim.session.world.home_country_id:
		return {"quality": 1.0, "lied": false}
	var q := 0.0
	var lied := false
	if stations != null:
		var st := stations.station_in(country_id)
		if not st.is_empty():
			q += 0.2 + float(st["network"]) / 250.0
	if sections != null:
		for sec in sections.sections_in(country_id):
			if not sections.travelling(sec):
				q += 0.2
	for src in _service().active_sources():
		if src["country_id"] == country_id and src["rank"] != "contact":
			if src.get("dangle", false):
				lied = true
			else:
				q += 0.35 if src["rank"] == "agent" else 0.2
	if q > 0.0:
		q += sim.session.mod("escalation_insight", 0.0)
	return {"quality": clampf(q, 0.0, 0.95), "lied": lied}


func _read(country_id: String) -> void:
	var s := state_of(country_id)
	var ins := insight(country_id)
	var truth := float(s["real"])
	if ins["lied"]:
		truth = float(clampi(int(s["shown"]) + DANGLE_LIE, 0, TOP)) if int(s["real"]) <= int(s["shown"]) else float(s["shown"])
	var q: float = ins["quality"]
	if ins["lied"]:
		q = maxf(q, 0.5)
	s["estimate"] = lerpf(float(s["shown"]), truth, q)
	# Hidden escalation found: the real thing above what they show, and we see it.
	if int(s["real"]) > int(s["shown"]) and not ins["lied"] and roundi(float(s["estimate"])) >= int(s["real"]) and int(s["found"]) < int(s["real"]):
		s["found"] = int(s["real"])
		_service().trust = clampi(_service().trust + FOUND_TRUST, 0, 100)
		_service().need = minf(_service().need + FOUND_NEED, 100.0)
		var c := sim.session.world.get_country(country_id)
		var report := sim.session.knowledge.add_report(sim.session.tick, "", "%s: more than it shows" % c.name,
				"Our people report that %s is secretly %s, while it shows the world only \"%s\". The government is grateful for the warning." % [
				c.name, LADDER[int(s["real"])].to_lower(), LADDER[int(s["shown"])].to_lower()], {"kind": "intel", "stamp": "HIDDEN"})
		report_received.emit(report)


# --- The government asks -----------------------------------------------------------

func _maybe_ask(country_id: String, shown_before: int) -> void:
	if country_id == sim.session.world.home_country_id or not _service().assessment.is_empty():
		return
	var s := state_of(country_id)
	var shown := int(s["shown"])
	if shown < ASK_LEVEL or shown <= shown_before:
		return
	if int(s["asked"]) > sim.session.tick - ASK_COOLDOWN_DAYS * GameSession.HOURS_PER_DAY:
		return
	s["asked"] = sim.session.tick
	var c := sim.session.world.get_country(country_id)
	var report := sim.session.knowledge.add_report(sim.session.tick, "", "The government asks: %s" % c.name,
			"%s now shows the world that it is \"%s\". The government wants the service's assessment within two weeks: is it a bluff, is it real, or are they hiding more?" % [
			c.name, LADDER[shown].to_lower()], {"kind": "order", "stamp": "URGENT"})
	report["assessment"] = country_id
	_service().assessment = {"country_id": country_id, "shown": shown, "real": int(s["real"]), "report_id": report["id"],
			"deadline": sim.session.tick + ANSWER_DAYS * GameSession.HOURS_PER_DAY}
	sim.schedule_in(ANSWER_DAYS * GameSession.HOURS_PER_DAY, DEADLINE_EVENT, {"country_id": country_id, "asked": sim.session.tick})
	report_received.emit(report)


func pending() -> Dictionary:
	return _service().assessment


## The service's answer. Right: trust and need; wrong: the opposite, and a false
## alarm mobilises the country for nothing.
func answer(how: String) -> Dictionary:
	var a := pending()
	if a.is_empty() or not how in ANSWERS:
		return {}
	var real := int(a["real"])
	var shown := int(a["shown"])
	var truth := "real" if real == shown else ("bluff" if real < shown else "hiding")
	var c := sim.session.world.get_country(str(a["country_id"]))
	var lines: Array[String] = []
	if how == truth:
		_service().trust = clampi(_service().trust + TRUST_RIGHT, 0, 100)
		_service().need = minf(_service().need + NEED_RIGHT, 100.0)
		lines.append("Events bore the service out. The government's confidence in it has grown.")
	elif how == "real" and truth == "bluff":
		_service().trust = clampi(_service().trust + TRUST_FALSE_ALARM, 0, 100)
		var home := sim.session.world.home_country()
		home.stability = clampi(home.stability + STABILITY_FALSE_ALARM, 0, 100)
		lines.append("On the service's word the country made ready for the worst, and %s was bluffing. The government looks foolish, and blames the service." % c.name)
	else:
		_service().trust = clampi(_service().trust + TRUST_WRONG, 0, 100)
		lines.append("The service was wrong about %s: it was %s." % [c.name, {"real": "exactly what it seemed", "bluff": "a bluff", "hiding": "hiding more than it showed"}[truth]])
	_service().assessment = {}
	var report := sim.session.knowledge.add_report(sim.session.tick, "", "Our assessment of %s" % c.name,
			"The service told the government: %s.\n%s" % [answer_words(how), "\n".join(lines)], {"kind": "order", "stamp": "ASSESSED"})
	report_received.emit(report)
	resources_changed.emit()
	escalation_changed.emit()
	return report


func _on_deadline(event: Dictionary) -> void:
	var a := pending()
	if a.is_empty() or str(a["country_id"]) != str(event["data"]["country_id"]):
		return
	_service().assessment = {}
	_service().trust = clampi(_service().trust + TRUST_SILENT, 0, 100)
	var c := sim.session.world.get_country(str(event["data"]["country_id"]))
	var report := sim.session.knowledge.add_report(sim.session.tick, "", "No assessment of %s" % c.name,
			"The government asked the service about %s and heard nothing. It has drawn its own conclusions, about the service too." % c.name,
			{"kind": "order", "stamp": "TOO LATE"})
	report_received.emit(report)
	resources_changed.emit()
	escalation_changed.emit()


# --- Words ----------------------------------------------------------------------------

static func answer_words(how: String) -> String:
	return {"bluff": "it is a bluff", "real": "it is real", "hiding": "they are hiding more"}.get(how, how)


func estimate_words(country_id: String) -> String:
	var s := state_of(country_id)
	var ins := insight(country_id)
	var q: float = ins["quality"]
	var level := clampi(roundi(float(s["estimate"])), 0, TOP)
	if q < 0.15:
		return "We know only what they show."
	var sure := "we are fairly sure" if q >= 0.6 else ("we believe" if q >= 0.3 else "we suspect")
	return "In truth, %s: \"%s\"." % [sure, LADDER[level].to_lower()]


func text() -> String:
	var lines: Array[String] = []
	for id in powers():
		var c := sim.session.world.get_country(id)
		var s := state_of(id)
		lines.append("[b]%s[/b]%s. Shows: \"%s\". %s" % [c.name, " (ourselves)" if id == sim.session.world.home_country_id else "",
				LADDER[int(s["shown"])], estimate_words(id) if id != sim.session.world.home_country_id else ""])
	# What the world believes: the highest rung either side has crossed or shown.
	var taboo := 0
	for id in powers():
		taboo = maxi(taboo, maxi(int(state_of(id)["taboo"]), int(state_of(id)["shown"])))
	lines.append("Neither side has been seen to go past \"%s\"." % LADDER[taboo].to_lower())
	var a := pending()
	if not a.is_empty():
		var c := sim.session.world.get_country(str(a["country_id"]))
		lines.append("[b]The government awaits our assessment of %s[/b] by %s." % [c.name, sim.session.date_at(int(a["deadline"])).format_long()])
	return "\n".join(lines)
