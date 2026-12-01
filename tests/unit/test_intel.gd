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
	k.learn_trait("char_4", "corrupt")
	k.add_report(77, "char_4", "Report", "Body")
	var loaded := Knowledge.new()
	loaded.load_dict(JSON.parse_string(JSON.stringify(k.to_dict())))
	assert_eq(loaded.describe("char_3", _attr("honesty")), k.describe("char_3", _attr("honesty")))
	assert_true(loaded.knows_trait("char_4", registry.get_entry("traits", "corrupt")), "known trait kept")
	assert_eq(loaded.reports_on("char_4").size(), 1, "report kept")
	assert_eq(loaded.add_report(80, "char_4", "R2", "B2")["id"], 2, "report ids continue")


func _new_game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	var sim := Simulation.new(session)
	var opportunities := OpportunitySystem.new(sim, registry)
	sim.add_system(opportunities)
	StartingKnowledge.apply(session, registry)
	return [session, sim, opportunities]


func test_player_knows_themselves_exactly() -> void:
	var game := _new_game(1)
	var session: GameSession = game[0]
	var player := session.world.player_character()
	for a in registry.get_all("character_attributes"):
		var e := session.knowledge.get_estimate(player.id, a)
		assert_true(absf(e["mean"] - player.get_attribute(a["id"])) < 0.5, str(a["id"]))
	for t in player.trait_ids:
		assert_true(session.knowledge.knows_trait(player.id, registry.get_entry("traits", t)), "player knows own trait " + t)


func test_public_traits_are_known_and_secret_ones_are_not() -> void:
	var game := _new_game(2)
	var session: GameSession = game[0]
	var leader := session.world.get_character(session.world.home_country().leader_id)
	var k := session.knowledge
	assert_true(k.knows_trait(leader.id, registry.get_entry("traits", "war_hero")), "public trait known")
	assert_false(k.knows_trait(leader.id, registry.get_entry("traits", "corrupt")), "secret trait unknown")
	k.learn_trait(leader.id, "corrupt")
	assert_true(k.knows_trait(leader.id, registry.get_entry("traits", "corrupt")), "learned")


func test_opportunities_appear_over_time_and_respect_the_limit() -> void:
	var game := _new_game(3)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var added := [0]
	(game[2] as OpportunitySystem).opportunity_added.connect(func(_o: Dictionary) -> void: added[0] += 1)
	sim.advance(24 * 60)
	assert_true(added[0] >= 5, "only %d opportunities in 60 days" % added[0])
	assert_true(session.opportunities.with_status(OpportunityBoard.OPEN).size() <= OpportunitySystem.MAX_OPEN, "limit")


func test_unanswered_opportunities_expire() -> void:
	var game := _new_game(4)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var system: OpportunitySystem = game[2]
	var target_id: String = session.world.home_country().leader_id
	var o := system.create("press_archive", target_id)
	var days := int(registry.get_entry("opportunities", "press_archive")["expires_days"])
	sim.advance(24 * (days + 1))
	assert_true(session.opportunities.get_opportunity(o["id"]).is_empty(), "expired and removed")


func test_accepted_opportunity_reports_after_its_duration() -> void:
	var game := _new_game(5)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var system: OpportunitySystem = game[2]
	var target_id: String = session.world.home_country().leader_id
	var o := system.create("old_classmate", target_id)
	var reports := []
	system.report_received.connect(func(r: Dictionary) -> void:
		if r["character_id"] == target_id:
			reports.append(r))
	assert_true(system.accept(o["id"]), "accepted")
	assert_false(system.accept(o["id"]), "cannot accept twice")
	assert_false(system.decline(o["id"]), "cannot decline once under way")
	var hours := int(registry.get_entry("opportunities", "old_classmate")["duration_days"]) * 24
	sim.advance(hours - 1)
	assert_eq(reports.size(), 0, "not yet")
	sim.advance(1)
	assert_eq(reports.size(), 1, "report arrived")
	assert_true(session.knowledge.reports_on(target_id).size() >= 1, "report stored")
	assert_true(session.opportunities.get_opportunity(o["id"]).is_empty(), "opportunity removed")


func test_decline_removes_the_opportunity() -> void:
	var game := _new_game(6)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	var o := system.create("press_archive", session.world.home_country().leader_id)
	assert_true(system.decline(o["id"]))
	assert_true(session.opportunities.get_opportunity(o["id"]).is_empty())


func test_secret_traits_can_be_discovered() -> void:
	var game := _new_game(7)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var system: OpportunitySystem = game[2]
	registry.add_entry("opportunities", {
		"id": "test_certain_leak", "name": "Test", "targets": "any", "weight": 0, "text": "{target}",
		"observe": [], "quality": 1.0, "reveal_traits": ["corrupt"], "reveal_chance": 1.0,
		"trigger_traits": [], "duration_days": 1, "expires_days": 5,
	})
	var target := session.world.get_character(session.world.home_country().leader_id)
	if not target.has_trait("corrupt"):
		target.trait_ids.append("corrupt")
	var corrupt := registry.get_entry("traits", "corrupt")
	assert_false(session.knowledge.knows_trait(target.id, corrupt), "unknown at first")
	system.accept(system.create("test_certain_leak", target.id)["id"])
	sim.advance(24)
	assert_true(session.knowledge.knows_trait(target.id, corrupt), "discovered")


func test_leads_favour_people_with_matching_secrets() -> void:
	var game := _new_game(8)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	var template := registry.get_entry("opportunities", "bank_clerk")
	var guilty := 0
	var innocent := 0
	for c: Character in session.world.characters.values():
		var w := system._target_weight(c, template)
		if c.has_trait("corrupt") or c.has_trait("greedy") or c.has_trait("gambler"):
			assert_true(w > 1.0, "trigger trait raises the weight")
			guilty += 1
		else:
			assert_eq(w, 1.0)
			innocent += 1
	assert_true(guilty + innocent > 0)


func test_opportunities_survive_save_and_load() -> void:
	var game := _new_game(9)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	var target_id: String = session.world.home_country().leader_id
	var open := system.create("press_archive", target_id)
	var working := system.create("old_classmate", target_id)
	system.accept(working["id"])
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	var sim2 := Simulation.new(loaded)
	var system2 := OpportunitySystem.new(sim2, registry)
	sim2.add_system(system2)
	assert_eq(loaded.opportunities.get_opportunity(open["id"])["status"], OpportunityBoard.OPEN)
	assert_eq(loaded.opportunities.get_opportunity(working["id"])["status"], OpportunityBoard.IN_PROGRESS)
	var reports := []
	system2.report_received.connect(func(r: Dictionary) -> void: reports.append(r))
	sim2.advance(24 * 30)
	var mine := reports.filter(func(r: Dictionary) -> bool: return r["character_id"] == target_id)
	assert_true(mine.size() >= 1, "the accepted lead still reports after loading")
	assert_true(system2.accept(open["id"]) == false, "the open lead has expired by now")
