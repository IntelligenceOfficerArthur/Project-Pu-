extends "res://tests/test_case.gd"
## The Director's orders: arrest, turn, warn, re-examine.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, actions, actors]
func _new_game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	var sim := Simulation.new(session)
	var actors := ActorSystem.new(sim, registry)
	var actions := ActionSystem.new(sim, registry, actors)
	sim.add_system(actions)
	actors.initialize()
	session.service.money = 1000
	session.service.red_tape = 100
	session.service.trust = 50
	return [session, sim, actions, actors]


func _home(session: GameSession, role: String) -> Character:
	for c in session.world.characters_in(session.world.home_country_id):
		if c.role == role and c.status == "active":
			return c
	return null


func _superpower(session: GameSession) -> String:
	for c: Country in session.world.countries.values():
		if c.is_superpower:
			return c.id
	return ""


## Gives the order, runs it to completion, returns the outcome report.
func _run(game: Array, action_id: String, c: Character) -> Dictionary:
	var order := (game[2] as ActionSystem).order_against(action_id, c)
	assert_false(order.is_empty(), "order given: " + action_id)
	(game[1] as Simulation).advance(int(registry.get_entry("actions", action_id)["duration_days"]) * 24)
	var reports := (game[0] as GameSession).knowledge.reports_on(c.id)
	return reports[-1] if not reports.is_empty() else {}


func test_orders_need_grounds() -> void:
	var game := _new_game(1)
	var session: GameSession = game[0]
	var actions: ActionSystem = game[2]
	var general := _home(session, "general")
	assert_ne(actions.person_blocker("arrest", general), "", "no suspicion, no arrest")
	session.knowledge.add_suspicion(general.id, "conspiracy", 0.3, 1)
	assert_eq(actions.person_blocker("arrest", general), "", "grounds now exist")
	assert_ne(actions.person_blocker("turn", general), "", "turning needs a suspected foreign agent")
	assert_ne(actions.person_blocker("arrest", session.world.player_character()), "", "not yourself")
	var leader := session.world.get_character(session.world.home_country().leader_id)
	session.knowledge.add_suspicion(leader.id, "conspiracy", 0.9, 1)
	assert_ne(actions.person_blocker("arrest", leader), "", "not the head of state")


func test_arresting_a_real_agent_breaks_the_network() -> void:
	var game := _new_game(2)
	var session: GameSession = game[0]
	var minister := _home(session, "minister")
	var employer := _superpower(session)
	minister.secret_employer = employer
	var plan := (game[3] as ActorSystem).start_plan("recruit_official", "x", {"target_id": minister.id, "sponsor_id": employer})
	session.knowledge.add_suspicion(minister.id, "foreign_agent", 0.7, 1, employer)
	var report := _run(game, "arrest", minister)
	assert_eq(minister.status, "arrested")
	assert_eq(plan["status"], "stopped", "the agent is no longer run")
	assert_true(session.service.trust > 50, "confidence grows")
	assert_eq(report.get("stamp"), "ARRESTED")
	assert_true(int(session.actors.retaliation.get(employer, 0)) > session.tick, "their service retaliates")


func test_arresting_the_plot_leader_stops_the_plot_and_names_accomplices() -> void:
	var game := _new_game(3)
	var session: GameSession = game[0]
	var leader := _home(session, "general")
	var accomplice := _home(session, "police_chief")
	var plan := (game[3] as ActorSystem).start_plan("coup_plot", leader.id)
	plan["members"].append(accomplice.id)
	session.knowledge.add_suspicion(leader.id, "conspiracy", 0.7, 1)
	_run(game, "arrest", leader)
	assert_eq(plan["status"], "stopped")
	assert_true(session.knowledge.suspicion(accomplice.id, "conspiracy") >= 0.6, "the accomplice was named")
	assert_true(session.actors.is_alerted(accomplice.id, session.tick), "and is lying low")
	assert_eq(session.service.trust, 50 + ActionSystem.TRUST_TRUE_ARREST + ActionSystem.TRUST_PLOT_LEADER_BONUS)


func test_arresting_an_innocent_backfires() -> void:
	var game := _new_game(4)
	var session: GameSession = game[0]
	var actors: ActorSystem = game[3]
	var minister := _home(session, "minister")
	var colleague: Character = null
	for c in session.world.characters_in(session.world.home_country_id):
		if c != minister and c.status == "active" and not c.faction_ids.is_empty() and minister.faction_ids.has(c.faction_ids[0]):
			colleague = c
	var before := actors.grievance_of(colleague) if colleague != null else 0.0
	session.knowledge.add_suspicion(minister.id, "foreign_agent", 0.7, 1)
	var report := _run(game, "arrest", minister)
	assert_eq(minister.status, "active", "released")
	assert_true(session.service.trust < 50, "confidence falls")
	assert_eq(session.knowledge.suspicion(minister.id, "foreign_agent"), 0.0, "cleared")
	assert_eq(report.get("stamp"), "RELEASED")
	if colleague != null:
		assert_true(actors.grievance_of(colleague) > before, "the circle resents it")


func test_a_false_arrest_exposes_planted_evidence() -> void:
	var game := _new_game(5)
	var session: GameSession = game[0]
	var minister := _home(session, "minister")
	var planted := session.knowledge.add_report(0, minister.id, "R", "B", {"planted": true, "planted_by": _superpower(session)})
	session.knowledge.add_suspicion(minister.id, "foreign_agent", 0.7, planted["id"])
	_run(game, "arrest", minister)
	assert_true(planted.get("discredited", false), "the planted report is struck off")


func test_turning_a_real_agent() -> void:
	var game := _new_game(6)
	var session: GameSession = game[0]
	var minister := _home(session, "minister")
	var employer := _superpower(session)
	minister.secret_employer = employer
	minister.trait_ids.assign(["cowardly", "greedy", "gambler"])
	session.knowledge.add_suspicion(minister.id, "foreign_agent", 0.7, 1, employer)
	var outcome := ""
	for i in 10:   # the approach can fail (they flee)
		if minister.status != "active":
			break
		var report := _run(game, "turn", minister)
		outcome = str(report.get("stamp"))
		if outcome == "TURNED":
			break
	assert_true(["TURNED", "FLED"].has(outcome), "an outcome: " + outcome)
	if outcome == "TURNED":
		assert_true(session.service.double_agents.has(minister.id), "now our double agent")


func test_a_double_agent_stops_leaks_and_names_another_agent() -> void:
	var game := _new_game(7)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var actors: ActorSystem = game[3]
	var employer := _superpower(session)
	var double := _home(session, "minister")
	var other := _home(session, "police_chief")
	double.secret_employer = employer
	other.secret_employer = employer
	session.service.double_agents[double.id] = {"employer": employer, "since": 0}
	var plan := actors.start_plan("recruit_official", "x", {"target_id": double.id, "sponsor_id": employer})
	plan["step"] = 2
	var trust := session.service.trust
	for i in 10:
		actors._recruit_step(plan, "run_agent")
	assert_eq(session.service.trust, trust, "no leaks from a double agent")
	var named := false
	for month in 12:
		sim.advance(24 * 31)
		if session.knowledge.suspicion(other.id, "foreign_agent") > 0.0:
			named = true
			break
		if not session.service.double_agents.has(double.id):
			break   # blown: can happen
	assert_true(named or not session.service.double_agents.has(double.id), "the double named the other agent (unless blown)")


func test_warning_about_a_real_plot() -> void:
	var game := _new_game(8)
	var session: GameSession = game[0]
	var general := _home(session, "general")
	var plan := (game[3] as ActorSystem).start_plan("coup_plot", general.id)
	session.knowledge.add_suspicion(general.id, "conspiracy", 0.7, 1)
	_run(game, "warn", general)
	assert_eq(general.status, "arrested")
	assert_eq(plan["status"], "stopped")
	assert_eq(session.service.trust, 50 + ActionSystem.TRUST_WARN_TRUE)


func test_warning_about_an_innocent() -> void:
	var game := _new_game(9)
	var session: GameSession = game[0]
	var general := _home(session, "general")
	var leader := session.world.get_character(session.world.home_country().leader_id)
	leader.trait_ids.erase("paranoid")
	session.knowledge.add_suspicion(general.id, "conspiracy", 0.7, 1)
	_run(game, "warn", general)
	assert_eq(general.status, "active", "nothing happens to them")
	assert_eq(session.service.trust, 50 + ActionSystem.TRUST_WARN_FALSE, "but we look foolish")


func test_reexamining_a_planted_report_withdraws_its_suspicions() -> void:
	var game := _new_game(10)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var actions: ActionSystem = game[2]
	var minister := _home(session, "minister")
	var planted := session.knowledge.add_report(0, minister.id, "R", "B", {"planted": true, "planted_by": _superpower(session), "sign": "foreign_agent"})
	session.knowledge.add_suspicion(minister.id, "foreign_agent", 0.6, planted["id"])
	var genuine := session.knowledge.add_report(0, minister.id, "R2", "B2", {"sign": "foreign_agent"})
	session.knowledge.add_suspicion(minister.id, "foreign_agent", 0.3, genuine["id"])
	assert_false(actions.reexamine(planted).is_empty(), "ordered")
	assert_false(actions.reexamine(genuine).is_empty(), "ordered")
	sim.advance(24 * 15)
	assert_true(planted.get("discredited", false), "planted report struck off")
	assert_false(genuine.get("discredited", false), "genuine report holds up")
	assert_true(absf(session.knowledge.suspicion(minister.id, "foreign_agent") - 0.3) < 0.001, "only the genuine evidence remains")


func test_orders_cost_and_tie_up_man_hours() -> void:
	var game := _new_game(11)
	var session: GameSession = game[0]
	var actions: ActionSystem = game[2]
	var general := _home(session, "general")
	session.knowledge.add_suspicion(general.id, "conspiracy", 0.5, 1)
	var cost := actions.cost_for("arrest", general)
	assert_true(cost["red_tape"] > int(registry.get_entry("actions", "arrest")["cost"]["red_tape"]) - 1, "senior people need more red tape")
	session.service.red_tape = 0
	assert_ne(actions.shortfall(cost), "", "cannot afford")
	assert_true(actions.order_against("arrest", general).is_empty(), "refused")


func test_orders_survive_save_and_load() -> void:
	var game := _new_game(12)
	var session: GameSession = game[0]
	var general := _home(session, "general")
	session.knowledge.add_suspicion(general.id, "conspiracy", 0.5, 1)
	(game[2] as ActionSystem).order_against("arrest", general)
	session.service.double_agents["char_99"] = {"employer": "country_2", "since": 5}
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.service.orders.size(), 1, "order kept")
	assert_true(loaded.service.double_agents.has("char_99"), "double agent kept")
	var sim2 := Simulation.new(loaded)
	var actors2 := ActorSystem.new(sim2, registry)
	var actions2 := ActionSystem.new(sim2, registry, actors2)
	sim2.advance(24 * 11)
	assert_eq(loaded.service.orders.size(), 0, "the order completed after loading")
