class_name SectionSystem
extends RefCounted
## Intelligence SECTIONS (GDD section 15b): the agency's teams in the field.
##
## A section is a Section Chief (a character with the hidden skills analysis,
## tradecraft, management and nerve) and his officers. It is always in one
## PROVINCE of the map. The player orders it to another province; it is not
## moved step by step but simply arrives there after a journey of some days,
## longer for far places and across borders.
##
## In its province a section carries out a MISSION, an open-ended task rather
## than a quota:
##   - counter_intelligence: hunt for foreign agents and plotters, make signs
##     easier to notice and false leads harder to plant; abroad it shields our
##     station there;
##   - investigation: work the country for leads and reports on its people, or
##     focus on one chosen person.
## Arrests that follow are a bonus, not the goal.
##
## The longer a section stays in a province, the better it knows it
## (FAMILIARITY, 0-100): contacts, informers, routines. Moving starts again
## (half is kept within the same country). It works best in a country's
## capital, where the people who matter are, and better where we have a
## station (StationSystem): the station's informers feed it.
##
## Section Chiefs live their own lives: they may embezzle, resign, or defect when
## posted with a hostile power; the section then runs under a DEPUTY, weaker,
## until a new chief is appointed. Abroad a section may be EXPOSED and sent
## home. Saved state: GameSession.sections (a Dictionary).

signal sections_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const MISSIONS := ["counter_intelligence", "investigation", "none"]
const CANDIDATES := 3
## Raising a new section and keeping it (thousands).
const RAISE_COST := 60
const UPKEEP := 8
const DEPUTY_FACTOR := 0.5
const FAMILIARITY_MAX := 100.0
const STARTING_FAMILIARITY := 40.0
## Days of travel: 1 + distance x DAYS_PER_DISTANCE (+ BORDER_DAYS abroad);
## distance in map widths, so across the whole world is about two weeks.
const DAYS_PER_DISTANCE := 7.0
const BORDER_DAYS := 1
## Outside the capital the national figures are far away.
const PROVINCE_FACTOR := 0.55
const LEAD_DISCOUNT := 0.5
const BASE_EXPOSURE := 0.0015
const TRUST_EXPOSED := -3

## COVER (GDD section 22): a section cannot simply walk into a hostile country.
## diplomatic: attached to our embassy (needs our station there): no delay, but
##             the host watches embassies closely; exposed = expelled.
## commercial: a trade delegation: some days and money to arrange; exposed = expelled.
## illegal:    false identities: long and dear to arrange, very hard to spot; but
##             exposed = the chief is arrested and the host turns on us for a year.
const COVERS := ["diplomatic", "commercial", "illegal"]
const COVER_DAYS := {"diplomatic": 0, "commercial": 10, "illegal": 25}
const COVER_COST := {"diplomatic": 0, "commercial": 30, "illegal": 60}
const COVER_EXPOSURE := {"": 1.0, "diplomatic": 1.3, "commercial": 1.0, "illegal": 0.5}
const TRUST_ILLEGAL_CAUGHT := -5
## CENTRES OF GRAVITY: outside the capital, a province on the border with a
## hostile country is where agents cross, a centre of gravity for counter-intelligence.
const BORDER_CI_FACTOR := 0.9

var sim: Simulation
var data: DataRegistry
var map: MapData
## Set by GameState.
var opportunities: OpportunitySystem = null
var stations: StationSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry, p_map: MapData) -> void:
	sim = p_sim
	data = p_data
	map = p_map


## {"sections": {id: section}, "next_id": int, "candidates": [character ids]}
## section: {id, name, chief_id ("" = a deputy), region, country_id, destination (-1 or a
##           region), arrives (tick), mission, target_id, familiarity, since (tick),
##           embezzling (hidden), log: [strings]}
func _s() -> Dictionary:
	var st := sim.session.sections
	if st.is_empty():
		st.merge({"sections": {}, "next_id": 1, "candidates": []})
	return st


func all_sections() -> Array:
	return _s()["sections"].values()


func get_section(id: int) -> Dictionary:
	return _s()["sections"].get(str(id), {})


func sections_in(country_id: String) -> Array:
	return all_sections().filter(func(s: Dictionary) -> bool: return s["country_id"] == country_id and not travelling(s))


func travelling(section: Dictionary) -> bool:
	return int(section["destination"]) >= 0


func candidates() -> Array:
	return _s()["candidates"]


# --- Geography ------------------------------------------------------------------

## The country holding a province ("" for none).
func country_of_region(region_index: int) -> String:
	for c: Country in sim.session.world.countries.values():
		if c.map_indices.has(region_index):
			return c.id
	return ""


func region_name(region_index: int) -> String:
	var r := map.region(region_index) if map != null else {}
	return str(r.get("name", "province %d" % region_index))


## Days to travel between two provinces.
func travel_days(from_region: int, to_region: int) -> int:
	if from_region == to_region:
		return 0
	var a := map.region(from_region) if map != null else {}
	var b := map.region(to_region) if map != null else {}
	var distance := 0.5
	if not a.is_empty() and not b.is_empty():
		var aspect := float(map.width) / float(map.height) if map.height > 0 else 2.0
		var dx := (float(b["label"][0]) - float(a["label"][0])) * aspect
		var dy := float(b["label"][1]) - float(a["label"][1])
		distance = sqrt(dx * dx + dy * dy) / aspect
	var days := 1 + int(floor(distance * DAYS_PER_DISTANCE * 2.0))
	if country_of_region(from_region) != country_of_region(to_region):
		days += BORDER_DAYS
	return days


# --- Raising sections and appointing chiefs -------------------------------------

## Offers new Section Chief candidates (replacing earlier ones nobody took).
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
	sections_changed.emit()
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


func raise_blocker(chief_id: String) -> String:
	if not candidates().has(chief_id):
		return "Choose a Section Chief."
	if RAISE_COST > sim.session.service.money:
		return "Not enough money."
	return ""


## Raises a new section under a candidate; it starts at the home capital.
func raise_section(chief_id: String) -> Dictionary:
	if raise_blocker(chief_id) != "":
		return {}
	sim.session.service.money -= RAISE_COST
	var home := sim.session.world.home_country()
	var section := _new_section(home.map_index, home.id, 0.0)
	_assign(section, chief_id)
	_log(section, "Section raised in %s." % home.capital)
	sections_changed.emit()
	resources_changed.emit()
	return section


## Every game begins with one section already at work at home, in the capital,
## counter-intelligence its task, and the capital partly known to it. Free.
func found_starting_section() -> Dictionary:
	var world := sim.session.world
	var home := world.home_country()
	if not all_sections().is_empty() or home == null:
		return {}
	offer_candidates()
	var chief_id := str(candidates()[0])
	var section := _new_section(home.map_index, home.id, STARTING_FAMILIARITY)
	section["mission"] = "counter_intelligence"
	_assign(section, chief_id)
	_log(section, "Already at work in %s when the agency was founded." % home.capital)
	sections_changed.emit()
	return section


func _new_section(region: int, country_id: String, familiarity: float) -> Dictionary:
	var st := _s()
	var id := int(st["next_id"])
	st["next_id"] = id + 1
	var section := {"id": id, "name": "%s Section" % _ordinal(id), "chief_id": "", "region": region,
			"country_id": country_id, "destination": -1, "arrives": 0, "mission": "none", "target_id": "",
			"familiarity": familiarity, "since": sim.session.tick, "embezzling": false, "log": []}
	st["sections"][str(id)] = section
	return section


static func _ordinal(n: int) -> String:
	var suffix := "th"
	if n % 100 < 11 or n % 100 > 13:
		suffix = ["th", "st", "nd", "rd", "th", "th", "th", "th", "th", "th"][n % 10]
	return "%d%s" % [n, suffix]


func _assign(section: Dictionary, chief_id: String) -> void:
	var world := sim.session.world
	if candidates().has(chief_id):
		candidates().erase(chief_id)
		for other in candidates():
			world.characters.erase(str(other))
		_s()["candidates"] = []
	var c := world.get_character(chief_id)
	c.status = "active"
	section["chief_id"] = chief_id
	section["embezzling"] = false
	_log(section, "%s takes command." % c.display_name())


## A new chief for a section run by its deputy.
func appoint_chief(section_id: int, chief_id: String) -> bool:
	var section := get_section(section_id)
	if section.is_empty() or section["chief_id"] != "" or not candidates().has(chief_id):
		return false
	_assign(section, chief_id)
	sections_changed.emit()
	return true


func disband(section_id: int) -> void:
	var section := get_section(section_id)
	if section.is_empty():
		return
	var c := _chief(section)
	if c != null:
		c.status = "retired"
	_s()["sections"].erase(str(section_id))
	sections_changed.emit()


# --- Orders -----------------------------------------------------------------------

## Sends a section to a province; it arrives after travel_days. Returns the days
## (-1 if it cannot go).
func order_move(section_id: int, region_index: int) -> int:
	var section := get_section(section_id)
	if section.is_empty() or map == null or map.region(region_index).is_empty() or country_of_region(region_index) == "":
		return -1
	var from := int(section["region"])
	if region_index == from and not travelling(section):
		return 0
	var country_id := country_of_region(region_index)
	var cover := cover_for(section, country_id)
	var same_cover: bool = country_id == section["country_id"] and cover == str(section.get("cover", ""))
	var cost := 0 if same_cover else int(COVER_COST.get(cover, 0))
	if cost > sim.session.service.money:
		return -1
	sim.session.service.money -= cost
	var days := journey_days(section, region_index)
	section["destination"] = region_index
	section["arrives"] = sim.session.tick + days * GameSession.HOURS_PER_DAY
	section["pending_cover"] = cover
	_log(section, "Ordered to %s%s; expected in %d day%s." % [region_name(region_index),
			" under %s cover" % cover if cover != "" else "", days, "" if days == 1 else "s"])
	if cost > 0:
		resources_changed.emit()
	sections_changed.emit()
	return days


## Calls off a journey: the section stays where it was, knowing it as before.
func cancel_move(section_id: int) -> void:
	var section := get_section(section_id)
	if section.is_empty() or not travelling(section):
		return
	section["destination"] = -1
	_log(section, "Journey called off.")
	sections_changed.emit()


func set_mission(section_id: int, mission: String, target_id: String = "") -> bool:
	var section := get_section(section_id)
	if section.is_empty() or not MISSIONS.has(mission):
		return false
	if target_id != "" and (mission != "investigation" or sim.session.world.get_character(target_id) == null):
		return false
	section["mission"] = mission
	section["target_id"] = target_id
	var what := mission_words(mission)
	if target_id != "":
		what += " of " + sim.session.world.get_character(target_id).display_name()
	_log(section, "New mission: %s." % what)
	sections_changed.emit()
	return true


static func mission_words(mission: String) -> String:
	match mission:
		"counter_intelligence":
			return "counter-intelligence"
		"investigation":
			return "investigation"
	return "standing by"


# --- Each day, week and month -----------------------------------------------------

func on_day(_sim: Simulation) -> void:
	for section in all_sections():
		if travelling(section) and sim.session.tick >= int(section["arrives"]):
			_arrive(section)
	if sim.session.weekday() == 0:
		for section in all_sections().duplicate():
			if not travelling(section):
				_weekly(section)


func on_month(_sim: Simulation) -> void:
	for section in all_sections().duplicate():
		_monthly(section)
	sections_changed.emit()


func _arrive(section: Dictionary) -> void:
	var to := int(section["destination"])
	var country := country_of_region(to)
	# Within the same country half of what it knew carries over; abroad, nothing.
	section["familiarity"] = float(section["familiarity"]) * 0.5 if country == section["country_id"] else 0.0
	section["region"] = to
	section["country_id"] = country
	section["cover"] = str(section.get("pending_cover", ""))
	section.erase("pending_cover")
	section["destination"] = -1
	section["since"] = sim.session.tick
	_log(section, "Arrived in %s." % region_name(to))
	sections_changed.emit()


# --- Cover and centres of gravity -------------------------------------------------

## A country where our people cannot simply turn up: the other bloc, our old
## enemy, or a service fighting us.
func is_hostile(country_id: String) -> bool:
	var world := sim.session.world
	if country_id == world.home_country_id or country_id == "":
		return false
	var c := world.get_country(country_id)
	var home := world.home_country()
	if c == null:
		return false
	if country_id == str(sim.session.profile.get("enemy_id", "")):
		return true
	if opportunities != null and opportunities.in_fight(country_id):
		return true
	return c.bloc != home.bloc and c.bloc != "non_aligned" and home.bloc != "non_aligned" and c.bloc != "" and home.bloc != ""


## The cover a section would use in a country: "" where none is needed. The
## section's preferred cover; diplomatic needs our station there, otherwise commercial.
func cover_for(section: Dictionary, country_id: String) -> String:
	if not is_hostile(country_id):
		return ""
	var preferred := str(section.get("cover_choice", "diplomatic"))
	if preferred == "diplomatic" and (stations == null or stations.station_in(country_id).is_empty()):
		return "commercial"
	return preferred


func set_cover_choice(section_id: int, cover: String) -> void:
	var section := get_section(section_id)
	if not section.is_empty() and COVERS.has(cover):
		section["cover_choice"] = cover
		sections_changed.emit()


## Travel plus the time to arrange cover.
func journey_days(section: Dictionary, region_index: int) -> int:
	var days := travel_days(int(section["region"]), region_index)
	var country_id := country_of_region(region_index)
	var cover := cover_for(section, country_id)
	if cover != "" and not (country_id == section["country_id"] and cover == str(section.get("cover", ""))):
		days += int(COVER_DAYS[cover])
	return days


static func cover_words(cover: String) -> String:
	match cover:
		"diplomatic":
			return "diplomatic cover (our embassy)"
		"commercial":
			return "commercial cover (a trade delegation)"
		"illegal":
			return "false identities"
	return "no cover needed"


## Why this province matters for this mission even though it is not the capital, or "".
func centre_of_gravity(region_index: int, mission: String) -> String:
	if map == null or mission != "counter_intelligence":
		return ""
	var own := country_of_region(region_index)
	for n in map.region(region_index).get("neighbours", []):
		var other := country_of_region(int(n))
		if other != "" and other != own and is_hostile(other):
			return "on the border with %s, where agents cross" % sim.session.world.get_country(other).name
	return ""


func _chief(section: Dictionary) -> Character:
	return sim.session.world.get_character(str(section["chief_id"]))


## How well the section does a kind of work, 0..~1.2. The chief's skills (a deputy
## is weaker), how well it knows the province, being in the capital, our station.
func effectiveness(section: Dictionary, skill: String) -> float:
	var c := _chief(section)
	var ability := 0.6 * DEPUTY_FACTOR + 0.05   # a deputy: about half a good chief
	if c != null:
		ability = 0.25 + (0.6 * c.get_attribute(skill) + 0.4 * c.get_attribute("tradecraft")) / 130.0
	var known := 0.4 + 0.6 * float(section["familiarity"]) / FAMILIARITY_MAX
	var country := sim.session.world.get_country(section["country_id"])
	var place := 1.0 if country != null and country.map_index == int(section["region"]) else PROVINCE_FACTOR
	if place < 1.0 and skill == "analysis" and centre_of_gravity(int(section["region"]), str(section["mission"])) != "":
		place = BORDER_CI_FACTOR
	var base := 1.0
	if stations != null:
		var st := stations.station_in(section["country_id"])
		if not st.is_empty():
			base += float(st["network"]) / 200.0
	return ability * known * place * base


func _host_security(section: Dictionary) -> float:
	if section["country_id"] == sim.session.world.home_country_id:
		return 20.0
	var country := sim.session.world.get_country(section["country_id"])
	return float(country.counterintel_strength) if country != null else 50.0


## How much our counter-intelligence covers a country, 0..0.6: noticing signs is
## easier, hostile services plant fewer false leads, our station there is safer.
func ci_cover(country_id: String) -> float:
	var cover := 0.0
	for s in sections_in(country_id):
		if s["mission"] == "counter_intelligence":
			cover += 0.35 * effectiveness(s, "analysis")
	return clampf(cover, 0.0, 0.6)


func _weekly(section: Dictionary) -> void:
	match str(section["mission"]):
		"counter_intelligence":
			_counter_intelligence(section)
		"investigation":
			_investigate(section)
	_exposure(section)


## People of the country who are of interest: foreign agents, and those in a
## plot (with its sponsor, if any).
func _hidden_threats(country_id: String) -> Array:
	var result := []
	var actors := sim.session.actors
	for c: Character in sim.session.world.characters_in(country_id):
		if c.status != "active" or c.id == sim.session.world.player_character_id:
			continue
		var plan: Dictionary = actors.plan_involving(c.id) if actors != null else {}
		if c.secret_employer != "":
			result.append({"character": c, "kind": "embassy_contact", "foreign_id": c.secret_employer})
		elif not plan.is_empty():
			var sponsor := str(plan.get("sponsor_id", ""))
			result.append({"character": c, "kind": "unusual_payments" if sponsor != "" else "night_meetings", "foreign_id": sponsor})
	return result


## Counter-intelligence: a sweep for foreign agents and plotters. At home a find
## becomes a lead (a sign to follow up); abroad, it only protects our people.
func _counter_intelligence(section: Dictionary) -> void:
	if opportunities == null or section["country_id"] != sim.session.world.home_country_id:
		return
	var rng := sim.session.rng
	var threats := _hidden_threats(section["country_id"])
	if threats.is_empty():
		return
	var chance := 0.12 * effectiveness(section, "analysis") * sim.session.mod("notice_mult", 1.0)
	if not rng.chance(clampf(chance, 0.0, 0.5)):
		return
	var found: Dictionary = rng.pick(threats)
	var c: Character = found["character"]
	if c.has_trait("cunning") or c.has_trait("cautious"):
		if not rng.chance(0.5):
			return
	var o := opportunities.notice_sign(str(found["kind"]), c.id, str(found["foreign_id"]))
	if not o.is_empty():
		o["section_id"] = int(section["id"])
		o["source"] = "our %s (counter-intelligence)" % section["name"]
		_log(section, "Picked up signs around %s." % c.display_name())


## Investigation: leads on people in the country, or a close look at one person.
func _investigate(section: Dictionary) -> void:
	var session := sim.session
	var rng := session.rng
	var eff := effectiveness(section, "analysis")
	var target := session.world.get_character(str(section["target_id"]))
	if target != null and target.status == "active":
		_observe(section, target, eff, 2)
		# A close look may turn up what he hides.
		for t in _hidden_threats(target.country_id):
			if t["character"] == target and opportunities != null and rng.chance(clampf(0.15 * eff, 0.0, 0.4)):
				var o := opportunities.notice_sign(str(t["kind"]), target.id, str(t["foreign_id"]))
				if not o.is_empty():
					o["section_id"] = int(section["id"])
					o["source"] = "our %s (investigation)" % section["name"]
		return
	if target != null:   # the person is gone: back to the whole country
		section["target_id"] = ""
	var people := session.world.characters_in(section["country_id"]).filter(func(c: Character) -> bool:
		return c.status == "active" and c.id != session.world.player_character_id and c.role != "section_chief")
	if people.is_empty():
		return
	var person: Character = rng.pick(people)
	if rng.chance(0.5):
		_observe(section, person, eff, 1)
	if opportunities != null and rng.chance(clampf(0.16 * eff, 0.0, 0.4)):
		var templates := data.get_all("opportunities").filter(func(t: Dictionary) -> bool:
			return float(t.get("weight", 0)) > 0.0 and t.get("trace", []).is_empty() and str(t.get("targets", "any")) != "foreign")
		if not templates.is_empty():
			var o := opportunities.create(str(rng.pick(templates)["id"]), person.id)
			if not o.is_empty():
				o["section_id"] = int(section["id"])
				o["source"] = "our %s" % section["name"]
				o["cost"]["money"] = ceili(int(o["cost"]["money"]) * LEAD_DISCOUNT)


func _observe(section: Dictionary, target: Character, eff: float, count: int) -> void:
	var session := sim.session
	var rng := session.rng
	var attrs := data.get_all("character_attributes").filter(func(a: Dictionary) -> bool: return target.has_attribute(str(a["id"])))
	if attrs.is_empty():
		return
	var observed: Array[String] = []
	for i in count:
		var attribute: Dictionary = rng.pick(attrs)
		var sd := OpportunitySystem.noise_sd(attribute) / maxf(eff, 0.2) * session.mod("noise_mult", 1.0)
		session.knowledge.observe(target.id, attribute, float(target.get_attribute(str(attribute["id"]))) + rng.rand_normal(0.0, sd), sd)
		observed.append(str(attribute["name"]))
	var report := session.knowledge.add_report(session.tick, target.id, "%s: %s" % [section["name"], target.display_name()],
			"Source: our %s in %s.\nObservations on: %s." % [section["name"], region_name(int(section["region"])), ", ".join(observed)],
			{"section_id": int(section["id"]), "observed": []})
	report_received.emit(report)


## Abroad, a section may be found out: its people are expelled and it comes home.
func _exposure(section: Dictionary) -> void:
	var session := sim.session
	if section["country_id"] == session.world.home_country_id:
		return
	var c := _chief(section)
	var carelessness := 1.2 if c == null else 1.3 - (0.6 * c.get_attribute("tradecraft") + 0.4 * c.get_attribute("nerve")) / 100.0
	var chance := BASE_EXPOSURE * (_host_security(section) / 50.0) * carelessness
	if section["mission"] == "investigation":
		chance *= 1.5   # asking questions is noticed
	chance *= float(COVER_EXPOSURE.get(str(section.get("cover", "")), 1.0))
	if not session.rng.chance(chance):
		return
	var country := session.world.get_country(section["country_id"])
	var home := session.world.home_country()
	var illegal := str(section.get("cover", "")) == "illegal"
	session.service.trust = clampi(session.service.trust + (TRUST_ILLEGAL_CAUGHT if illegal else TRUST_EXPOSED), 0, 100)
	if opportunities != null:
		opportunities.start_fight(country.id, 365 if illegal else 180, "exposing our %s in %s" % [section["name"], country.name])
	if illegal and c != null:
		c.status = "arrested"
		CaptiveSystem.lost_abroad(session.service, c.id, country.id, session.tick, "officer")
		section["chief_id"] = ""
	section["cover"] = ""
	section["region"] = home.map_index
	section["country_id"] = home.id
	section["familiarity"] = 0.0
	section["since"] = session.tick
	section["mission"] = "none"
	section["target_id"] = ""
	var text := "%s's security service has exposed our %s. Its officers have been expelled and are on their way home; the government is displeased." % [country.name, section["name"]]
	if illegal:
		text = "%s's security service has exposed our %s, which was there under false identities. %s has been arrested; the others escaped home. The government is furious." % [country.name, section["name"], c.display_name() if c != null else "Its chief"]
	_log(section, text)
	var report := session.knowledge.add_report(session.tick, c.id if c != null else "", "Our %s exposed in %s" % [section["name"], country.name],
			text, {"kind": "news", "map_index": country.map_index})
	report_received.emit(report)
	sections_changed.emit()
	resources_changed.emit()


const CHIEF_GROWTH_CHANCE := 0.25


func _monthly(section: Dictionary) -> void:
	var session := sim.session
	var c := _chief(section)
	if session.service.money >= UPKEEP:
		session.service.money -= UPKEEP
	else:
		section["familiarity"] = maxf(float(section["familiarity"]) - 10.0, 0.0)
		_log(section, "Unpaid: contacts go cold.")
	if bool(section.get("embezzling", false)):
		session.service.money = maxi(session.service.money - ceili(UPKEEP * 0.5), 0)
	if not travelling(section):
		var manage := 0.5 if c == null else 0.4 + c.get_attribute("management") / 100.0
		var growth := (4.0 + 8.0 * manage) * (1.0 - _host_security(section) / 150.0)
		section["familiarity"] = minf(float(section["familiarity"]) + growth, FAMILIARITY_MAX)
	if c != null:
		# A chief in the field grows by doing: a point of tradecraft now and then.
		if not travelling(section) and c.get_attribute("tradecraft") < 90 and session.rng.chance(CHIEF_GROWTH_CHANCE):
			c.attributes["tradecraft"] = c.get_attribute("tradecraft") + 1
		_learn_about_chief(c)
		_chief_life(section, c)


## The agency learns what its Section Chief is worth from his results.
func _learn_about_chief(c: Character) -> void:
	for id in ["tradecraft", "management", "analysis", "nerve"]:
		var a := data.get_entry("character_attributes", id)
		if not a.is_empty() and c.has_attribute(id):
			sim.session.knowledge.observe(c.id, a, c.get_attribute(id) + sim.session.rng.rand_normal(0.0, 22.0), 22.0)


## The chief's own life: he may embezzle, defect or resign.
func _chief_life(section: Dictionary, c: Character) -> void:
	var session := sim.session
	var rng := session.rng
	var country := session.world.get_country(section["country_id"])
	var hostile := country != null and country.is_superpower and country.bloc != session.world.home_country().bloc
	var months := float(session.tick - int(section["since"])) / (24.0 * 30.0)
	if not section["embezzling"] and (c.has_trait("greedy") or c.has_trait("corrupt") or c.get_attribute("bribe_susceptibility") > 70) \
			and rng.chance(0.04):
		section["embezzling"] = true
		_log(section, "(hidden) The chief has begun to skim the section's funds.")
	if hostile and Motives.espionage_readiness(c) >= Motives.ESPIONAGE_READINESS and rng.chance(0.05):
		_leaves(section, c, "defected", "%s has defected to %s. His deputy has the section, and everything he knew is compromised." % [c.display_name(), country.name])
		session.service.trust = clampi(session.service.trust - 6, 0, 100)
		section["familiarity"] = 0.0
		return
	var resign := 0.004 * months / 12.0 + (0.01 if c.get_attribute("ambition") > 75 else 0.0)
	if rng.chance(resign):
		_leaves(section, c, "retired", "%s has resigned from the service. His deputy commands the section." % c.display_name())


func _leaves(section: Dictionary, c: Character, status: String, text: String) -> void:
	c.status = status
	section["chief_id"] = ""
	section["embezzling"] = false
	_log(section, text)
	var country := sim.session.world.get_country(section["country_id"])
	var report := sim.session.knowledge.add_report(sim.session.tick, c.id, "%s: chief gone" % section["name"], text,
			{"kind": "news", "map_index": country.map_index if country != null else 0})
	report_received.emit(report)


func _log(section: Dictionary, text: String) -> void:
	section["log"].append("%s: %s" % [sim.session.date.format_iso(), text])
	if section["log"].size() > 20:
		section["log"].pop_front()


# --- Words for the player --------------------------------------------------------

static func familiarity_words(familiarity: float) -> String:
	if familiarity < 15.0:
		return "new here"
	if familiarity < 40.0:
		return "finding its feet"
	if familiarity < 70.0:
		return "knows the place"
	return "at home here"


## One line on where the section is and what it does.
func status_line(section: Dictionary) -> String:
	var where := region_name(int(section["region"]))
	if travelling(section):
		var days := ceili(float(int(section["arrives"]) - sim.session.tick) / GameSession.HOURS_PER_DAY)
		return "on the way to %s (%d day%s)" % [region_name(int(section["destination"])), days, "" if days == 1 else "s"]
	var what := mission_words(str(section["mission"]))
	var target := sim.session.world.get_character(str(section["target_id"]))
	if target != null:
		what += " of " + target.display_name()
	var cover := str(section.get("cover", ""))
	return "%s in %s; %s%s" % [what.capitalize() if what == what.to_lower() else what, where, familiarity_words(float(section["familiarity"])),
			"; under %s" % cover_words(cover) if cover != "" else ""]
