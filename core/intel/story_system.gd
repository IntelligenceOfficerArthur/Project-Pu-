class_name StorySystem
extends RefCounted
## Things that happen on their own, and the case files they open (GDD 2.6).
##
## WORLD EVENTS (data/world_events.json): a few times a month something happens
## at home or abroad: a defector walks in, a minority marches, a bomb goes off,
## a paper prints a secret, a coup topples a government abroad. An event is
## reported as news, changes the world (stability, trust, a new government...)
## and may open a case file.
##
## CASE FILES (threads, data/threads.json): a small story with a hidden truth
## (facts) and stages. Each stage asks the Director to choose: every choice
## costs money, man-hours or warrants and takes time; its outcome is decided by
## the hidden truth, and may lead to the next stage. A decision not taken by the
## deadline is taken by default. Leads about the same suspect are also kept
## together in a file ("File: Colonel X"), which only collects notes.

signal report_received(report: Dictionary)
signal threads_changed()
## A case file needs a decision: the game pauses.
signal thread_opened(thread: Dictionary)
signal resources_changed()

const EVENT_DAILY_CHANCE := 0.11
const STABILITY_RECOVERS_TO := 55
## Suspect files close after this long without news.
const FILE_IDLE_DAYS := 120
const PLACES := ["the central railway station", "a crowded market", "the Ministry of Defence", "a cinema",
		"the airport", "a café near the parliament"]
const PAPERS := ["Courier", "Tribune", "Herald", "Daily Mirror", "Evening Post"]
const OFFICIAL_ROLES := ["minister", "general", "police_chief", "military_intelligence_chief", "industrialist"]
const ACTIVIST_ROLES := ["journalist", "opposition_leader", "union_leader", "cleric"]

var sim: Simulation
var data: DataRegistry
## Set by GameState.
var opportunities: OpportunitySystem = null
var actors: ActorSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func _state() -> StoryState:
	return sim.session.story


func _world() -> World:
	return sim.session.world


func _rng() -> GameRandom:
	return sim.session.rng


# --- Simulation hooks --------------------------------------------------------

func on_day(_sim: Simulation) -> void:
	var tick := sim.session.tick
	for t in _state().open_threads():
		if int(t["busy_until"]) > 0 and tick >= int(t["busy_until"]):
			_resolve(t)
		elif str(t["stage"]) != "" and int(t["busy_until"]) == 0 and tick >= int(t["decide_by"]):
			var stage := _stage(t)
			_note(t, "No decision was taken in time.")
			choose(int(t["id"]), str(stage.get("default", "")), true)
		elif str(t["stage"]) == "" and tick - int(t["last_activity"]) > FILE_IDLE_DAYS * GameSession.HOURS_PER_DAY:
			_close(t, "No new information. The file is closed for now.")
	for r in _state().repeats.duplicate():
		if tick >= int(r["tick"]):
			_state().repeats.erase(r)
			if _rng().chance(float(r["chance"])):
				fire_event(str(r["id"]))
	if _rng().chance(EVENT_DAILY_CHANCE * pacing(tick)):
		fire_random_event()


## PACING: the world starts quiet and grows busier, so a new Director learns the
## service before the storms come (x0.35 the first 45 days, x0.7 until day 100).
static func pacing(tick: int) -> float:
	var day := tick / GameSession.HOURS_PER_DAY
	if day < 45:
		return 0.35
	if day < 100:
		return 0.7
	return 1.0


## Stability slowly recovers after a shock, up to where it is normally.
func on_month(_sim: Simulation) -> void:
	var home := _world().home_country()
	if home.stability < STABILITY_RECOVERS_TO:
		home.stability += 1


# --- Events ------------------------------------------------------------------

func fire_random_event() -> Dictionary:
	var options: Array = []
	var weights: Array = []
	for e in data.get_all("world_events"):
		var weight := _event_weight(e)
		if weight > 0.0:
			options.append(e)
			weights.append(weight)
	var picked: Variant = _rng().weighted_pick(options, weights)
	if picked == null:
		return {}
	return fire_event(str(picked["id"]))


func _event_weight(e: Dictionary) -> float:
	if int(_state().cooldowns.get(str(e["id"]), 0)) > sim.session.tick:
		return 0.0
	var weight := float(e.get("weight", 1.0))
	if e.has("mult"):
		weight *= sim.session.mod(str(e["mult"]), float(e.get("mult_default", 1.0)))
	if weight <= 0.0:
		return 0.0
	var roles := {}
	for need in e.get("needs", []):
		if _role(str(need), roles) == "":
			return 0.0
	return weight


## Makes an event happen now. roles may give some roles in advance.
func fire_event(id: String, roles: Dictionary = {}) -> Dictionary:
	var e := data.get_entry("world_events", id)
	if e.is_empty():
		return {}
	roles = roles.duplicate()
	for need in e.get("needs", []):
		if _role(str(need), roles) == "":
			return {}
	_state().cooldowns[id] = sim.session.tick + int(e.get("cooldown_days", 30)) * GameSession.HOURS_PER_DAY
	_apply_effects(e.get("effects", {}), roles, null, {})
	var main_character := _main_character(roles)
	var report := sim.session.knowledge.add_report(sim.session.tick, main_character, fill(str(e["title"]), roles),
			fill(str(e["text"]), roles), {"kind": "news", "event": id, "map_index": place_of(roles, str(e.get("place", "")))})
	if e.has("thread"):
		var t := open_thread(str(e["thread"]), roles)
		if not t.is_empty():
			report["thread_id"] = int(t["id"])
	report_received.emit(report)
	resources_changed.emit()
	return report


## Where on the map something happened: a province index (the named role, a
## province, or a country's capital), else the home capital.
func place_of(roles: Dictionary, key: String) -> int:
	var world := _world()
	if key != "" and roles.has(key):
		var v: Variant = roles[key]
		if v is int and int(v) > 0:
			return int(v)
		var country := world.get_country(str(v))
		if country != null and country.map_index > 0:
			return country.map_index
	return world.home_country().map_index


func _main_character(roles: Dictionary) -> String:
	for key in ["victim", "official", "subject", "activist", "new_leader_id"]:
		if roles.has(key) and _world().get_character(str(roles[key])) != null:
			return str(roles[key])
	return ""


# --- Case files ----------------------------------------------------------------

func open_thread(type: String, roles: Dictionary = {}) -> Dictionary:
	var def := data.get_entry("threads", type)
	if def.is_empty():
		return {}
	roles = roles.duplicate()
	for r in def.get("roles", []):
		_role(str(r), roles)
	var facts := {}
	for fact_name in def.get("facts", {}):
		var spec: Variant = def["facts"][fact_name]
		if spec is Dictionary:
			var options: Array = []
			var weights: Array = []
			for option in spec:
				var need := str(spec[option].get("needs", ""))
				if need == "" or str(roles.get(need, "")) != "":
					options.append(option)
					weights.append(float(spec[option].get("w", 1.0)))
			facts[fact_name] = str(_rng().weighted_pick(options, weights)) if not options.is_empty() else ""
		else:
			facts[fact_name] = _rng().chance(float(spec))
	for key in roles:
		facts["has_" + str(key)] = str(roles[key]) != ""
	# A false defector is a move in a tradecraft fight; outside one, walk-ins are
	# almost always genuine.
	if type == "walk_in" and opportunities != null:
		facts["genuine"] = _rng().chance(0.5 if opportunities.in_fight(str(roles.get("foreign", ""))) else 0.9)
	var tick := sim.session.tick
	var thread := {
		"id": _state().next_thread_id, "type": type, "title": fill(str(def["title"]), roles),
		"opened": tick, "status": "open", "roles": roles, "facts": facts,
		"stage": str(def.get("start", "")), "decide_by": 0, "busy_until": 0, "choice": "",
		"notes": [], "last_activity": tick,
	}
	_state().next_thread_id += 1
	_state().threads[thread["id"]] = thread
	if thread["stage"] != "":
		_enter_stage(thread)
		thread_opened.emit(thread)
	threads_changed.emit()
	return thread


func _stage(t: Dictionary) -> Dictionary:
	return data.get_entry("threads", t["type"]).get("stages", {}).get(str(t["stage"]), {})


func _enter_stage(t: Dictionary) -> void:
	var stage := _stage(t)
	t["decide_by"] = sim.session.tick + int(stage.get("deadline_days", 7)) * GameSession.HOURS_PER_DAY
	t["busy_until"] = 0
	t["choice"] = ""
	_note(t, fill(str(stage.get("text", "")), t["roles"]))


## The choices open at the thread's current stage.
func choices(t: Dictionary) -> Array:
	if t.is_empty() or t["status"] != "open" or int(t["busy_until"]) > 0:
		return []
	return _stage(t).get("choices", [])


func choice_def(t: Dictionary, choice_id: String) -> Dictionary:
	for c in _stage(t).get("choices", []):
		if str(c["id"]) == choice_id:
			return c
	return {}


## Takes a decision. forced: taken by default at the deadline (paid if
## affordable, otherwise free). Returns false if it cannot be taken.
func choose(thread_id: int, choice_id: String, forced: bool = false) -> bool:
	var t := _state().get_thread(thread_id)
	var c := choice_def(t, choice_id)
	if c.is_empty() or t["status"] != "open" or int(t["busy_until"]) > 0:
		if forced and not t.is_empty():
			_close(t, "The matter was dropped.")
		return false
	var cost := choice_cost(c)
	var missing := shortfall(cost)
	if missing != "" and not forced:
		return false
	if missing == "":
		sim.session.service.money -= int(cost.get("money", 0))
		sim.session.service.red_tape -= int(cost.get("red_tape", 0))
	t["choice"] = choice_id
	t["busy_until"] = sim.session.tick + maxi(int(c.get("days", 7)), 1) * GameSession.HOURS_PER_DAY
	t["busy_cost"] = cost.duplicate() if missing == "" else {}
	_note(t, "Decision: %s." % str(c["label"]))
	resources_changed.emit()
	threads_changed.emit()
	return true


## What a choice costs (money on the game's scale).
func choice_cost(c: Dictionary) -> Dictionary:
	var cost: Dictionary = c.get("cost", {}).duplicate()
	cost["money"] = int(cost.get("money", 0)) * ServiceState.MONEY_SCALE
	return cost


## Why the service cannot pay this cost, or "".
func shortfall(cost: Dictionary) -> String:
	var service := sim.session.service
	var missing: Array[String] = []
	if int(cost.get("money", 0)) > service.money:
		missing.append("money")
	if opportunities != null and int(cost.get("man_hours", 0)) > opportunities.man_hours_free():
		missing.append("man-hours")
	if int(cost.get("red_tape", 0)) > service.red_tape:
		missing.append("warrants")
	return "" if missing.is_empty() else "Not enough " + " and ".join(missing) + "."


## Man-hours tied up by decisions under way.
func man_hours_in_use() -> int:
	var total := 0
	for t in _state().open_threads():
		if int(t["busy_until"]) > 0:
			total += int(t.get("busy_cost", {}).get("man_hours", 0))
	return total


func _resolve(t: Dictionary) -> void:
	var c := choice_def(t, str(t["choice"]))
	t["busy_until"] = 0
	t.erase("busy_cost")
	var outcome := {}
	for o in c.get("outcomes", []):
		if _holds(o.get("if", ""), t["facts"]) and (not o.has("chance") or _rng().chance(float(o["chance"]))):
			outcome = o
			break
	var text := fill(str(outcome.get("text", "Nothing came of it.")), t["roles"])
	# An intelligence report like any other: its claims can be re-examined, and
	# a deception (a planted defector) can be found out that way.
	var report := sim.session.knowledge.add_report(sim.session.tick, _main_character(t["roles"]), str(t["title"]), text,
			{"thread_id": t["id"], "map_index": place_of(t["roles"], "province_index"), "planted": bool(outcome.get("planted", false)),
			 "planted_by": str(t["roles"].get("foreign", "")) if outcome.get("planted", false) else ""})
	_note(t, text)
	_apply_effects(outcome.get("effects", {}), t["roles"], t, report)
	report_received.emit(report)
	if outcome.has("next"):
		t["stage"] = str(outcome["next"])
		_enter_stage(t)
		thread_opened.emit(t)
	else:
		_close(t, "")
	resources_changed.emit()
	threads_changed.emit()


func _holds(condition: Variant, facts: Dictionary) -> bool:
	if condition is Array:
		for part in condition:
			if not _holds(part, facts):
				return false
		return true
	var text := str(condition)
	if text == "":
		return true
	if text.begins_with("!"):
		return not bool(facts.get(text.substr(1), false))
	if text.contains("="):
		var parts := text.split("=")
		return str(facts.get(parts[0], "")) == parts[1]
	return bool(facts.get(text, false))


func _note(t: Dictionary, text: String) -> void:
	if text == "":
		return
	t["notes"].append({"tick": sim.session.tick, "text": text})
	t["last_activity"] = sim.session.tick


func _close(t: Dictionary, text: String) -> void:
	_note(t, text)
	t["status"] = "closed"
	t["stage"] = ""
	threads_changed.emit()


## The suspect file for a person: an open file collecting leads and reports.
func file_for(character_id: String) -> Dictionary:
	for t in _state().open_threads():
		if t["type"] == "suspect" and str(t["roles"].get("subject", "")) == character_id:
			return t
	return open_thread("suspect", {"subject": character_id})


## Adds a line to a thread (used by leads and reports in a suspect file).
func note(thread_id: int, text: String) -> void:
	var t := _state().get_thread(thread_id)
	if not t.is_empty() and t["status"] == "open":
		_note(t, text)
		threads_changed.emit()


# --- Effects -----------------------------------------------------------------

func _apply_effects(effects: Dictionary, roles: Dictionary, thread: Variant, report: Dictionary) -> void:
	var session := sim.session
	var world := _world()
	var home := world.home_country()
	for key in effects:
		var v: Variant = effects[key]
		match str(key):
			"trust":
				session.service.trust = clampi(session.service.trust + int(v), 0, 100)
			"money":
				session.service.money = maxi(session.service.money + int(v) * ServiceState.MONEY_SCALE, 0)
			"red_tape":
				session.service.red_tape = maxi(session.service.red_tape + int(v), 0)
			"stability":
				home.stability = clampi(home.stability + int(v), 0, 100)
			"officers":
				for g: Group in world.groups_in(home.id):
					if g.type_id == "intelligence_officers" and g.member_names.size() > 2 and int(v) < 0:
						g.member_names.pop_back()
			"suspect":
				var who := str(roles.get(str(v["role"]), ""))
				if world.get_character(who) != null and not report.is_empty():
					session.knowledge.add_suspicion(who, str(v["kind"]), float(v["weight"]), int(report["id"]),
							str(roles.get("foreign", "")) if str(v["kind"]) == "foreign_agent" else "")
					report["character_id"] = who
					report["sign"] = str(v["kind"])
					report["confirmed"] = true
			"grievance":
				var who := str(roles.get(str(v["role"]), ""))
				if world.get_character(who) != null:
					session.actors.grievance[who] = clampf(float(session.actors.grievance.get(who, 40.0)) + float(v["amount"]), 0.0, 100.0)
			"oppression":
				var province := int(roles.get("province_index", -1))
				if world.history != null and world.history.provinces.has(province):
					var p: Dictionary = world.history.provinces[province]
					p["oppression"] = clampf(float(p["oppression"]) + float(v), 0.0, 100.0)
			"event":
				fire_event(str(v), roles.duplicate())
			"repeat":
				_state().repeats.append({"id": str(v["id"]), "chance": float(v.get("chance", 1.0)),
						"tick": session.tick + int(v.get("days", 60)) * GameSession.HOURS_PER_DAY})
			"lead":
				var who := _role(str(v["role"]), roles)
				if opportunities != null and world.get_character(who) != null:
					opportunities.create(str(v["template"]), who)
			"tension_days":
				_state().tension_until = session.tick + int(v) * GameSession.HOURS_PER_DAY
			"world":
				_world_change(str(v), roles)


## Changes abroad: a coup, a succession, a crackdown.
func _world_change(kind: String, roles: Dictionary) -> void:
	var world := _world()
	var country := world.get_country(str(roles.get("fragile_country", roles.get("country", ""))))
	if country == null:
		return
	roles["country"] = country.id
	match kind:
		"coup", "succession":
			var old := world.get_character(country.leader_id)
			if old != null:
				old.status = "exiled" if kind == "coup" else "dead"
				roles["old_leader"] = old.id
			if kind == "coup":
				country.regime_type = "military_junta"
				country.stability = maxi(country.stability - 10, 5)
			var leader: Character = null
			if kind == "coup":   # the country's own general takes power, if it has one
				for c in world.characters_in(country.id):
					if c.role == "general" and c.status == "active":
						leader = c
						break
			if leader == null:
				leader = CharacterGenerator.new(_rng(), data).generate(world, country, "head_of_state", sim.session.date.year)
			leader.role = "head_of_state"
			leader.title = str(data.get_entry("regime_types", country.regime_type).get("leader_title", {}).get(leader.gender, leader.title))
			if kind == "coup":
				leader.title = "General"
			country.leader_id = leader.id
			roles["new_leader"] = leader.id
			roles["new_leader_id"] = leader.id
		"crackdown":
			var province := int(roles.get("foreign_province_index", -1))
			if world.history != null and world.history.provinces.has(province):
				var p: Dictionary = world.history.provinces[province]
				p["oppression"] = minf(float(p["oppression"]) + 20.0, 100.0)
			country.stability = maxi(country.stability - 3, 5)


# --- Roles -------------------------------------------------------------------

## Finds who or what plays a role, stores it in roles and returns it ("" if
## no one can). Characters and countries are stored by id.
func _role(name: String, roles: Dictionary) -> String:
	if roles.has(name):
		return str(roles[name])
	var world := _world()
	var home := world.home_country()
	var rng := _rng()
	var value := ""
	match name:
		"foreign":
			var options: Array = world.countries.values().filter(func(c: Country) -> bool:
				return c.is_superpower and (home.bloc == "non_aligned" or c.bloc != home.bloc))
			if not options.is_empty():
				value = (rng.pick(options) as Country).id
		"enemy":
			value = str(sim.session.profile.get("enemy_id", ""))
		"defector":
			var foreign := world.get_country(_role("foreign", roles))
			if foreign != null:
				value = NameGenerator.new(rng).person_name(data.get_entry("cultures", foreign.culture_id), "male")
		"mole", "agent":
			var agents := _home_people().filter(func(c: Character) -> bool: return c.secret_employer != "")
			if not agents.is_empty():
				value = (rng.pick(agents) as Character).id
		"innocent":
			var loyal := _home_people().filter(func(c: Character) -> bool:
				return c.secret_employer == "" and sim.session.actors.plan_involving(c.id).is_empty() and OFFICIAL_ROLES.has(c.role))
			if not loyal.is_empty():
				value = (rng.pick(loyal) as Character).id
		"official":
			value = _pick_role(OFFICIAL_ROLES)
		"victim":
			value = _pick_role(["minister", "general"])
		"general":
			value = _pick_role(["general"])
		"rival":
			# Someone really working against the Director (an undermining plan).
			for p in sim.session.actors.active_plans("undermine_director"):
				value = str(p["owner_id"])
		"activist":
			value = _pick_role(ACTIVIST_ROLES)
		"unionist":
			value = _pick_role(["union_leader"])
			if value == "":
				value = _pick_role(ACTIVIST_ROLES)
		"plotter":
			for p in sim.session.actors.active_plans("coup_plot"):
				value = str(p["owner_id"])
		"people", "province":
			_minority(home, roles, "people", "province", "province_index")
			value = str(roles.get(name, ""))
		"fragile_country":
			var options: Array = []
			var weights: Array = []
			for c: Country in world.countries.values():
				if c.id != home.id and not c.is_superpower and c.regime_type != "military_junta":
					options.append(c)
					weights.append(maxf(100.0 - c.stability, 1.0))
			var picked: Variant = rng.weighted_pick(options, weights)
			if picked != null:
				value = (picked as Country).id
		"country":
			var options: Array = world.countries.values().filter(func(c: Country) -> bool: return c.id != home.id)
			if not options.is_empty():
				value = (rng.pick(options) as Country).id
		"foreign_minority":
			for c: Country in world.countries.values():
				if c.id != home.id and _minority(c, roles, "foreign_people", "foreign_province", "foreign_province_index"):
					roles["country"] = c.id
					value = c.id
					break
		"west", "east":
			for c: Country in world.countries.values():
				if c.is_superpower and c.bloc == ("western" if name == "west" else "eastern"):
					value = c.id
	roles[name] = value
	return value


func _home_people() -> Array:
	var world := _world()
	var home := world.home_country()
	return world.characters_in(home.id).filter(func(c: Character) -> bool:
		return c.status == "active" and c.id != world.player_character_id and c.id != home.leader_id)


func _pick_role(role_ids: Array) -> String:
	var people := _home_people().filter(func(c: Character) -> bool: return role_ids.has(c.role))
	return (_rng().pick(people) as Character).id if not people.is_empty() else ""


## The most oppressed minority province of a country, if any. Stores the
## people's name, the province's name and its index under the given keys.
func _minority(c: Country, roles: Dictionary, people_key: String, province_key: String, index_key: String) -> bool:
	var history := _world().history
	if history == null:
		roles[people_key] = ""
		roles[province_key] = ""
		return false
	var best := -1
	var best_oppression := -1.0
	for r in CountryProfile.minority_provinces(c, _world()):
		var o := float(history.provinces[r]["oppression"]) + _rng().rand_float_range(0.0, 10.0)
		if o > best_oppression:
			best = r
			best_oppression = o
	if best < 0:
		roles[people_key] = ""
		roles[province_key] = ""
		return false
	roles[people_key] = str(history.people_of(best).get("name", "")).trim_prefix("the ")
	roles[province_key] = history.province_name(best)
	roles[index_key] = best
	return true


## Fills {placeholders} in a text from the roles.
func fill(text: String, roles: Dictionary) -> String:
	var world := _world()
	var result := text
	if result.contains("{capital}"):
		result = result.replace("{capital}", world.home_country().capital)
	if result.contains("{place}"):
		if not roles.has("place"):
			roles["place"] = str(_rng().pick(PLACES))
		result = result.replace("{place}", str(roles["place"]))
	if result.contains("{paper}"):
		if not roles.has("paper"):
			roles["paper"] = str(_rng().pick(PAPERS))
		result = result.replace("{paper}", str(roles["paper"]))
	# Roles named in the text but not chosen yet are chosen now.
	var tags := RegEx.create_from_string("\\{([a-z_]+?)(_name)?\\}")
	for m in tags.search_all(result):
		if not roles.has(m.get_string(1)):
			_role(m.get_string(1), roles)
	for key in roles:
		var tag := "{%s}" % key
		var tag_name := "{%s_name}" % key
		if not result.contains(tag) and not result.contains(tag_name):
			continue
		var id := str(roles[key])
		var person := world.get_character(id)
		var country := world.get_country(id)
		if person != null:
			result = result.replace(tag, person.display_name())
		elif country != null:
			result = result.replace(tag_name, country.name).replace(tag, country.adjective)
		else:
			result = result.replace(tag, id)
	return result
