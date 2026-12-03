extends "res://tests/test_case.gd"
## The agency: directorates, chiefs and their backgrounds, succession.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


func _prepared(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	var sim := Simulation.new(session)
	var agency := AgencySystem.new(sim, registry)
	return [session, sim, agency]


func test_three_different_candidates_with_careers() -> void:
	var g := _prepared(1)
	var agency: AgencySystem = g[2]
	var session: GameSession = g[0]
	var ids := agency.offer_candidates()
	assert_eq(ids.size(), 3)
	var backgrounds := {}
	for id in ids:
		backgrounds[agency.background_of(id)] = true
		var c := session.world.get_character(id)
		assert_true(c.heritage.begins_with("Born"), "a career on file")
		var doc := agency.candidate_dossier(id)
		assert_true(str(doc["body"]).contains("STRENGTH") and str(doc["body"]).contains("WEAKNESS"))
	assert_eq(backgrounds.size(), 3, "three different backgrounds")


func test_founding_sets_levels_and_the_chief() -> void:
	var g := _prepared(2)
	var session: GameSession = g[0]
	var agency: AgencySystem = g[2]
	var ids := agency.offer_candidates()
	var placeholder := session.world.player_character_id
	agency.found("The Bureau", {"foreign_operations": 2, "analysis": 5})
	assert_eq(session.agency.name, "The Bureau")
	assert_eq(session.agency.level("foreign_operations"), Agency.START_LEVEL + 2)
	assert_eq(session.agency.level("analysis"), Agency.START_LEVEL + 1, "only the points left are given")
	assert_true(agency.appoint(ids[1], true))
	assert_eq(session.world.player_character_id, ids[1], "the chosen candidate is the Director")
	assert_true(session.world.get_character(ids[0]) == null, "the others are gone")
	assert_true(session.world.get_character(placeholder) == null, "the generator's placeholder is gone")
	assert_true(session.mod("foreign_cost_mult", 1.0) < 1.0, "a strong foreign directorate makes work abroad cheaper")


func test_a_dismissed_chief_is_replaced_then_reformed_then_dissolved() -> void:
	var g := _prepared(3)
	var session: GameSession = g[0]
	var agency: AgencySystem = g[2]
	agency.found("", {})
	agency.appoint(agency.offer_candidates()[0], true)
	var needed := [0]
	agency.chief_needed.connect(func(_r: String) -> void: needed[0] += 1)
	for round in Agency.MAX_DISMISSALS - 1:
		agency.dismiss_chief("Test.")
		assert_true(agency.needs_chief(), "candidates are offered")
		var first := session.agency.candidates[0]
		assert_true(agency.appoint(first))
		assert_eq(session.service.trust, clampi(AgencySystem.NEW_CHIEF_TRUST + int(registry.get_entry("chief_backgrounds", session.agency.chief_background).get("effects", {}).get("trust", 0)), 15, 95), "a fresh start")
	assert_eq(needed[0], Agency.MAX_DISMISSALS - 1)
	agency.dismiss_chief("Test.")
	assert_ne(session.phase, GamePhase.Id.GAME_OVER, "the first time, the service is reformed instead")
	assert_eq(session.agency.reforms, 1)
	assert_eq(session.agency.branches.size(), 1)
	assert_eq(str(session.agency.branches[0]["form"]), "ministry")
	while session.phase != GamePhase.Id.GAME_OVER:
		assert_true(agency.appoint(session.agency.candidates[0]))
		agency.dismiss_chief("Test.")
	assert_eq(session.agency.chiefs.size(), Agency.MAX_DISMISSALS + Agency.MAX_DISMISSALS - 1, "dissolved after the reformed service fails as well")


func test_upgrading_a_directorate_costs_and_helps() -> void:
	var g := _prepared(4)
	var session: GameSession = g[0]
	var agency: AgencySystem = g[2]
	agency.found("", {})
	agency.appoint(agency.offer_candidates()[0], true)
	session.service.money = 500
	session.service.red_tape = 10
	var before := session.mod("noise_mult", 1.0)
	assert_true(agency.upgrade("analysis"))
	assert_true(session.mod("noise_mult", 1.0) < before, "better analysis, less noise")
	assert_true(session.service.money < 500, "it costs money")


func test_agency_survives_save_and_load() -> void:
	var g := _prepared(5)
	var session: GameSession = g[0]
	var agency: AgencySystem = g[2]
	agency.found("Bureau Nine", {"counter_intelligence": 3})
	agency.appoint(agency.offer_candidates()[2], true)
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(JSON.stringify(loaded.agency.to_dict()), JSON.stringify(session.agency.to_dict()))
