class_name HoldSystem
extends RefCounted
## HOLD OVER PEOPLE (GDD section 32): how far a person does what we ask, 0..100.
##
## Hold is never bought outright. It is built from what the service already has
## around a person, and recomputed whenever it is asked for:
##   - the person is our contact (10), source (45) or agent (70);
##   - our sources who share their circle and country (8 each, up to 16);
##   - secrets we hold on them (12 each, up to 24; one we extorted with, 20);
##   - a RETAINER: money every month (15 while it is paid);
##   - PRESSURE: leaning on them with a secret (30, fading by 4 a month);
##   - the Director's personal contact with them (25).
## Others hold people too. A person secretly working for a foreign service is
## held 60 by that service, and our hold can never pass what is left (40).
##
## With enough hold we can NUDGE a person into an action (data/nudges.json).
## Each nudge needs a minimum hold and influence, costs money, works better the
## more influence the person has (x 0.5 + influence/100), and risks EXPOSURE:
## risk x (1.3 - hold/100), higher abroad where the host service is strong.
## Exposed, the hold is burned for a year, the person turns resentful, and it
## costs the service: a scandal at home, a diplomatic row abroad.

signal holds_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const FROM_RANK := {"contact": 10.0, "source": 45.0, "agent": 70.0}
const CIRCLE_SOURCE := 8.0
const CIRCLE_MAX := 16.0
const SECRET := 12.0
const SECRET_MAX := 24.0
const EXTORTED := 20.0
const RETAINER := 15.0
const PRESSURE := 30.0
const PRESSURE_FADE := 4.0
const PERSONAL_CONTACT := 25.0
const FOREIGN_HOLD := 60.0
const NUDGE_COOLDOWN_DAYS := 90
const BURNED_DAYS := 365
const LEAN_GRIEVANCE := 20.0
const EXPOSED_GRIEVANCE := 30.0

var sim: Simulation
var data: DataRegistry
## Set by GameState (optional): who acts in the world.
var actors: ActorSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func _service() -> ServiceState:
	return sim.session.service


func _entry(character_id: String) -> Dictionary:
	var holds := _service().holds
	if not holds.has(character_id):
		holds[character_id] = {}
	return holds[character_id]


# --- How much hold -----------------------------------------------------------------

## {"total": 0..100, "parts": {name: amount}, "foreign": 0..100, "foreign_country": id}
func breakdown(c: Character) -> Dictionary:
	var parts := {}
	var service := _service()
	var e: Dictionary = service.holds.get(c.id, {})
	var burned := int(e.get("burned_until", -1)) > sim.session.tick
	if not burned:
		for s in service.active_sources():
			if s["character_id"] == c.id:
				parts["our " + str(s["rank"])] = float(FROM_RANK.get(str(s["rank"]), 0.0))
		var circle := 0.0
		for s in service.active_sources():
			if s["character_id"] == c.id or s["country_id"] != c.country_id:
				continue
			var other := sim.session.world.get_character(str(s["character_id"]))
			if other != null and _shares_circle(c, other):
				circle += CIRCLE_SOURCE
		if circle > 0.0:
			parts["sources in his circle"] = minf(circle, CIRCLE_MAX)
		var secrets := 0.0
		var extorted := false
		for item in service.evidence.get(c.id, []):
			if item.get("extorted", false):
				extorted = true
			elif not item.get("used", false):
				secrets += SECRET
		if secrets > 0.0:
			parts["secrets we hold"] = minf(secrets, SECRET_MAX)
		if extorted:
			parts["paid us before"] = EXTORTED
		if bool(e.get("retainer", false)):
			parts["retainer"] = RETAINER
		if float(e.get("pressure", 0.0)) > 0.0:
			parts["pressure"] = float(e["pressure"])
		var pc := service.personal_contact
		if not pc.is_empty() and str(pc.get("character_id", "")) == c.id and bool(pc.get("established", false)):
			parts["the Director's friend"] = PERSONAL_CONTACT
	var total := 0.0
	for key in parts:
		total += float(parts[key])
	var foreign := FOREIGN_HOLD if c.secret_employer != "" else 0.0
	total = clampf(total, 0.0, 100.0 - foreign)
	return {"total": roundi(total), "parts": parts, "foreign": roundi(foreign), "foreign_country": c.secret_employer, "burned": burned}


func hold(c: Character) -> int:
	return int(breakdown(c)["total"]) if c != null else 0


func _shares_circle(a: Character, b: Character) -> bool:
	for f in a.faction_ids:
		if b.faction_ids.has(f):
			return true
	return false


# --- Building hold ---------------------------------------------------------------------

func retainer_cost(c: Character) -> int:
	return 10 + roundi(Influence.of(c, data, sim.session) / 4.0)


func retainer_blocker(c: Character) -> String:
	if c == null or c.status != "active":
		return "Not available."
	if c.id == sim.session.world.player_character_id:
		return "That is the Director."
	if bool(_entry(c.id).get("retainer", false)):
		return "Already on a retainer."
	if not _service().can_pay_covert(retainer_cost(c)):
		return "Not enough money."
	return ""


## Money every month (dark money first). Stops if a month cannot be paid.
func start_retainer(c: Character) -> bool:
	if retainer_blocker(c) != "":
		return false
	_service().pay_covert(retainer_cost(c))
	_entry(c.id)["retainer"] = true
	_changed()
	return true


func stop_retainer(c: Character) -> void:
	_entry(c.id).erase("retainer")
	_changed()


func lean_blocker(c: Character) -> String:
	if c == null or c.status != "active":
		return "Not available."
	var has_secret := false
	for item in _service().evidence.get(c.id, []):
		if not item.get("used", false):
			has_secret = true
	if not has_secret:
		return "We hold nothing on them to lean with."
	if float(_entry(c.id).get("pressure", 0.0)) > PRESSURE / 2.0:
		return "Already under pressure."
	return ""


## Lean on a person with what we hold: quick hold, lasting resentment.
func lean_on(c: Character) -> bool:
	if lean_blocker(c) != "":
		return false
	_entry(c.id)["pressure"] = PRESSURE
	if actors != null:
		sim.session.actors.grievance[c.id] = clampf(actors.grievance_of(c) + LEAN_GRIEVANCE, 0.0, 100.0)
	_changed()
	return true


func on_month(_sim: Simulation) -> void:
	var service := _service()
	for id in service.holds.keys():
		var e: Dictionary = service.holds[id]
		var c := sim.session.world.get_character(str(id))
		if c == null or c.status != "active":
			service.holds.erase(id)
			continue
		if float(e.get("pressure", 0.0)) > 0.0:
			e["pressure"] = maxf(float(e["pressure"]) - PRESSURE_FADE, 0.0)
			if float(e["pressure"]) <= 0.0:
				e.erase("pressure")
		if bool(e.get("retainer", false)):
			if not service.pay_covert(retainer_cost(c)):
				e.erase("retainer")
				_report(c, "Retainer lapsed: " + c.display_name(), "There was no money for %s this month. The arrangement is over." % c.display_name())
	_changed()


# --- Nudges ---------------------------------------------------------------------

func _abroad(c: Character) -> bool:
	return c.country_id != sim.session.world.home_country_id


func nudges_for(c: Character) -> Array:
	var result: Array = []
	if c == null:
		return result
	for n in data.get_all("nudges"):
		var where := str(n.get("where", "any"))
		if (where == "home" and _abroad(c)) or (where == "abroad" and not _abroad(c)):
			continue
		var roles: Variant = n.get("roles", "any")
		if roles is Array and not (roles as Array).has(c.role):
			continue
		result.append(n)
	return result


func nudge_cost(c: Character, n: Dictionary) -> int:
	return int(n.get("cost", 0)) + roundi(int(n.get("cost", 0)) * Influence.of(c, data, sim.session) / 100.0)


func nudge_blocker(c: Character, n: Dictionary) -> String:
	if c == null or c.status != "active":
		return "Not available."
	var h := hold(c)
	if h < int(n["min_hold"]):
		return "Needs a hold of %d (we have %d)." % [int(n["min_hold"]), h]
	if Influence.of(c, data, sim.session) < int(n.get("min_influence", 0)):
		return "Not influential enough (needs %d)." % int(n["min_influence"])
	if int(_entry(c.id).get("nudged", -999999)) + NUDGE_COOLDOWN_DAYS * GameSession.HOURS_PER_DAY > sim.session.tick:
		return "Asked too recently."
	if not _service().can_pay_covert(nudge_cost(c, n)):
		return "Not enough money."
	return ""


func exposure_chance(c: Character, n: Dictionary) -> float:
	var chance := float(n.get("risk", 0.1)) * (1.3 - hold(c) / 100.0)
	if _abroad(c):
		var country := sim.session.world.get_country(c.country_id)
		chance *= 0.6 + (country.counterintel_strength / 100.0 if country != null else 0.5)
	return clampf(chance, 0.01, 0.9)


## Returns {"ok": bool, "exposed": bool, "text": String}.
func nudge(c: Character, nudge_id: String) -> Dictionary:
	var n := data.get_entry("nudges", nudge_id)
	if n.is_empty() or nudge_blocker(c, n) != "":
		return {"ok": false, "exposed": false, "text": nudge_blocker(c, n) if not n.is_empty() else "Unknown."}
	var session := sim.session
	_service().pay_covert(nudge_cost(c, n))
	_entry(c.id)["nudged"] = session.tick
	var exposed := session.rng.chance(exposure_chance(c, n))
	var power := 0.5 + Influence.of(c, data, session) / 100.0
	var text := _apply(c, nudge_id, power)
	if exposed:
		text += " " + _expose(c, n)
	_report(c, "%s: %s" % [n["name"], c.display_name()], text, "EXPOSED" if exposed else "DONE")
	_changed()
	return {"ok": true, "exposed": exposed, "text": text}


func _apply(c: Character, id: String, power: float) -> String:
	var session := sim.session
	var world := session.world
	var who := c.display_name()
	match id:
		"speak_for_us":
			var gain := maxi(roundi(4.0 * power), 1)
			session.change_trust(gain)
			return "%s spoke for the service where it mattered. The government's confidence rose." % who
		"sign_warrants":
			_service().red_tape += 2
			return "%s signed two warrants for us." % who
		"calm_the_street":
			var home := world.home_country()
			home.stability = clampi(home.stability + roundi(4.0 * power), 0, 100)
			return "%s called for calm. The country is quieter." % who
		"back_our_budget":
			var grant := 40 + roundi(80.0 * power)
			_service().money += grant
			return "%s found %s for the service." % [who, CommunitySystem._m(grant)]
		"stand_firm":
			session.actors.grievance[c.id] = clampf(float(session.actors.grievance.get(c.id, 0.0)) - 25.0, 0.0, 100.0)
			var plan := session.actors.plan_involving(c.id)
			if not plan.is_empty() and actors != null:
				actors._perform(c, data.get_entry("actor_actions", "betray_plot"))
				return "%s stays loyal, and has told us about a plot he was drawn into." % who
			return "%s stays loyal and keeps his men in barracks." % who
		"stir_the_street":
			var country := world.get_country(c.country_id)
			country.stability = clampi(country.stability - roundi(5.0 * power), 0, 100)
			return "%s spoke against the government of %s. The country is more restless." % [who, country.name]
		"pass_papers":
			var learned := 0
			for other in world.characters_in(c.country_id):
				if learned >= 3:
					break
				if other.id == c.id or other.status != "active" or not ["minister", "general", "head_of_state", "foreign_intelligence_chief", "military_intelligence_chief", "police_chief"].has(other.role):
					continue
				for a in data.get_all("character_attributes"):
					if other.has_attribute(str(a["id"])):
						session.knowledge.observe(other.id, a, float(other.get_attribute(str(a["id"]))), 6.0)
				learned += 1
			var country := world.get_country(c.country_id)
			var extra := ""
			if country.is_superpower and _service().escalation.has(country.id):
				var s: Dictionary = _service().escalation[country.id]
				s["estimate"] = float(s["real"])
				extra = " We now know where %s really stands." % country.name
			return "%s handed over papers: close portraits of %d of his colleagues.%s" % [who, learned, extra]
		"lean_our_way":
			var country := world.get_country(c.country_id)
			if country.is_superpower and _service().escalation.has(country.id):
				var s: Dictionary = _service().escalation[country.id]
				s["real"] = maxi(int(s["real"]) - 1, 0)
				return "%s argued for restraint in his government. %s steps back." % [who, country.name]
			country.counterintel_strength = clampi(country.counterintel_strength - roundi(8.0 * power), 0, 100)
			return "%s argued for good relations with us. The %s security service eases off our people." % [who, country.adjective]
		"step_down":
			c.status = "retired"
			if _abroad(c):
				var country := world.get_country(c.country_id)
				country.stability = clampi(country.stability - 5, 0, 100)
				return "%s has resigned and left public life. %s is shaken." % [who, country.name]
			return "%s has resigned and left public life." % who
	return ""


func _expose(c: Character, n: Dictionary) -> String:
	var session := sim.session
	var e := _entry(c.id)
	e["burned_until"] = session.tick + BURNED_DAYS * GameSession.HOURS_PER_DAY
	e.erase("retainer")
	e.erase("pressure")
	session.actors.grievance[c.id] = clampf(float(session.actors.grievance.get(c.id, 0.0)) + EXPOSED_GRIEVANCE, 0.0, 100.0)
	if _abroad(c):
		var country := session.world.get_country(c.country_id)
		session.change_trust(-2)
		if country.is_superpower and _service().escalation.has(country.id):
			var s: Dictionary = _service().escalation[country.id]
			s["real"] = mini(int(s["real"]) + 1, EscalationSystem.TOP)
		return "But our hand was seen: the %s government knows we put %s up to it. Our hold on him is gone." % [country.adjective, c.display_name()]
	session.change_trust(-4)
	PoliticsSystem.record(_service(), session.tick, "pressed %s into %s" % [c.display_name(), str(n["name"]).to_lower()], "grey")
	return "But it came out that the service put %s up to it: a scandal, and our hold on him is gone." % c.display_name()


func _report(c: Character, title: String, body: String, stamp: String = "") -> void:
	var report := sim.session.knowledge.add_report(sim.session.tick, c.id if c != null else "", title, body, {"kind": "order", "stamp": stamp})
	report_received.emit(report)


func _changed() -> void:
	holds_changed.emit()
	resources_changed.emit()
