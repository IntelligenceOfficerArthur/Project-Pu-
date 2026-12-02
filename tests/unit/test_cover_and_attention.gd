extends "res://tests/test_case.gd"
## Cover for sections in hostile countries, centres of gravity, the Director's
## attention, and the pacing of the first months.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, sections, stations, opportunities, map]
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
	var sections := SectionSystem.new(sim, registry, map)
	sim.add_system(sections)
	sections.opportunities = opportunities
	sections.stations = stations
	stations.sections = sections
	session.service.money = 5000
	sections.found_starting_section()
	return [session, sim, sections, stations, opportunities, map]


func _hostile(g: Array) -> Country:
	var session: GameSession = g[0]
	for c: Country in session.world.countries.values():
		if (g[2] as SectionSystem).is_hostile(c.id):
			return c
	return null


func _friendly(g: Array) -> Country:
	var session: GameSession = g[0]
	for c: Country in session.world.countries.values():
		if c.id != session.world.home_country_id and not (g[2] as SectionSystem).is_hostile(c.id):
			return c
	return null


func test_hostile_countries_need_cover() -> void:
	var g := _game(1)
	var session: GameSession = g[0]
	var sections: SectionSystem = g[2]
	var section: Dictionary = sections.all_sections()[0]
	assert_false(sections.is_hostile(session.world.home_country_id))
	var enemy := _hostile(g)
	assert_true(enemy != null, "the other bloc exists")
	assert_eq(sections.cover_for(section, enemy.id), "commercial", "no station there: diplomatic cover is not possible")
	(g[3] as StationSystem).open_station(enemy.id, 1, 3)
	assert_eq(sections.cover_for(section, enemy.id), "diplomatic", "with a station: our embassy")
	sections.set_cover_choice(int(section["id"]), "illegal")
	var plain := sections.travel_days(int(section["region"]), enemy.map_index)
	assert_eq(sections.journey_days(section, enemy.map_index), plain + int(SectionSystem.COVER_DAYS["illegal"]), "false identities take time")
	var money := session.service.money
	assert_true(sections.order_move(int(section["id"]), enemy.map_index) > 0)
	assert_eq(session.service.money, money - int(SectionSystem.COVER_COST["illegal"]), "and money")
	(g[1] as Simulation).advance(24 * 60)
	assert_eq(str(section["cover"]), "illegal")
	assert_true(sections.status_line(section).contains("false identities"))
	var friendly := _friendly(g)
	if friendly != null:
		assert_eq(sections.cover_for(section, friendly.id), "", "friends need no cover")


func test_an_illegal_section_caught_loses_its_chief() -> void:
	var g := _game(2)
	var session: GameSession = g[0]
	var sections: SectionSystem = g[2]
	var section: Dictionary = sections.all_sections()[0]
	var enemy := _hostile(g)
	section["region"] = enemy.map_index
	section["country_id"] = enemy.id
	section["cover"] = "illegal"
	var chief := session.world.get_character(str(section["chief_id"]))
	# Force the exposure roll.
	enemy.counterintel_strength = 100000
	sections._exposure(section)
	assert_eq(chief.status, "arrested", "the chief is caught under false papers")
	assert_eq(str(section["chief_id"]), "", "the deputy brings the rest home")
	assert_eq(section["country_id"], session.world.home_country_id)
	assert_true((g[4] as OpportunitySystem).in_fight(enemy.id))


func test_border_provinces_are_centres_of_gravity() -> void:
	var g := _game(3)
	var session: GameSession = g[0]
	var sections: SectionSystem = g[2]
	var map: MapData = g[5]
	var found := false
	for i in session.world.home_country().map_indices:
		if sections.centre_of_gravity(i, "counter_intelligence") != "":
			found = true
			assert_eq(sections.centre_of_gravity(i, "investigation"), "", "only for counter-intelligence")
			var section: Dictionary = sections.all_sections()[0]
			section["region"] = i
			section["mission"] = "counter_intelligence"
			var at_border := sections.effectiveness(section, "analysis")
			section["mission"] = "none"
			assert_true(at_border > sections.effectiveness(section, "analysis"), "a border province matters for counter-intelligence")
			break
	if not found:
		assert_true(map.region_count() > 0, "no hostile border at home in this world")


func test_attention_is_stretched_by_doing_everything() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	assert_eq(Attention.factor(session), 1.0, "a fresh service is not stretched")
	var cap := Attention.capacity(session)
	for i in int(cap) + 4:
		session.service.cases.append({"id": 100 + i, "character_id": "x", "goal": "learn", "aggression": 1,
				"progress": 0.0, "opened": 0, "status": "open", "man_hours": 0, "alerts": 0, "log": []})
	assert_true(Attention.used(session) > cap)
	assert_true(Attention.factor(session) < 1.0, "past capacity, everything is done with less care")
	assert_true(Attention.factor(session) >= 0.4)
	assert_true(Attention.words(session) in ["is stretched thin", "is overwhelmed: things are slipping"])


func test_the_first_months_are_quieter_and_the_deputy_explains() -> void:
	assert_true(StorySystem.pacing(0) < StorySystem.pacing(24 * 60))
	assert_eq(StorySystem.pacing(24 * 200), 1.0)
	var g := _game(5)
	var session: GameSession = g[0]
	var sim: Simulation = g[1]
	sim.add_system(OnboardingSystem.new(sim, registry))
	sim.advance(24 * 2)
	assert_true(session.service.memos_sent.has("welcome"))
	assert_false(session.service.memos_sent.has("politics"))
	sim.advance(24 * 110)
	assert_eq(session.service.memos_sent.size(), registry.get_all("memos").size(), "every memo once")
	var memos := session.knowledge.reports.filter(func(r: Dictionary) -> bool: return r.get("stamp") == "MEMO")
	assert_eq(memos.size(), registry.get_all("memos").size())
