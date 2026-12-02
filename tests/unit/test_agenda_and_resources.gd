extends "res://tests/test_case.gd"

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, opportunities, agenda]
func _new_game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	var sim := Simulation.new(session)
	var opportunities := OpportunitySystem.new(sim, registry)
	sim.add_system(opportunities)
	var agenda := AgendaSystem.new(sim, registry)
	StartingKnowledge.apply(session, registry)
	agenda.start_new_agenda()
	return [session, sim, opportunities, agenda]


func _leader(session: GameSession) -> Character:
	return session.world.get_character(session.world.home_country().leader_id)


# --- Currencies --------------------------------------------------------------

func test_man_hour_capacity_comes_from_the_officers() -> void:
	var session: GameSession = _new_game(1)[0]
	var officers: Group = session.world.groups_in(session.world.home_country_id).filter(
			func(g: Group) -> bool: return g.type_id == "intelligence_officers")[0]
	assert_eq(ServiceState.man_hours_capacity(session.world), officers.size() * ServiceState.HOURS_PER_OFFICER)


func test_accepting_spends_money_and_red_tape_and_ties_up_man_hours() -> void:
	var game := _new_game(2)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var system: OpportunitySystem = game[2]
	var o := system.create("bank_clerk", _leader(session).id)
	var cost: Dictionary = o["cost"]
	var money_before := session.service.money
	var tape_before := session.service.red_tape
	var free_before := system.man_hours_free()
	assert_true(system.accept(o["id"]), "accepted")
	assert_eq(session.service.money, money_before - cost["money"], "money spent")
	assert_eq(session.service.red_tape, tape_before - cost["red_tape"], "red tape spent")
	assert_eq(system.man_hours_free(), free_before - cost["man_hours"], "man-hours tied up")
	sim.advance(int(registry.get_entry("opportunities", "bank_clerk")["duration_days"]) * 24)
	assert_eq(system.man_hours_free(), free_before, "man-hours free again after the report")


func test_cannot_accept_without_enough_red_tape() -> void:
	var game := _new_game(3)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	var o := system.create("phone_tap", _leader(session).id)
	session.service.red_tape = 0
	assert_ne(system.shortfall(o), "", "shortfall reported")
	assert_false(system.accept(o["id"]), "refused")
	assert_eq(session.opportunities.get_opportunity(o["id"])["status"], OpportunityBoard.OPEN, "still open")


func test_cannot_accept_without_free_man_hours() -> void:
	var game := _new_game(4)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	var target := _leader(session).id
	var accepted := 0
	for i in 20:
		var o := system.create("old_classmate", target)
		if system.accept(o["id"]):
			accepted += 1
	assert_true(accepted >= 1, "some accepted")
	assert_true(accepted < 20, "man-hours ran out")
	assert_true(system.man_hours_free() >= 0, "never negative")


func test_warrants_depend_on_the_regime_and_refill_monthly() -> void:
	var game := _new_game(5)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	session.world.home_country().regime_type = "established_democracy"
	var democracy := system.warrant_quota()
	session.world.home_country().regime_type = "military_junta"
	var junta := system.warrant_quota()
	assert_true(junta > democracy, "a junta signs more warrants (%d vs %d)" % [junta, democracy])
	session.service.red_tape = 0
	system.refill_warrants()
	assert_eq(session.service.red_tape, junta, "refilled to the monthly quota")


func test_work_abroad_needs_no_warrant() -> void:
	var game := _new_game(5)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	var template := registry.get_entry("opportunities", "phone_tap")
	var foreigner: Character = null
	for c: Character in session.world.characters.values():
		if c.country_id != session.world.home_country_id:
			foreigner = c
	assert_eq(int(system.cost_for(template, foreigner)["red_tape"]), 0)
	assert_true(int(system.cost_for(template, _leader(session))["red_tape"]) > 0, "but at home it does")


# --- Agenda ------------------------------------------------------------------

func test_the_game_starts_with_an_agenda() -> void:
	var session: GameSession = _new_game(6)[0]
	var agenda := session.service.agenda
	assert_eq(agenda["priorities"].size(), AgendaSystem.PRIORITIES_PER_AGENDA, "priorities")
	assert_true(agenda["objectives"].size() >= AgendaSystem.PRIORITIES_PER_AGENDA, "objectives")
	assert_eq(agenda["review"] - agenda["started"], AgendaSystem.REVIEW_DAYS * 24, "review date")
	for o in agenda["objectives"]:
		assert_false(str(o["text"]).contains("{"), "text filled in: " + str(o["text"]))


func test_report_objective_counts_different_people() -> void:
	var game := _new_game(7)
	var session: GameSession = game[0]
	var agenda: AgendaSystem = game[3]
	var objective := {"id": 99, "priority": "x", "type": "report_on", "roles": ["minister", "general"],
			"scope": "home", "count": 2, "attribute": "", "target_id": ""}
	var people := agenda.matching_people(objective)
	assert_true(people.size() >= 2, "enough people")
	session.knowledge.add_report(session.tick, people[0].id, "R", "B")
	session.knowledge.add_report(session.tick, people[0].id, "R", "B")
	assert_eq(agenda.progress(objective), [1, 2], "the same person twice counts once")
	session.knowledge.add_report(session.tick, people[1].id, "R", "B")
	assert_true(agenda.is_met(objective), "two different people")


func test_secret_objective_counts_discoveries() -> void:
	var game := _new_game(8)
	var session: GameSession = game[0]
	var agenda: AgendaSystem = game[3]
	var objective := {"id": 99, "priority": "x", "type": "uncover_secret", "roles": ["general"],
			"scope": "home", "count": 1, "attribute": "", "target_id": ""}
	var general: Character = agenda.matching_people(objective)[0]
	session.knowledge.add_report(session.tick, general.id, "R", "B")
	assert_false(agenda.is_met(objective), "a report alone is not a secret")
	session.knowledge.add_report(session.tick, general.id, "R", "B", {"discovered": ["gambler"]})
	assert_true(agenda.is_met(objective), "a discovered secret counts")


func test_assess_objective_needs_confidence() -> void:
	var game := _new_game(9)
	var session: GameSession = game[0]
	var agenda: AgendaSystem = game[3]
	var target := _leader(session)
	var attribute := registry.get_entry("character_attributes", "courage")
	var objective := {"id": 99, "priority": "x", "type": "assess", "roles": [], "scope": "home",
			"count": 1, "attribute": "courage", "target_id": target.id}
	assert_false(agenda.is_met(objective), "not sure at first")
	for i in 6:
		session.knowledge.observe(target.id, attribute, target.get_attribute("courage"), 4.0)
	assert_true(agenda.is_met(objective), "sure after several good observations")


func test_review_rewards_met_objectives() -> void:
	var game := _new_game(10)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var agenda: AgendaSystem = game[3]
	# Meet every objective by hand.
	for o in session.service.agenda["objectives"]:
		match o["type"]:
			"assess":
				var a := registry.get_entry("character_attributes", o["attribute"])
				var t := session.world.get_character(o["target_id"])
				for i in 8:
					session.knowledge.observe(t.id, a, t.get_attribute(o["attribute"]), 3.0)
			"follow_signs":
				for i in o["count"]:
					session.knowledge.add_report(session.tick, _leader(session).id, "R", "B", {"sign": o["signs"][0]})
			_:
				for c in agenda.matching_people(o).slice(0, o["count"]):
					session.knowledge.add_report(session.tick, c.id, "R", "B", {"discovered": ["gambler"]})
	var trust_before := session.service.trust
	var money_before := session.service.money
	var objectives: int = session.service.agenda["objectives"].size()
	sim.advance(AgendaSystem.REVIEW_DAYS * 24)
	assert_eq(session.service.trust, trust_before + objectives * AgendaSystem.TRUST_PER_MET + AgendaSystem.TRUST_ALL_MET_BONUS, "trust rises")
	assert_true(session.service.money > money_before, "new budget granted")
	assert_eq(session.service.reviews.size(), 1, "review recorded")
	assert_true(session.service.agenda["started"] == session.tick, "a new agenda was set")


func test_failing_reviews_gets_you_dismissed() -> void:
	var game := _new_game(11)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var ended := [""]
	(game[3] as AgendaSystem).dismissed.connect(func(reason: String) -> void: ended[0] = reason)
	sim.advance(AgendaSystem.REVIEW_DAYS * 24 * 6)
	assert_ne(ended[0], "", "dismissed after failing every review, with a reason")
	assert_ne(session.phase, GamePhase.Id.GAME_OVER, "the agency goes on: dismissing the Director does not end the game")
	assert_true(session.service.trust < AgendaSystem.DISMISSAL_TRUST)


func test_service_state_survives_save_and_load() -> void:
	var game := _new_game(12)
	var session: GameSession = game[0]
	session.service.money = 33
	session.service.red_tape = 7
	session.service.trust = 61
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.service.money, 33)
	assert_eq(loaded.service.red_tape, 7)
	assert_eq(loaded.service.trust, 61)
	assert_eq(loaded.service.agenda["review"], session.service.agenda["review"], "agenda kept")
	assert_eq(loaded.service.agenda["objectives"].size(), session.service.agenda["objectives"].size())
	# The review event is in the scheduler, so a loaded game still gets reviewed.
	var sim2 := Simulation.new(loaded)
	var agenda2 := AgendaSystem.new(sim2, registry)
	var reviewed := [false]
	agenda2.review_completed.connect(func(_r: Dictionary) -> void: reviewed[0] = true)
	sim2.advance(AgendaSystem.REVIEW_DAYS * 24)
	assert_true(reviewed[0], "review happens after loading")
