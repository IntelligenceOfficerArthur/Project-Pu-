class_name StationSystem
extends RefCounted
## Intelligence stations and their Section Chiefs (GDD section 15).
##
## The player hires Section Chiefs (candidates with hidden stats) and posts each
## by opening a STATION in a country, at home or abroad, choosing its SIZE (1-3)
## and AGGRESSIVENESS (1-10). The chief brings his officers but no sources: his
## NETWORK of informers grows month by month the longer he stays (faster if he is
## competent and the station aggressive and large, slower against a strong
## security service). Moving him starts it again.
##
## Each week a station may produce a lead in its country (cheaper and safer than
## ordinary leads); each month it files a report on someone there and costs its
## upkeep. It may be EXPOSED (larger, more aggressive, careless chiefs and strong
## host services make it likelier): the host rolls it up, the chief is expelled or
## arrested, the network is lost, trust falls.
##
## Section Chiefs live their own lives: they may resign, defect, embezzle or go
## rogue. When the chief is gone, his DEPUTY runs the station, weaker, until a
## new chief is sent. Saved state: GameSession.stations (a Dictionary).

signal stations_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const CANDIDATES := 3
## By size (index 1..3): opening cost, monthly upkeep (thousands), weekly man-hours.
const OPEN_COST := [0, 50, 100, 200]
const UPKEEP := [0, 8, 15, 30]
const MAN_HOURS := [0, 6, 12, 20]
const NETWORK_MAX := 100.0
const DEPUTY_FACTOR := 0.5
const LEAD_DISCOUNT := 0.5
const LEAD_RISK_FACTOR := 0.7
const TRUST_ROLLED_UP := -4
const TRUST_ROGUE := -5
const BASE_EXPOSURE := 0.003

var sim: Simulation
var data: DataRegistry
## Set by GameState.
var opportunities: OpportunitySystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


## {"stations": {id: station}, "next_id": int, "reserve": [chief ids], "candidates": [ids]}
## station: {id, country_id, chief_id ("" = deputy), size, aggression, opened, chief_since,
##           network, embezzling (bool, hidden), log: [strings]}
func _s() -> Dictionary:
	var st := sim.session.stations
	if st.is_empty():
		st.merge({"stations": {}, "next_id": 1, "reserve": [], "candidates": []})
	return st


func all_stations() -> Array:
	return _s()["stations"].values()


func station_in(country_id: String) -> Dictionary:
	for s: Dictionary in all_stations():
		if s["country_id"] == country_id:
			return s
	return {}


func get_station(id: int) -> Dictionary:
	return _s()["stations"].get(str(id), {})


# --- Section Chiefs ------------------------------------------------------------

## Offers new candidates (replacing earlier ones nobody took).
func offer_candidates() -> Array:
	var session := sim.session
	var world := session.world
	for id in _s()["candidates"]:
		world.characters.erase(str(id))
	_s()["candidates"] = []
	var gen := CharacterGenerator.new(session.rng, data)
	for i in CANDIDATES:
		var c := gen.generate(world, world.home_country(), "section_chief", session.date.year)
		c.status = "candidate"
		c.title = "Colonel" if session.rng.chance(0.6) else "Major"
		c.heritage = _career(c)
		_s()["candidates"].append(c.id)
	stations_changed.emit()
	return _s()["candidates"].duplicate()


func _career(c: Character) -> String:
	var rng := sim.session.rng
	var world := sim.session.world
	var abroad: Array = world.countries.values().filter(func(x: Country) -> bool: return x.id != world.home_country_id)
	var where: String = (rng.pick(abroad) as Country).capital if not abroad.is_empty() else "abroad"
	var start := c.birth_year + rng.rand_int(22, 28)
	var options := [
		"Joined the service in %d. Served in %s; known for long hours." % [start, where],
		"Came from the army in %d. Ran informers in the provinces, then a desk in %s." % [start, where],
		"Recruited at university in %d. Spent years under diplomatic cover in %s." % [start, where],
		"A police detective until %d. Has worked in counter-intelligence since." % start,
	]
	return "Born %d. %s" % [c.birth_year, str(rng.pick(options))]


## What the service knows openly about a candidate or chief: words, not numbers.
func chief_summary(c: Character) -> String:
	var traits: Array[String] = []
	for t in c.trait_ids:
		var e := data.get_entry("traits", t)
		if str(e.get("visibility", "")) == "public":
			traits.append(str(e.get("name", t)))
	return "%s, %d. %s Known for: %s." % [c.display_name(), sim.session.date.year - c.birth_year, c.heritage,
			", ".join(traits) if not traits.is_empty() else "nothing in particular"]


func reserve() -> Array:
	return _s()["reserve"]


func candidates() -> Array:
	return _s()["candidates"]


# --- Opening and running stations -----------------------------------------------

func open_cost(country_id: String, size: int) -> Dictionary:
	var money := int(OPEN_COST[clampi(size, 1, 3)])
	money = ceili(money * _cost_mult(country_id))
	return {"money": money}


## A good manager runs the station for less.
func upkeep(station: Dictionary) -> int:
	var c := sim.session.world.get_character(str(station["chief_id"]))
	var thrift := 1.0 if c == null else 1.2 - c.get_attribute("management") / 250.0
	return ceili(int(UPKEEP[int(station["size"])]) * _cost_mult(station["country_id"]) * thrift)


func _cost_mult(country_id: String) -> float:
	var home := country_id == sim.session.world.home_country_id
	return sim.session.mod("home_cost_mult" if home else "foreign_cost_mult", 1.0)


func man_hours_in_use() -> int:
	var total := 0
	for s in all_stations():
		total += int(MAN_HOURS[int(s["size"])])
	return total


## Why a station cannot be opened, or "".
func open_blocker(country_id: String, size: int, chief_id: String) -> String:
	if not station_in(country_id).is_empty():
		return "We already have a station there."
	if not (candidates().has(chief_id) or reserve().has(chief_id)):
		return "Choose a Section Chief."
	if int(open_cost(country_id, size)["money"]) > sim.session.service.money:
		return "Not enough money."
	if opportunities != null and int(MAN_HOURS[clampi(size, 1, 3)]) > opportunities.man_hours_free():
		return "Not enough man-hours."
	return ""


func open_station(country_id: String, size: int, aggression: int, chief_id: String) -> Dictionary:
	size = clampi(size, 1, 3)
	if open_blocker(country_id, size, chief_id) != "":
		return {}
	var session := sim.session
	session.service.money -= int(open_cost(country_id, size)["money"])
	var st := _s()
	var id := int(st["next_id"])
	st["next_id"] = id + 1
	var station := {"id": id, "country_id": country_id, "chief_id": "", "size": size,
			"aggression": clampi(aggression, 1, 10), "opened": session.tick, "chief_since": session.tick,
			"network": 0.0, "embezzling": false, "log": []}
	st["stations"][str(id)] = station
	_assign(station, chief_id)
	_log(station, "Station opened.")
	stations_changed.emit()
	resources_changed.emit()
	return station


## At the start of a game the agency already has one section at work in its own
## country: a small station, moderately aggressive, under a chief who has been
## there for some time (his network is partly built). Free of charge.
const STARTING_SIZE := 1
const STARTING_AGGRESSION := 4
const STARTING_NETWORK := 30.0


func found_starting_section() -> Dictionary:
	var world := sim.session.world
	if not all_stations().is_empty() or world.home_country() == null:
		return {}
	offer_candidates()
	var chief_id := str(candidates()[0])
	var st := _s()
	var id := int(st["next_id"])
	st["next_id"] = id + 1
	var station := {"id": id, "country_id": world.home_country_id, "chief_id": "", "size": STARTING_SIZE,
			"aggression": STARTING_AGGRESSION, "opened": sim.session.tick, "chief_since": sim.session.tick,
			"network": STARTING_NETWORK, "embezzling": false, "log": []}
	st["stations"][str(id)] = station
	_assign(station, chief_id)
	_log(station, "The section was already at work when the agency was founded.")
	stations_changed.emit()
	return station


func _assign(station: Dictionary, chief_id: String) -> void:
	var world := sim.session.world
	if candidates().has(chief_id):
		candidates().erase(chief_id)
		for other in candidates():
			world.characters.erase(str(other))
		_s()["candidates"] = []
	reserve().erase(chief_id)
	var c := world.get_character(chief_id)
	c.status = "active"
	station["chief_id"] = chief_id
	station["chief_since"] = sim.session.tick
	station["embezzling"] = false
	_log(station, "%s takes over." % c.display_name())


## Sends a chief (a candidate or one in reserve) to a station run by a deputy.
func send_chief(station_id: int, chief_id: String) -> bool:
	var station := get_station(station_id)
	if station.is_empty() or station["chief_id"] != "" or not (candidates().has(chief_id) or reserve().has(chief_id)):
		return false
	_assign(station, chief_id)
	station["network"] = float(station["network"]) * 0.6   # a new chief inherits part of it
	stations_changed.emit()
	return true


## Calls the chief home: the deputy takes over; the chief waits in reserve.
func recall(station_id: int) -> bool:
	var station := get_station(station_id)
	if station.is_empty() or station["chief_id"] == "":
		return false
	reserve().append(station["chief_id"])
	_log(station, "%s recalled. The deputy takes over." % sim.session.world.get_character(station["chief_id"]).display_name())
	station["chief_id"] = ""
	station["network"] = float(station["network"]) * 0.7
	stations_changed.emit()
	return true


func set_posture(station_id: int, size: int, aggression: int) -> bool:
	var station := get_station(station_id)
	if station.is_empty():
		return false
	size = clampi(size, 1, 3)
	if size > int(station["size"]):
		var extra := int(open_cost(station["country_id"], size)["money"]) - int(open_cost(station["country_id"], int(station["size"]))["money"])
		if extra > sim.session.service.money:
			return false
		sim.session.service.money -= extra
	station["size"] = size
	station["aggression"] = clampi(aggression, 1, 10)
	stations_changed.emit()
	resources_changed.emit()
	return true


func close_station(station_id: int) -> void:
	var station := get_station(station_id)
	if station.is_empty():
		return
	if station["chief_id"] != "":
		reserve().append(station["chief_id"])
	_s()["stations"].erase(str(int(station["id"])))
	stations_changed.emit()
	resources_changed.emit()


# --- Each week and month --------------------------------------------------------

func on_day(_sim: Simulation) -> void:
	if sim.session.weekday() != 0:
		return
	for station in all_stations():
		_weekly(station)


func on_month(_sim: Simulation) -> void:
	for station in all_stations().duplicate():
		_monthly(station)
	stations_changed.emit()


func _chief(station: Dictionary) -> Character:
	return sim.session.world.get_character(str(station["chief_id"]))


## How good the station's leadership is, 0..1 (a deputy is weaker).
func _skill(station: Dictionary) -> float:
	var c := _chief(station)
	if c == null:
		return 0.5 * DEPUTY_FACTOR + 0.1
	# Fieldcraft and running people: tradecraft counts most, then management.
	return 0.3 + (0.65 * c.get_attribute("tradecraft") + 0.35 * c.get_attribute("management")) / 140.0


func _host_security(station: Dictionary) -> float:
	var country := sim.session.world.get_country(station["country_id"])
	if station["country_id"] == sim.session.world.home_country_id:
		return 20.0
	return float(country.counterintel_strength) if country != null else 50.0


func _weekly(station: Dictionary) -> void:
	var rng := sim.session.rng
	var chance := 0.08 * int(station["size"]) * (0.4 + float(station["network"]) / 100.0) \
			* (0.5 + int(station["aggression"]) / 10.0) * _skill(station) * 2.0
	if opportunities == null or not rng.chance(clampf(chance, 0.0, 0.8)):
		return
	var people := sim.session.world.characters_in(station["country_id"]).filter(func(c: Character) -> bool:
		return c.status == "active" and c.id != sim.session.world.player_character_id and c.role != "section_chief")
	if people.is_empty():
		return
	var templates := data.get_all("opportunities").filter(func(t: Dictionary) -> bool:
		return float(t.get("weight", 0)) > 0.0 and t.get("trace", []).is_empty() and str(t.get("targets", "any")) != "foreign")
	if templates.is_empty():
		return
	var target: Character = rng.pick(people)
	var o := opportunities.create(str(rng.pick(templates)["id"]), target.id)
	if o.is_empty():
		return
	o["station_id"] = int(station["id"])
	o["source"] = "our station in %s" % sim.session.world.get_country(station["country_id"]).name
	o["cost"]["money"] = ceili(int(o["cost"]["money"]) * LEAD_DISCOUNT)


func _monthly(station: Dictionary) -> void:
	var session := sim.session
	var rng := session.rng
	var c := _chief(station)
	# Upkeep.
	var cost := upkeep(station)
	if session.service.money >= cost:
		session.service.money -= cost
	else:
		station["network"] = maxf(float(station["network"]) - 15.0, 0.0)
		_log(station, "Unpaid: informers drift away.")
	if bool(station.get("embezzling", false)):
		session.service.money = maxi(session.service.money - ceili(cost * 0.5), 0)
	# The network grows.
	var growth := (2.0 + 6.0 * _skill(station)) * (0.6 + int(station["aggression"]) / 10.0) \
			* (0.7 + 0.3 * int(station["size"])) * (1.0 - _host_security(station) / 150.0)
	station["network"] = minf(float(station["network"]) + growth, NETWORK_MAX)
	# A report on someone in the country.
	_file_report(station)
	# Exposure.
	var exposure := BASE_EXPOSURE * int(station["size"]) * (0.4 + int(station["aggression"]) / 5.0) \
			* (_host_security(station) / 50.0) * (1.2 if c == null else 1.3 - c.get_attribute("tradecraft") / 100.0)
	if station["country_id"] != session.world.home_country_id and rng.chance(exposure):
		_roll_up(station)
		return
	# An aggressive station provokes the host's service into a fight.
	if int(station["aggression"]) >= 7 and station["country_id"] != session.world.home_country_id and opportunities != null \
			and rng.chance(0.06 * (int(station["aggression"]) - 6)):
		var host := session.world.get_country(station["country_id"])
		opportunities.start_fight(host.id, 180, "our station's activity in %s" % host.name)
	if c != null:
		_learn_about_chief(c)
		_chief_life(station, c)


## The agency learns what its Section Chief is worth from his results: each
## month, a rough reading of his skills.
func _learn_about_chief(c: Character) -> void:
	for id in ["tradecraft", "management", "analysis", "nerve"]:
		var a := data.get_entry("character_attributes", id)
		if not a.is_empty() and c.has_attribute(id):
			sim.session.knowledge.observe(c.id, a, c.get_attribute(id) + sim.session.rng.rand_normal(0.0, 22.0), 22.0)


func _file_report(station: Dictionary) -> void:
	var session := sim.session
	var rng := session.rng
	var people := session.world.characters_in(station["country_id"]).filter(func(x: Character) -> bool:
		return x.status == "active" and x.id != session.world.player_character_id and x.role != "section_chief")
	if people.is_empty() or float(station["network"]) < 10.0:
		return
	var target: Character = rng.pick(people)
	var attrs := data.get_all("character_attributes").filter(func(a: Dictionary) -> bool: return target.has_attribute(str(a["id"])))
	var observed: Array[String] = []
	var chief := _chief(station)
	var judgement := 0.6 + (chief.get_attribute("analysis") / 125.0 if chief != null else 0.2)
	var quality := (0.4 + float(station["network"]) / 100.0 * _skill(station)) * judgement
	for attribute in [rng.pick(attrs), rng.pick(attrs)]:
		var sd := OpportunitySystem.noise_sd(attribute) / quality * session.mod("noise_mult", 1.0)
		session.knowledge.observe(target.id, attribute, float(target.get_attribute(str(attribute["id"]))) + rng.rand_normal(0.0, sd), sd)
		observed.append(str(attribute["name"]))
	var country := session.world.get_country(station["country_id"])
	var report := session.knowledge.add_report(session.tick, target.id, "Station %s: %s" % [country.name, target.display_name()],
			"Source: our station's informers in %s.\nObservations on: %s." % [country.name, ", ".join(observed)],
			{"station_id": int(station["id"]), "observed": []})
	report_received.emit(report)


func _roll_up(station: Dictionary) -> void:
	var session := sim.session
	var world := session.world
	var country := world.get_country(station["country_id"])
	var c := _chief(station)
	var fate := "expelled"
	if c != null:
		if int(station["aggression"]) >= 7 and session.rng.chance(0.4):
			c.status = "arrested"
			fate = "arrested"
		else:
			reserve().append(c.id)
	session.service.trust = clampi(session.service.trust + TRUST_ROLLED_UP, 0, 100)
	if opportunities != null:
		opportunities.start_fight(country.id, 365, "breaking up our station in %s" % country.name)
	_s()["stations"].erase(str(int(station["id"])))
	var who := c.display_name() if c != null else "Our deputy station chief"
	var report := session.knowledge.add_report(session.tick, c.id if c != null else "", "Our station in %s rolled up" % country.name,
			"%s's security service has broken up our station. %s has been %s; our informers are lost. The government is displeased." % [
			country.name, who, fate], {"kind": "news", "map_index": country.map_index})
	report_received.emit(report)
	stations_changed.emit()
	resources_changed.emit()


## The chief's own life: he may resign, defect, embezzle or go rogue.
func _chief_life(station: Dictionary, c: Character) -> void:
	var session := sim.session
	var rng := session.rng
	var country := session.world.get_country(station["country_id"])
	var hostile := country != null and country.is_superpower and country.bloc != session.world.home_country().bloc
	var months := float(session.tick - int(station["chief_since"])) / (24.0 * 30.0)
	# Embezzling: greedy chiefs start skimming (hidden; money quietly goes missing).
	if not station["embezzling"] and (c.has_trait("greedy") or c.has_trait("corrupt") or c.get_attribute("bribe_susceptibility") > 70) \
			and rng.chance(0.04):
		station["embezzling"] = true
		_log(station, "(hidden) The chief has begun to skim the station's funds.")
	# Defection: a disloyal chief posted with a hostile power may change sides.
	if hostile and Motives.espionage_readiness(c) >= Motives.ESPIONAGE_READINESS and rng.chance(0.05):
		_leaves(station, c, "defected", "%s has defected to %s. The station is in his deputy's hands, and everything he knew is compromised." % [c.display_name(), country.name])
		session.service.trust = clampi(session.service.trust - 6, 0, 100)
		station["network"] = 0.0
		return
	# Going rogue: an aggressive posting and a man who likes force.
	if int(station["aggression"]) >= 8 and c.get_attribute("willingness_to_use_force") >= 60 and rng.chance(0.05):
		session.service.trust = clampi(session.service.trust + TRUST_ROGUE, 0, 100)
		var report := session.knowledge.add_report(session.tick, c.id, "Incident in %s" % country.name,
				"Without orders, men of our station in %s kidnapped a local official for questioning. %s has protested; the government is furious." % [
				country.name, country.name], {"kind": "news", "map_index": country.map_index})
		report_received.emit(report)
		return
	# Resigning: tired after long postings, or ambitious and passed over.
	var resign := 0.004 * months / 12.0 + (0.01 if c.get_attribute("ambition") > 75 else 0.0)
	if rng.chance(resign):
		_leaves(station, c, "retired", "%s has resigned from the service. His deputy runs the station." % c.display_name())


func _leaves(station: Dictionary, c: Character, status: String, text: String) -> void:
	c.status = status
	station["chief_id"] = ""
	station["embezzling"] = false
	_log(station, text)
	var country := sim.session.world.get_country(station["country_id"])
	var report := sim.session.knowledge.add_report(sim.session.tick, c.id, "Station %s: chief gone" % country.name, text,
			{"kind": "news", "map_index": country.map_index})
	report_received.emit(report)


func _log(station: Dictionary, text: String) -> void:
	station["log"].append("%s: %s" % [sim.session.date.format_iso(), text])
	if station["log"].size() > 20:
		station["log"].pop_front()


# --- Words for the player ------------------------------------------------------

static func network_words(network: float) -> String:
	if network < 10.0:
		return "none yet"
	if network < 30.0:
		return "thin"
	if network < 55.0:
		return "growing"
	if network < 80.0:
		return "solid"
	return "extensive"


static func size_words(size: int) -> String:
	return ["", "small", "medium", "large"][clampi(size, 1, 3)]
