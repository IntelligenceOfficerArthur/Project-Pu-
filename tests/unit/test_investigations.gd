extends "res://tests/test_case.gd"
## Counter-intelligence cases (goals, aggressiveness) and threat files (what / who / how).

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, investigations, actors, actions]
func _new_game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	var sim := Simulation.new(session)
	var actors := ActorSystem.new(sim, registry)
	var actions := ActionSystem.new(sim, registry, actors)
	sim.add_system(actions)
	var inv := InvestigationSystem.new(sim, registry, actions)
	sim.add_system(inv)
	actors.initialize()
	session.service.money = 1000
	session.service.red_tape = 100
	session.service.trust = 50
	return [session, sim, inv, actors, actions]


func _home(session: GameSession, role: String) -> Character:
	for c in session.world.characters_in(session.world.home_country_id):
		if c.role == role and c.status == "active":
			return c
	return null


func _superpower(session: GameSession) -> String:
	for c: Country in session.world.countries.values():
		if c.is_superpower and c.id != session.world.home_country_id:
			return c.id
	return ""


## Runs the simulation a week at a time until the case closes (at most a year).
func _run_case(game: Array, case: Dictionary) -> void:
	for i in 52:
		if case["status"] != "open":
			return
		(game[1] as Simulation).advance(24 * 7)


func test_a_case_needs_grounds_and_costs() -> void:
	var game := _new_game(1)
	var session: GameSession = game[0]
	var inv: InvestigationSystem = game[2]
	var minister := _home(session, "minister")
	assert_ne(inv.open_blocker(minister, "learn"), "", "no suspicion, no case")
	session.knowledge.add_suspicion(minister.id, "conspiracy", 0.3, 1)
	assert_eq(inv.open_blocker(minister, "learn"), "")
	assert_ne(inv.open_blocker(minister, "turn"), "", "turning needs a suspected foreign agent")
	var money := session.service.money
	var case := inv.open_case(minister, "learn", 4)
	assert_false(case.is_empty(), "opened")
	assert_true(session.service.money < money, "costs money")
	assert_eq(session.service.field_man_hours(), int(case["man_hours"]), "ties up man-hours")
	assert_ne(inv.open_blocker(minister, "learn"), "", "one case per person")


func test_learning_clears_the_innocent() -> void:
	var game := _new_game(2)
	var session: GameSession = game[0]
	var inv: InvestigationSystem = game[2]
	var minister := _home(session, "minister")
	minister.secret_employer = ""
	session.knowledge.add_suspicion(minister.id, "foreign_agent", 0.4, 1, "x")
	var case := inv.open_case(minister, "learn", 2)
	_run_case(game, case)
	assert_eq(case["status"], "closed")
	assert_eq(session.knowledge.suspicion(minister.id, "foreign_agent"), 0.0, "cleared")
	assert_eq(minister.status, "active", "nobody arrested")


func test_learning_maps_a_real_network() -> void:
	var game := _new_game(3)
	var session: GameSession = game[0]
	var inv: InvestigationSystem = game[2]
	var employer := _superpower(session)
	var minister := _home(session, "minister")
	var general := _home(session, "general")
	minister.secret_employer = employer
	general.secret_employer = employer
	session.knowledge.add_suspicion(minister.id, "foreign_agent", 0.2, 1, employer)
	var case := inv.open_case(minister, "learn", 2)
	_run_case(game, case)
	assert_eq(case["status"], "closed")
	assert_true(session.knowledge.suspicion(minister.id, "foreign_agent") >= 0.7, "the agent is confirmed")
	assert_true(session.knowledge.suspicion(general.id, "foreign_agent") >= 0.5, "the other agent of the same service is named")
	assert_eq(minister.status, "active", "learning arrests nobody")


func test_stop_arrests_and_trial_spares_the_innocent() -> void:
	var game := _new_game(4)
	var session: GameSession = game[0]
	var inv: InvestigationSystem = game[2]
	var employer := _superpower(session)
	var agent := _home(session, "minister")
	agent.secret_employer = employer
	session.knowledge.add_suspicion(agent.id, "foreign_agent", 0.5, 1, employer)
	var stop := inv.open_case(agent, "stop", 3)
	_run_case(game, stop)
	assert_true(agent.status in ["arrested", "fled"], "stopped: arrested (or fled when alerted)")

	var innocent := _home(session, "general")
	innocent.secret_employer = ""
	session.knowledge.add_suspicion(innocent.id, "foreign_agent", 0.5, 1, employer)
	var trial := inv.open_case(innocent, "trial", 2)
	_run_case(game, trial)
	assert_eq(innocent.status, "active", "a case that falls apart arrests nobody")
	assert_eq(session.knowledge.suspicion(innocent.id, "foreign_agent"), 0.0)


func test_a_trial_of_the_guilty_wins_confidence() -> void:
	var game := _new_game(5)
	var session: GameSession = game[0]
	var inv: InvestigationSystem = game[2]
	var employer := _superpower(session)
	var agent := _home(session, "minister")
	agent.secret_employer = employer
	session.knowledge.add_suspicion(agent.id, "foreign_agent", 0.5, 1, employer)
	var case := inv.open_case(agent, "trial", 1)
	_run_case(game, case)
	if agent.status == "arrested":
		assert_true(session.service.trust >= 50 + ActionSystem.TRUST_TRUE_ARREST, "arrest plus the trial's bonus")


func test_goal_and_aggression_can_change_and_bury_closes() -> void:
	var game := _new_game(6)
	var session: GameSession = game[0]
	var inv: InvestigationSystem = game[2]
	var minister := _home(session, "minister")
	session.knowledge.add_suspicion(minister.id, "conspiracy", 0.3, 1)
	var case := inv.open_case(minister, "learn", 1)
	assert_true(inv.set_aggression(int(case["id"]), 5))
	assert_eq(int(case["man_hours"]), InvestigationSystem.BASE_MAN_HOURS + 5 * InvestigationSystem.MAN_HOURS_PER_AGGRESSION)
	assert_false(inv.set_goal(int(case["id"]), "turn"), "no grounds to turn")
	assert_true(inv.set_goal(int(case["id"]), "trial"))
	inv.bury(int(case["id"]))
	assert_eq(case["status"], "closed")
	assert_true(int(session.service.buried.get(minister.id, 0)) > session.tick, "leads on them are ignored for a while")
	assert_eq(session.service.field_man_hours(), 0, "officers freed")


func test_threat_files_go_from_what_to_who_to_how() -> void:
	var game := _new_game(7)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var inv: InvestigationSystem = game[2]
	var actors: ActorSystem = game[3]
	var general := _home(session, "general")
	var plan := actors.start_plan("coup_plot", general.id)
	inv._raise_file(plan, 1)
	var f: Dictionary = session.service.threat_files[str(plan["id"])]
	assert_eq(int(f["level"]), 1, "WHAT")
	assert_eq(str(f["circle"]), "in the army")
	assert_true(inv.threat_text(f).contains("not known"), "nobody named yet")
	session.knowledge.add_suspicion(general.id, "conspiracy", 0.4, 1)
	sim.advance(24)
	assert_eq(int(f["level"]), 2, "WHO once someone involved is suspected")
	assert_true(inv.threat_text(f).contains(general.display_name()))
	session.knowledge.add_suspicion(general.id, "conspiracy", 0.8, 1)
	sim.advance(24)
	assert_eq(int(f["level"]), 3, "HOW")
	plan["status"] = "stopped"
	sim.advance(24)
	assert_eq(f["status"], "closed", "closes when the plan ends")


func test_looking_into_an_indication() -> void:
	var game := _new_game(8)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var inv: InvestigationSystem = game[2]
	var actors: ActorSystem = game[3]
	var general := _home(session, "general")
	var plan := actors.start_plan("coup_plot", general.id)
	inv._raise_file(plan, 1)
	assert_true(inv.look_into(int(plan["id"])))
	assert_true(session.service.field_man_hours() > 0, "officers busy")
	assert_false(inv.look_into(int(plan["id"])), "only once at a time")
	sim.advance(InvestigationSystem.LOOK_INTO_DAYS * 24 + 1)
	var f: Dictionary = session.service.threat_files[str(plan["id"])]
	assert_false(f.get("busy", false))
	assert_eq(session.service.field_man_hours(), 0)
	if int(f["level"]) == 2:
		assert_true(session.knowledge.suspicion(general.id, "conspiracy") > 0.0, "named")


func test_cases_survive_saving() -> void:
	var game := _new_game(9)
	var session: GameSession = game[0]
	var inv: InvestigationSystem = game[2]
	var minister := _home(session, "minister")
	session.knowledge.add_suspicion(minister.id, "conspiracy", 0.3, 1)
	inv.open_case(minister, "learn", 3)
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.service.open_cases().size(), 1)
	assert_eq(int(loaded.service.open_cases()[0]["aggression"]), 3)
