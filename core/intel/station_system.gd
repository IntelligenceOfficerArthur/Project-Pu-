class_name StationSystem
extends RefCounted
## Intelligence STATIONS (GDD section 15): the agency's fixed bases in countries.
##
## The player opens a station in a country, at home or abroad, choosing its SIZE
## (1-3) and AGGRESSIVENESS (1-10). A career head of station runs it; its NETWORK
## of informers grows month by month (faster when aggressive and large, slower
## against a strong security service). Our mobile Intelligence Sections
## (SectionSystem) work better in a country where we have a station.
##
## Each week a station may produce a lead in its country (cheaper and safer than
## ordinary leads); each month it files a report on someone there and costs its
## upkeep. It may be EXPOSED (larger, more aggressive stations and strong host
## services make it likelier; our counter-intelligence there makes it less
## likely): the host rolls it up, the network is lost, trust falls.
## Saved state: GameSession.stations (a Dictionary).

signal stations_changed()
signal report_received(report: Dictionary)
signal resources_changed()

## By size (index 1..3): opening cost, monthly upkeep (thousands), weekly man-hours.
const OPEN_COST := [0, 50, 100, 200]
const UPKEEP := [0, 8, 15, 30]
const MAN_HOURS := [0, 6, 12, 20]
const NETWORK_MAX := 100.0
const LEAD_DISCOUNT := 0.5
const LEAD_RISK_FACTOR := 0.7
const TRUST_ROLLED_UP := -4
const BASE_EXPOSURE := 0.003

var sim: Simulation
var data: DataRegistry
## Set by GameState.
var opportunities: OpportunitySystem = null
var sections: SectionSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


## {"stations": {id: station}, "next_id": int}
## station: {id, country_id, size, aggression, opened, network, log: [strings]}
func _s() -> Dictionary:
	var st := sim.session.stations
	if st.is_empty():
		st.merge({"stations": {}, "next_id": 1})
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


# --- Opening and running stations -----------------------------------------------

func open_cost(country_id: String, size: int) -> Dictionary:
	var money := int(OPEN_COST[clampi(size, 1, 3)])
	money = ceili(money * _cost_mult(country_id))
	return {"money": money}


func upkeep(station: Dictionary) -> int:
	return ceili(int(UPKEEP[int(station["size"])]) * _cost_mult(station["country_id"]))


func _cost_mult(country_id: String) -> float:
	var home := country_id == sim.session.world.home_country_id
	return sim.session.mod("home_cost_mult" if home else "foreign_cost_mult", 1.0)


func man_hours_in_use() -> int:
	var total := 0
	for s in all_stations():
		total += int(MAN_HOURS[int(s["size"])])
	return total


## Why a station cannot be opened, or "".
func open_blocker(country_id: String, size: int) -> String:
	if not station_in(country_id).is_empty():
		return "We already have a station there."
	if int(open_cost(country_id, size)["money"]) > sim.session.service.money:
		return "Not enough money."
	if opportunities != null and int(MAN_HOURS[clampi(size, 1, 3)]) > opportunities.man_hours_free():
		return "Not enough man-hours."
	return ""


func open_station(country_id: String, size: int, aggression: int) -> Dictionary:
	size = clampi(size, 1, 3)
	if open_blocker(country_id, size) != "":
		return {}
	var session := sim.session
	session.service.money -= int(open_cost(country_id, size)["money"])
	var st := _s()
	var id := int(st["next_id"])
	st["next_id"] = id + 1
	var station := {"id": id, "country_id": country_id, "size": size,
			"aggression": clampi(aggression, 1, 10), "opened": session.tick, "network": 0.0, "log": []}
	st["stations"][str(id)] = station
	_log(station, "Station opened.")
	stations_changed.emit()
	resources_changed.emit()
	return station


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


## How good the station's leadership is, 0..1: a career head of station.
func _skill(_station: Dictionary) -> float:
	return 0.55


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
	# Upkeep.
	var cost := upkeep(station)
	if session.service.money >= cost:
		session.service.money -= cost
	else:
		station["network"] = maxf(float(station["network"]) - 15.0, 0.0)
		_log(station, "Unpaid: informers drift away.")
	# The network grows.
	var growth := (2.0 + 6.0 * _skill(station)) * (0.6 + int(station["aggression"]) / 10.0) \
			* (0.7 + 0.3 * int(station["size"])) * (1.0 - _host_security(station) / 150.0)
	station["network"] = minf(float(station["network"]) + growth, NETWORK_MAX)
	# A report on someone in the country.
	_file_report(station)
	# Exposure.
	var exposure := BASE_EXPOSURE * int(station["size"]) * (0.4 + int(station["aggression"]) / 5.0) \
			* (_host_security(station) / 50.0) * (1.0 - (sections.ci_cover(station["country_id"]) if sections != null else 0.0))
	if station["country_id"] != session.world.home_country_id and rng.chance(exposure):
		_roll_up(station)
		return
	# An aggressive station provokes the host's service into a fight.
	if int(station["aggression"]) >= 7 and station["country_id"] != session.world.home_country_id and opportunities != null \
			and rng.chance(0.06 * (int(station["aggression"]) - 6)):
		var host := session.world.get_country(station["country_id"])
		opportunities.start_fight(host.id, 180, "our station's activity in %s" % host.name)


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
	var quality := (0.4 + float(station["network"]) / 100.0 * _skill(station)) * 0.9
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
	var country := session.world.get_country(station["country_id"])
	session.service.trust = clampi(session.service.trust + TRUST_ROLLED_UP, 0, 100)
	if opportunities != null:
		opportunities.start_fight(country.id, 365, "breaking up our station in %s" % country.name)
	_s()["stations"].erase(str(int(station["id"])))
	var report := session.knowledge.add_report(session.tick, "", "Our station in %s rolled up" % country.name,
			"%s's security service has broken up our station. The head of station has been expelled; our informers are lost. The government is displeased." % country.name,
			{"kind": "news", "map_index": country.map_index})
	report_received.emit(report)
	stations_changed.emit()
	resources_changed.emit()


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
