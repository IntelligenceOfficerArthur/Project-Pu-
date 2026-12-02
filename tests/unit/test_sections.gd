extends "res://tests/test_case.gd"
## Intelligence sections: mobile teams under Section Chiefs (GDD section 15b).

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, sections, stations, opportunities]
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
	var sections := SectionSystem.new(sim, registry, map)
	sim.add_system(sections)
	stations.opportunities = opportunities
	stations.sections = sections
	sections.opportunities = opportunities
	sections.stations = stations
	opportunities.stations = stations
	opportunities.sections = sections
	session.service.money = 2000
	return [session, sim, sections, stations, opportunities]


func _far_province(session: GameSession, sections: SectionSystem) -> int:
	var home := session.world.home_country()
	var best := -1
	var best_days := -1
	for c: Country in session.world.countries.values():
		if c.id != home.id:
			var d := sections.travel_days(home.map_index, c.map_index)
			if d > best_days:
				best_days = d
				best = c.map_index
	return best


func test_the_agency_starts_with_one_section_at_home() -> void:
	var g := _game(5)
	var session: GameSession = g[0]
	var sections: SectionSystem = g[2]
	var before := session.service.money
	var s := sections.found_starting_section()
	assert_false(s.is_empty(), "a section is at work from the start")
	assert_eq(s["country_id"], session.world.home_country_id, "in the home country")
	assert_eq(int(s["region"]), session.world.home_country().map_index, "in the capital")
	assert_eq(s["mission"], "counter_intelligence")
	assert_eq(session.service.money, before, "free of charge")
	var chief := session.world.get_character(str(s["chief_id"]))
	assert_true(chief != null and chief.status == "active", "under a Section Chief")
	for skill in ["analysis", "tradecraft", "management", "nerve"]:
		assert_true(chief.attributes.has(skill), "the chief has %s" % skill)
	assert_true(sections.found_starting_section().is_empty(), "only once")


func test_a_new_game_has_the_starting_section_and_no_station() -> void:
	GameState.new_game(9)
	assert_eq(GameState.sections.all_sections().size(), 1)
	assert_eq(GameState.sections.all_sections()[0]["country_id"], GameState.session.world.home_country_id)
	assert_eq(GameState.stations.all_stations().size(), 0)


func test_travel_takes_longer_the_farther_it_goes() -> void:
	var g := _game(6)
	var session: GameSession = g[0]
	var sections: SectionSystem = g[2]
	var home := session.world.home_country()
	var near: int = int(sections.map.region(home.map_index)["neighbours"][0]) if not sections.map.region(home.map_index)["neighbours"].is_empty() else home.map_index
	var far := _far_province(session, sections)
	assert_true(sections.travel_days(home.map_index, near) <= 3, "next door: a day or so")
	assert_true(sections.travel_days(home.map_index, far) > sections.travel_days(home.map_index, near), "far away takes longer")
	assert_true(sections.travel_days(home.map_index, far) <= 20, "but never weeks and weeks")


func test_a_section_arrives_after_the_journey_not_before() -> void:
	var g := _game(7)
	var session: GameSession = g[0]
	var sim: Simulation = g[1]
	var sections: SectionSystem = g[2]
	var s := sections.found_starting_section()
	var far := _far_province(session, sections)
	var days := sections.order_move(int(s["id"]), far)
	assert_true(days > 1)
	assert_true(sections.travelling(s))
	sim.advance(24 * (days - 1))
	assert_true(sections.travelling(s), "still on the way the day before")
	sim.advance(24 * 2)
	assert_false(sections.travelling(s), "arrived")
	assert_eq(int(s["region"]), far)
	assert_eq(s["country_id"], sections.country_of_region(far), "now in that country")
	assert_eq(float(s["familiarity"]), 0.0, "a new country: it knows nobody yet")


func test_a_journey_can_be_called_off() -> void:
	var g := _game(8)
	var session: GameSession = g[0]
	var sections: SectionSystem = g[2]
	var s := sections.found_starting_section()
	var known := float(s["familiarity"])
	sections.order_move(int(s["id"]), _far_province(session, sections))
	sections.cancel_move(int(s["id"]))
	assert_false(sections.travelling(s))
	assert_eq(float(s["familiarity"]), known, "it stays and keeps what it knew")


func test_familiarity_grows_while_it_stays() -> void:
	var g := _game(9)
	var sim: Simulation = g[1]
	var sections: SectionSystem = g[2]
	var s := sections.found_starting_section()
	var before := float(s["familiarity"])
	sim.advance(24 * 120)
	assert_true(float(s["familiarity"]) > before + 10.0, "knows the place better (%.0f -> %.0f)" % [before, float(s["familiarity"])])


func test_counter_intelligence_finds_foreign_agents_at_home() -> void:
	var found := 0
	for seed_value in range(20, 26):
		var g := _game(seed_value)
		var session: GameSession = g[0]
		var sim: Simulation = g[1]
		var sections: SectionSystem = g[2]
		var s := sections.found_starting_section()
		# Plant two foreign agents in the home country.
		var foreign: Country = null
		for c: Country in session.world.countries.values():
			if c.id != session.world.home_country_id:
				foreign = c
				break
		var agents := []
		for c: Character in session.world.characters_in(session.world.home_country_id):
			if c.status == "active" and agents.size() < 2 and c.id != session.world.player_character_id:
				c.secret_employer = foreign.id
				agents.append(c.id)
		# Leads expire after a week, so count them as they appear.
		var hits := [0]
		var opportunities: OpportunitySystem = g[4]
		opportunities.opportunity_added.connect(func(o: Dictionary) -> void:
			if agents.has(str(o["target_id"])) and not o.get("planted", false):
				hits[0] += 1)
		sim.advance(24 * 180)
		if hits[0] > 0:
			found += 1
	assert_true(found >= 3, "counter-intelligence usually picks up foreign agents within six months (%d of 6 worlds)" % found)


func test_counter_intelligence_makes_planting_harder() -> void:
	var g := _game(10)
	var sections: SectionSystem = g[2]
	var session: GameSession = g[0]
	assert_eq(sections.ci_cover(session.world.home_country_id), 0.0, "no section, no cover")
	sections.found_starting_section()
	assert_true(sections.ci_cover(session.world.home_country_id) > 0.05, "a section on counter-intelligence covers the country")


func test_investigating_a_person_reports_on_him() -> void:
	var g := _game(11)
	var session: GameSession = g[0]
	var sim: Simulation = g[1]
	var sections: SectionSystem = g[2]
	var s := sections.found_starting_section()
	var target: Character = null
	for c: Character in session.world.characters_in(session.world.home_country_id):
		if c.status == "active" and c.id != session.world.player_character_id and c.role != "section_chief":
			target = c
			break
	assert_true(sections.set_mission(int(s["id"]), "investigation", target.id))
	sim.advance(24 * 30)
	var about := session.knowledge.reports.filter(func(r: Dictionary) -> bool: return str(r.get("subject_id", r.get("character_id", ""))) == target.id or str(r.get("title", "")).contains(target.display_name()))
	assert_true(about.size() >= 2, "weekly reports on the person (%d)" % about.size())


func test_a_new_section_can_be_raised() -> void:
	var g := _game(12)
	var session: GameSession = g[0]
	var sections: SectionSystem = g[2]
	var ids := sections.offer_candidates()
	assert_eq(ids.size(), 3)
	var before := session.service.money
	var s := sections.raise_section(ids[1])
	assert_false(s.is_empty())
	assert_eq(str(s["chief_id"]), ids[1])
	assert_eq(session.service.money, before - SectionSystem.RAISE_COST)
	assert_true(session.world.get_character(ids[0]) == null, "the other candidates go home")


func test_sections_survive_save_and_load() -> void:
	var g := _game(13)
	var session: GameSession = g[0]
	var sections: SectionSystem = g[2]
	var s := sections.found_starting_section()
	sections.order_move(int(s["id"]), _far_province(session, sections))
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.sections["sections"].size(), 1)
	assert_true(int(loaded.sections["sections"].values()[0]["destination"]) >= 0, "still on its way after loading")
