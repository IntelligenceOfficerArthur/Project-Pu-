extends "res://tests/test_case.gd"

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


func _attr(id: String) -> Dictionary:
	return registry.get_entry("character_attributes", id)


func test_band_probabilities_sum_to_one() -> void:
	var probs := Likelihood.band_probabilities(37.0, 12.0, 0.0, 100.0)
	var total := 0.0
	for p in probs:
		total += p
	assert_true(absf(total - 1.0) < 0.0001, "sum is %f" % total)


func test_wide_estimate_is_unknown() -> void:
	assert_eq(Likelihood.describe(50.0, 25.0, 0.0, 100.0), Likelihood.UNKNOWN)


func test_tight_estimate_is_almost_certain() -> void:
	assert_eq(Likelihood.describe(70.0, 2.0, 0.0, 100.0), "almost certainly high")
	assert_eq(Likelihood.describe(-90.0, 3.0, -100.0, 100.0), "almost certainly very low")


func test_medium_estimate_mentions_alternative() -> void:
	var text := Likelihood.describe(62.0, 9.0, 0.0, 100.0)
	assert_true(text.begins_with("probably high") or text.begins_with("possibly high"), text)
	assert_true(text.contains("perhaps moderate"), text)


func test_unknown_before_any_observation() -> void:
	var k := Knowledge.new()
	assert_eq(k.describe("char_1", _attr("courage")), Likelihood.UNKNOWN)


func test_observations_narrow_the_estimate() -> void:
	var k := Knowledge.new()
	var courage := _attr("courage")
	var before: float = k.get_estimate("char_1", courage)["sd"]
	k.observe("char_1", courage, 80.0, 10.0)
	var after_one: float = k.get_estimate("char_1", courage)["sd"]
	k.observe("char_1", courage, 76.0, 10.0)
	var after_two: Dictionary = k.get_estimate("char_1", courage)
	assert_true(after_one < before, "one observation narrows")
	assert_true(after_two["sd"] < after_one, "two narrow more")
	assert_true(after_two["mean"] > 65.0, "mean moves toward the observations")


func test_knowledge_save_round_trip() -> void:
	var k := Knowledge.new()
	k.observe("char_3", _attr("honesty"), 20.0, 5.0)
	k.pending["char_4"] = 500
	var loaded := Knowledge.new()
	loaded.load_dict(JSON.parse_string(JSON.stringify(k.to_dict())))
	assert_eq(loaded.describe("char_3", _attr("honesty")), k.describe("char_3", _attr("honesty")))
	assert_true(loaded.is_pending("char_4"))


func _new_game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	var sim := Simulation.new(session)
	var inv := InvestigationSystem.new(sim, registry)
	inv.seed_initial_knowledge()
	return [session, sim, inv]


func test_player_knows_themselves_exactly() -> void:
	var game := _new_game(1)
	var session: GameSession = game[0]
	var player := session.world.player_character()
	for a in registry.get_all("character_attributes"):
		var e := session.knowledge.get_estimate(player.id, a)
		assert_true(absf(e["mean"] - player.get_attribute(a["id"])) < 0.5, str(a["id"]))


func test_investigation_reports_after_seven_days() -> void:
	var game := _new_game(2)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var inv: InvestigationSystem = game[2]
	var target := session.world.get_character(session.world.home_country().leader_id)
	var reports := []
	inv.investigation_completed.connect(func(id: String) -> void: reports.append(id))
	assert_true(inv.start(target.id), "started")
	assert_false(inv.start(target.id), "cannot run two at once")
	sim.advance(InvestigationSystem.DURATION_HOURS - 1)
	assert_eq(reports.size(), 0, "not yet")
	sim.advance(1)
	assert_eq(reports, [target.id])
	assert_false(session.knowledge.is_pending(target.id))


func test_investigations_converge_on_the_truth() -> void:
	var game := _new_game(3)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var inv: InvestigationSystem = game[2]
	var target := session.world.get_character(session.world.home_country().leader_id)
	for i in 12:
		inv.start(target.id)
		sim.advance(InvestigationSystem.DURATION_HOURS)
	var off := 0
	for a in registry.get_all("character_attributes"):
		var e := session.knowledge.get_estimate(target.id, a)
		if absf(e["mean"] - target.get_attribute(a["id"])) > 15.0:
			off += 1
	assert_true(off <= 2, "%d attributes still far off after 12 investigations" % off)


func test_investigation_survives_save_and_load() -> void:
	var game := _new_game(4)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var inv: InvestigationSystem = game[2]
	var target_id: String = session.world.home_country().leader_id
	inv.start(target_id)
	sim.advance(24)
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	var sim2 := Simulation.new(loaded)
	var inv2 := InvestigationSystem.new(sim2, registry)
	var reports := []
	inv2.investigation_completed.connect(func(id: String) -> void: reports.append(id))
	assert_true(loaded.knowledge.is_pending(target_id), "still pending after load")
	sim2.advance(InvestigationSystem.DURATION_HOURS)
	assert_eq(reports, [target_id], "report arrives after load")
