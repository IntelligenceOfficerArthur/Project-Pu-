extends "res://tests/test_case.gd"
## Human sources abroad: the ladder, grading, dangles, the barium meal, ways out.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, sources, stations, opportunities]
func _game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	var sim := Simulation.new(session)
	var opportunities := OpportunitySystem.new(sim, registry)
	sim.add_system(opportunities)
	var stations := StationSystem.new(sim, registry)
	sim.add_system(stations)
	stations.opportunities = opportunities
	opportunities.stations = stations
	var sources := SourceSystem.new(sim, registry)
	sources.stations = stations
	sources.opportunities = opportunities
	sim.add_system(sources)
	session.service.money = 5000
	return [session, sim, sources, stations, opportunities]


func _abroad(session: GameSession) -> Country:
	for c: Country in session.world.countries.values():
		if c.id != session.world.home_country_id and not c.is_superpower and not session.world.characters_in(c.id).is_empty():
			return c
	return null


func _person_in(session: GameSession, country: Country) -> Character:
	for c in session.world.characters_in(country.id):
		if c.status == "active" and c.id != country.leader_id:
			return c
	return null


## A source already recruited (skipping the pitch's dice).
func _recruited(g: Array) -> Dictionary:
	var session: GameSession = g[0]
	var sources: SourceSystem = g[2]
	var country := _abroad(session)
	(g[3] as StationSystem).open_station(country.id, 2, 5)
	var s := sources.cultivate(_person_in(session, country))
	sources._promote_to_source(s, session.world.get_character(s["character_id"]))
	return s


func test_cultivating_needs_someone_there() -> void:
	var g := _game(1)
	var session: GameSession = g[0]
	var sources: SourceSystem = g[2]
	var country := _abroad(session)
	var person := _person_in(session, country)
	assert_ne(sources.cultivate_blocker(person), "", "no station, no section: nobody to meet them")
	(g[3] as StationSystem).open_station(country.id, 2, 5)
	assert_eq(sources.cultivate_blocker(person), "")
	var money := session.service.money
	var s := sources.cultivate(person)
	assert_eq(s["rank"], "contact")
	assert_true(session.service.money < money, "costs money")
	assert_true(session.service.field_man_hours() >= 2, "officers meet the contact")
	assert_ne(sources.cultivate_blocker(person), "", "only once")
	var home_person := session.world.characters_in(session.world.home_country_id)[0]
	assert_ne(sources.cultivate_blocker(home_person), "", "not at home")


func test_a_contact_is_pitched_after_some_months() -> void:
	var g := _game(2)
	var session: GameSession = g[0]
	var sources: SourceSystem = g[2]
	var country := _abroad(session)
	(g[3] as StationSystem).open_station(country.id, 3, 5)
	var s := sources.cultivate(_person_in(session, country))
	for i in 12:
		if s["rank"] != "contact" or s["status"] != "active":
			break
		(g[1] as Simulation).advance(24 * 31)
	assert_true(s["rank"] == "source" or s["status"] == "dropped", "accepted or refused within a year")


func test_sources_report_grow_exposed_and_get_promoted() -> void:
	var g := _game(3)
	var session: GameSession = g[0]
	var sources: SourceSystem = g[2]
	var s := _recruited(g)
	s["months"] = SourceSystem.PROMOTE_MONTHS
	s["loyalty"] = 80.0
	var reports := session.knowledge.reports.size()
	sources.on_month(g[1])
	assert_eq(s["rank"], "agent", "promoted after loyal months")
	assert_true(session.knowledge.reports.size() > reports, "it reports")
	assert_true(float(s["exposure"]) > 0.0, "and is a little more exposed")
	var graded := session.knowledge.reports.filter(func(r: Dictionary) -> bool: return int(r.get("source_id", 0)) == int(s["id"]) and str(r.get("grade", "")) != "")
	assert_false(graded.is_empty(), "reports are graded")
	assert_true(str(graded[-1]["grade"]).begins_with("F"), "a new source cannot be judged yet")


func test_an_exposed_source_is_arrested() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	var sources: SourceSystem = g[2]
	var s := _recruited(g)
	s["exposure"] = 99.5
	var trust := session.service.trust
	sources.on_month(g[1])
	assert_eq(s["status"], "lost")
	assert_eq(session.world.get_character(s["character_id"]).status, "arrested")
	assert_true(session.service.trust < trust)
	assert_true((g[4] as OpportunitySystem).in_fight(s["country_id"]), "their service turns on us")


func test_a_dangle_lies_and_the_barium_meal_catches_it() -> void:
	var g := _game(5)
	var session: GameSession = g[0]
	var sources: SourceSystem = g[2]
	var s := _recruited(g)
	s["dangle"] = true
	s["dangle_by"] = s["country_id"]
	# Snapshot every estimate in the country before the lies.
	var attrs := registry.get_all("character_attributes")
	var before := {}
	for c in session.world.characters_in(s["country_id"]):
		for a in attrs:
			before["%s/%s" % [c.id, a["id"]]] = session.knowledge.get_estimate(c.id, a)["mean"]
	for i in 3:
		sources._produce(s, session.world.get_character(s["character_id"]), 2)
	var lies := session.knowledge.reports.filter(func(r: Dictionary) -> bool: return int(r.get("source_id", 0)) == int(s["id"]) and r.get("planted", false))
	assert_false(lies.is_empty(), "a dangle's reports are planted")
	assert_true(sources.test_source(int(s["id"])))
	(g[1] as Simulation).advance(SourceSystem.TEST_DAYS * 24 + 1)
	assert_true(s["dangle_known"], "found out")
	assert_eq(s["status"], "dropped")
	for r in lies:
		assert_true(r.get("discredited", false), "its reports are struck off")
	var worst := 0.0
	for c in session.world.characters_in(s["country_id"]):
		for a in attrs:
			worst = maxf(worst, absf(float(session.knowledge.get_estimate(c.id, a)["mean"]) - float(before["%s/%s" % [c.id, a["id"]]])))
	assert_true(worst < 1.0, "its false observations are taken back (worst drift %.2f)" % worst)


func test_a_genuine_source_passes_the_test() -> void:
	var g := _game(6)
	var sources: SourceSystem = g[2]
	var s := _recruited(g)
	assert_eq(SourceSystem.reliability_letter(s), "F")
	assert_true(sources.test_source(int(s["id"])))
	(g[1] as Simulation).advance(SourceSystem.TEST_DAYS * 24 + 1)
	assert_eq(s["status"], "active")
	assert_eq(SourceSystem.reliability_letter(s), "C", "a passed test earns trust in the source")


func test_ways_out() -> void:
	var g := _game(7)
	var session: GameSession = g[0]
	var sources: SourceSystem = g[2]
	var s := _recruited(g)
	var c := session.world.get_character(s["character_id"])
	var reports := session.knowledge.reports.size()
	sources.burn(int(s["id"]))
	assert_eq(s["status"], "burned")
	assert_eq(c.status, "arrested", "a burned source is lost")
	assert_true(session.knowledge.reports.size() >= reports + 4, "after one last haul")

	var s2 := _recruited(g)
	assert_true(sources.exfiltrate(int(s2["id"])))
	(g[1] as Simulation).advance(SourceSystem.EXFIL_DAYS * 24 + 1)
	assert_true(s2["status"] in ["exfiltrated", "lost"])
	var c2 := session.world.get_character(s2["character_id"])
	assert_true(c2.status in ["resettled", "arrested"])

	var s3 := _recruited(g)
	sources.drop(int(s3["id"]))
	assert_eq(s3["status"], "dropped")
	assert_eq(session.service.active_sources().size(), 0)


func test_reexamining_a_dangle_report_exposes_the_source() -> void:
	var g := _game(8)
	var session: GameSession = g[0]
	var sources: SourceSystem = g[2]
	var actors := ActorSystem.new(g[1], registry)
	var actions := ActionSystem.new(g[1], registry, actors)
	actions.sources = sources
	var s := _recruited(g)
	s["dangle"] = true
	s["dangle_by"] = s["country_id"]
	sources._produce(s, session.world.get_character(s["character_id"]), 1)
	var r: Dictionary = session.knowledge.reports[-1]
	assert_eq(actions.report_blocker(r), "", "a source's report can be re-examined")
	actions._reexamine(int(r["id"]))
	assert_true(s["dangle_known"])
	assert_true(r.get("discredited", false))


func test_unobserve_reverses_observe() -> void:
	var k := Knowledge.new()
	var a := registry.get_entry("character_attributes", "courage")
	k.observe("x", a, 70.0, 10.0)
	var mid: Dictionary = k.get_estimate("x", a)
	k.observe("x", a, 10.0, 8.0)
	k.unobserve("x", a, 10.0, 8.0)
	var back: Dictionary = k.get_estimate("x", a)
	assert_true(absf(float(back["mean"]) - float(mid["mean"])) < 0.01)
	assert_true(absf(float(back["sd"]) - float(mid["sd"])) < 0.01)


func test_sources_survive_saving() -> void:
	var g := _game(9)
	var session: GameSession = g[0]
	_recruited(g)
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.service.active_sources().size(), 1)
	assert_eq(str(loaded.service.active_sources()[0]["rank"]), "source")
