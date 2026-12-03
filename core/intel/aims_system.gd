class_name AimsSystem
extends RefCounted
## NATIONAL AIMS (GDD section 33): what a country's government wants, one to
## three aims chosen from its situation (data/national_aims.json). The home
## country's aims are judged at every government review, next to the agenda:
## each aim met adds confidence, each missed costs a little. Aims are set at the
## start, again when the government changes, and looked at again every five
## years. Other countries' aims are shown in their briefs: what they are after.

signal report_received(report: Dictionary)

const TRUST_MET := 3
const TRUST_MISSED := 2
const MAX_AIMS := 3
const REVISE_DAYS := 5 * 365
const AUTOCRACIES := ["personalist_dictatorship", "military_junta", "one_party_state", "monarchy"]

var sim: Simulation
var data: DataRegistry
var holds: HoldSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func _service() -> ServiceState:
	return sim.session.service


func _rival_power(country: Country) -> Country:
	for c: Country in sim.session.world.countries.values():
		if c.is_superpower and c.bloc != country.bloc and c.id != country.id:
			return c
	return null


## The aims that fit a country now, most pressing first.
func choose(country: Country) -> Array[String]:
	var result: Array[String] = []
	if country.stability < 45:
		result.append("restore_order")
	if AUTOCRACIES.has(country.regime_type):
		result.append("regime_survives")
	if country.is_superpower:
		result.append("keep_the_peace")
	if _rival_power(country) != null:
		result.append("know_the_rival")
	if country.bloc == "non_aligned" or country.bloc == "":
		result.append("clean_house")
	result.append("friends_abroad")
	result.append("clean_house")
	var unique: Array[String] = []
	for id in result:
		if not unique.has(id) and unique.size() < MAX_AIMS:
			unique.append(id)
	return unique


func aims_of(country_id: String) -> Array:
	if not _service().aims.has(country_id):
		var country := sim.session.world.get_country(country_id)
		if country == null:
			return []
		_service().aims[country_id] = choose(country)
	return _service().aims[country_id]


## Sets the home country's aims anew and remembers where things stood.
func set_home_aims(announce: bool = true) -> void:
	var home := sim.session.world.home_country()
	_service().aims[home.id] = choose(home)
	var situation: int = int(_service().aim_results.get("situation", -1))
	_service().aim_results = {"set": sim.session.tick, "leader": home.leader_id, "stability": home.stability, "met": {}, "situation": situation}
	if announce:
		var names: Array[String] = []
		for id in _service().aims[home.id]:
			names.append(str(data.get_entry("national_aims", id).get("name", id)))
		var report := sim.session.knowledge.add_report(sim.session.tick, home.leader_id, "The government's aims",
				"The government has set out what it wants for the country: %s. The service will be judged by them at every review." % "; ".join(names).to_lower(),
				{"kind": "order", "stamp": "AIMS"})
		report_received.emit(report)


func on_month(_sim: Simulation) -> void:
	var home := sim.session.world.home_country()
	if not _service().aims.has(home.id):
		set_home_aims()
	elif sim.session.tick - int(_service().aim_results.get("set", 0)) >= REVISE_DAYS * GameSession.HOURS_PER_DAY:
		set_home_aims()


func is_met(aim_id: String) -> bool:
	var session := sim.session
	var world := session.world
	var home := world.home_country()
	var r := _service().aim_results
	match aim_id:
		"regime_survives":
			return home.leader_id == str(r.get("leader", home.leader_id))
		"restore_order":
			return home.stability >= 55 or home.stability >= int(r.get("stability", 100)) + 5
		"know_the_rival":
			var rival := _rival_power(home)
			if rival == null:
				return true
			for s: Dictionary in session.stations.get("stations", {}).values():
				if s["country_id"] == rival.id:
					return true
			for s in _service().active_sources():
				if s["country_id"] == rival.id and s["rank"] != "contact":
					return true
			return false
		"friends_abroad":
			if holds == null:
				return false
			for id in _service().holds:
				var c := world.get_character(str(id))
				if c != null and c.country_id != home.id and holds.hold(c) >= 40 and Influence.of(c, data, session) >= 40:
					return true
			return false
		"clean_house":
			for c in world.characters_in(home.id):
				if c.status == "active" and session.knowledge.suspicion(c.id, "foreign_agent") >= 0.5:
					return false
			return true
		"keep_the_peace":
			for id in _service().escalation:
				if int(_service().escalation[id].get("shown", 0)) > 3:
					return false
			return true
	return false


## At a review: {"change": int, "lines": [String]}.
func check() -> Dictionary:
	var home := sim.session.world.home_country()
	var lines: Array[String] = []
	var change := 0
	var met_now := {}
	for id in aims_of(home.id):
		var name := str(data.get_entry("national_aims", id).get("name", id))
		var ok := is_met(str(id))
		met_now[id] = ok
		if ok:
			change += TRUST_MET
			lines.append("National aim met: %s." % name.to_lower())
		else:
			change -= TRUST_MISSED
			lines.append("National aim not met: %s." % name.to_lower())
	_service().aim_results["met"] = met_now
	_service().aim_results["leader"] = home.leader_id
	return {"change": change, "lines": lines}


## For briefs and the agency file: "keep the government in power (met)".
func describe(country_id: String) -> String:
	var parts: Array[String] = []
	var home := country_id == sim.session.world.home_country_id
	for id in aims_of(country_id):
		var name := str(data.get_entry("national_aims", id).get("name", id)).to_lower()
		if home:
			name += " (%s)" % ("met so far" if is_met(str(id)) else "not met yet")
		parts.append(name)
	return "; ".join(parts)
