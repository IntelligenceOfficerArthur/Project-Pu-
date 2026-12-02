extends "res://tests/test_case.gd"
## Intelligence stations and Section Chiefs (GDD section 15).

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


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
	session.service.money = 2000
	return [session, sim, stations]


func _abroad(session: GameSession) -> Country:
	for c: Country in session.world.countries.values():
		if c.id != session.world.home_country_id and not c.is_superpower:
			return c
	return null


func test_money_starts_at_half_a_million() -> void:
	assert_eq(ServiceState.START_MONEY, 500)
	assert_eq(ServiceText.millions(500), "0.50M")


func test_opening_a_station_posts_a_chief_and_costs_money() -> void:
	var g := _game(1)
	var session: GameSession = g[0]
	var stations: StationSystem = g[2]
	var ids := stations.offer_candidates()
	assert_eq(ids.size(), 3)
	var country := _abroad(session)
	var before := session.service.money
	var s := stations.open_station(country.id, 2, 7, ids[1])
	assert_false(s.is_empty())
	assert_eq(str(s["chief_id"]), ids[1])
	assert_true(session.service.money < before, "it costs money")
	assert_true(session.world.get_character(ids[0]) == null, "the other candidates go home")
	assert_true(stations.man_hours_in_use() > 0, "it ties up man-hours")


func test_the_network_grows_and_the_station_produces() -> void:
	var g := _game(2)
	var session: GameSession = g[0]
	var sim: Simulation = g[1]
	var stations: StationSystem = g[2]
	var country := session.world.home_country()
	var s := stations.open_station(country.id, 3, 8, stations.offer_candidates()[0])
	var reports_before := session.knowledge.reports.size()
	sim.advance(24 * 180)
	assert_true(float(s["network"]) > 20.0, "informers recruited over six months (%.0f)" % float(s["network"]))
	assert_true(session.knowledge.reports.size() > reports_before, "the station reports")


func test_a_deputy_runs_the_station_when_the_chief_is_recalled() -> void:
	var g := _game(3)
	var session: GameSession = g[0]
	var stations: StationSystem = g[2]
	var s := stations.open_station(_abroad(session).id, 1, 3, stations.offer_candidates()[0])
	var chief := str(s["chief_id"])
	assert_true(stations.recall(int(s["id"])))
	assert_eq(str(s["chief_id"]), "", "the deputy runs it")
	assert_true(stations.reserve().has(chief), "the chief waits at home")
	assert_true(stations.send_chief(int(s["id"]), chief), "and can be sent again")


func test_aggressive_large_stations_get_rolled_up_more() -> void:
	var quiet := 0
	var loud := 0
	for seed_value in range(10, 22):
		for loud_station in [false, true]:
			var g := _game(seed_value)
			var session: GameSession = g[0]
			var sim: Simulation = g[1]
			var stations: StationSystem = g[2]
			var country: Country = null
			for c: Country in session.world.countries.values():
				if c.is_superpower:
					country = c
			stations.open_station(country.id, 3 if loud_station else 1, 10 if loud_station else 1, stations.offer_candidates()[0])
			sim.advance(24 * 365 * 2)
			if stations.station_in(country.id).is_empty():
				if loud_station:
					loud += 1
				else:
					quiet += 1
	assert_true(loud > quiet, "large aggressive stations fall more often (%d vs %d)" % [loud, quiet])


func test_stations_survive_save_and_load() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	var stations: StationSystem = g[2]
	stations.open_station(_abroad(session).id, 2, 4, stations.offer_candidates()[2])
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.stations["stations"].size(), 1)


func test_the_agency_starts_with_one_section_at_home() -> void:
	var g := _game(5)
	var session: GameSession = g[0]
	var stations: StationSystem = g[2]
	var before := session.service.money
	var s := stations.found_starting_section()
	assert_false(s.is_empty(), "a section is at work from the start")
	assert_eq(s["country_id"], session.world.home_country_id, "in the home country")
	assert_eq(session.service.money, before, "free of charge")
	assert_true(float(s["network"]) > 0.0, "with part of its network already built")
	var chief := session.world.get_character(str(s["chief_id"]))
	assert_true(chief != null and chief.status == "active", "under a Section Chief")
	for skill in ["analysis", "tradecraft", "management", "nerve"]:
		assert_true(chief.attributes.has(skill), "the chief has %s" % skill)
	assert_true(stations.found_starting_section().is_empty(), "only once")


func test_a_new_game_has_the_starting_section() -> void:
	GameState.new_game(9)
	assert_eq(GameState.stations.all_stations().size(), 1)
	assert_eq(GameState.stations.all_stations()[0]["country_id"], GameState.session.world.home_country_id)
