extends "res://tests/test_case.gd"

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, actors, agenda]
func _new_game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	var sim := Simulation.new(session)
	var actors := ActorSystem.new(sim, registry)
	sim.add_system(actors)
	var agenda := AgendaSystem.new(sim, registry)
	actors.initialize()
	agenda.start_new_agenda()
	return [session, sim, actors, agenda]


func _person(traits: Array, attrs: Dictionary) -> Character:
	var c := Character.new()
	c.id = "test"
	for t in traits:
		c.trait_ids.append(t)
	for a in registry.get_all("character_attributes"):
		c.attributes[a["id"]] = 0 if int(a["min"]) < 0 else 45
	for key in attrs:
		c.attributes[key] = attrs[key]
	return c


func _home_person(session: GameSession, role: String) -> Character:
	for c in session.world.characters_in(session.world.home_country_id):
		if c.role == role and c.status == "active":
			return c
	return null


# --- The big leap ------------------------------------------------------------

func test_an_ordinary_person_is_far_from_treason() -> void:
	var c := _person([], {})
	assert_false(Motives.would_plot_coup(c, 50.0), "average person does not plot")
	assert_true(Motives.coup_readiness(c, 50.0) < Motives.COUP_READINESS - 15, "not even close")
	assert_true(Motives.espionage_readiness(c) < Motives.ESPIONAGE_READINESS - 15, "would not sell out")


func test_ambition_alone_is_not_enough() -> void:
	var c := _person(["ambitious"], {"ambition": 95, "courage": 70})
	assert_false(Motives.would_plot_coup(c, 50.0), "ambitious but loyal enough and not aggrieved")


func test_treason_needs_everything_at_once() -> void:
	var c := _person(["treacherous", "ruthless"], {"ambition": 90, "loyalty_to_regime": -70, "courage": 70})
	assert_false(Motives.would_plot_coup(c, 30.0), "no grievance, no plot")
	assert_true(Motives.would_plot_coup(c, 85.0), "ambition + disloyalty + grievance + traits + nerve")
	var timid := _person(["treacherous", "ruthless"], {"ambition": 90, "loyalty_to_regime": -70, "courage": 20})
	assert_false(Motives.would_plot_coup(timid, 85.0), "no nerve, no plot")


func test_a_loyalist_resists_even_when_aggrieved() -> void:
	var c := _person(["loyalist", "honest"], {"ambition": 90, "loyalty_to_regime": -40, "courage": 80})
	assert_false(Motives.would_plot_coup(c, 100.0))


func test_espionage_needs_a_weakness() -> void:
	var clean := _person([], {"loyalty_to_regime": -20})
	var weak := _person(["greedy", "gambler"], {"loyalty_to_regime": -20, "bribe_susceptibility": 80, "blackmail_vulnerability": 70})
	var incorruptible := _person(["incorruptible", "greedy", "gambler"], {"loyalty_to_regime": -20, "bribe_susceptibility": 80, "blackmail_vulnerability": 70})
	assert_true(Motives.espionage_readiness(clean) < Motives.ESPIONAGE_READINESS, "a clean official says no")
	assert_true(Motives.espionage_readiness(weak) >= Motives.ESPIONAGE_READINESS, "greed and debts open the door")
	assert_true(Motives.espionage_readiness(incorruptible) < Motives.ESPIONAGE_READINESS, "incorruptible slams it shut")


func test_nobody_plots_in_a_loyal_country() -> void:
	var game := _new_game(1)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	for c: Character in session.world.characters.values():
		if not c.has_trait("loyalist"):
			c.trait_ids.append("loyalist")
		c.attributes["loyalty_to_regime"] = 80
	sim.advance(24 * 365 * 2)
	assert_eq(session.actors.active_plans("coup_plot").size() + session.actors.plans.values().filter(
			func(p: Dictionary) -> bool: return p["type"] == "coup_plot").size(), 0, "no coup plots")
	for c: Character in session.world.characters.values():
		assert_eq(c.secret_employer, "", "nobody sold out")


# --- Plans -------------------------------------------------------------------

func test_grievance_drifts_toward_the_baseline() -> void:
	var game := _new_game(2)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var actors: ActorSystem = game[2]
	var c := _home_person(session, "general")
	session.actors.grievance[c.id] = 100.0
	sim.advance(24 * 365)
	assert_true(actors.grievance_of(c) < 90.0, "grievance fades without new reasons")


func test_a_coup_plot_runs_its_steps_and_resolves() -> void:
	var game := _new_game(3)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	var actors: ActorSystem = game[2]
	var plotter := _home_person(session, "general")
	plotter.trait_ids.assign(["brave"])   # nobody gets cold feet... mostly
	var plan := actors.start_plan("coup_plot", plotter.id)
	sim.advance(24 * 400)
	assert_ne(plan["status"], "active", "the plot reached an end within 400 days")
	assert_true(["succeeded", "failed", "exposed", "aborted"].has(plan["status"]), "known outcome: " + plan["status"])
	assert_true(session.actors.traces.size() > 0, "it left traces")


func test_a_successful_coup_changes_the_government() -> void:
	var game := _new_game(4)
	var session: GameSession = game[0]
	var actors: ActorSystem = game[2]
	var plotter := _home_person(session, "general")
	var old_leader_id := session.world.home_country().leader_id
	var plan := actors.start_plan("coup_plot", plotter.id)
	var changed := [false]
	actors.government_changed.connect(func(_o: String, _n: String) -> void: changed[0] = true)
	actors._change_government(plotter, plan)
	assert_true(changed[0], "signal")
	assert_eq(session.world.home_country().leader_id, plotter.id, "the plotter rules")
	assert_eq(plotter.role, "head_of_state")
	assert_eq(session.world.home_country().regime_type, "military_junta", "a general's coup makes a junta")
	assert_eq(session.world.get_character(old_leader_id).status, "exiled")
	for g: Group in session.world.groups.values():
		assert_ne(g.commander_id, plotter.id, "the plotter's old command has a new commander")
	var kept := session.service.end_reason == ""
	assert_true(kept == (session.phase != GamePhase.Id.GAME_OVER), "either kept in office or the run is over")


func test_a_refused_approach_can_expose_a_plot() -> void:
	var game := _new_game(5)
	var session: GameSession = game[0]
	var actors: ActorSystem = game[2]
	var plotter := _home_person(session, "general")
	# Everyone else is a loyal, honest reporter.
	for c: Character in session.world.characters.values():
		if c != plotter:
			c.trait_ids.assign(["loyalist", "honest"])
	var plan := actors.start_plan("coup_plot", plotter.id)
	for i in 20:
		actors._recruit_conspirators(plan)
		if plan["status"] != "active":
			break
	assert_true(["exposed", "aborted"].has(plan["status"]), "loyalists will not join: " + plan["status"])
	if plan["status"] == "exposed":
		assert_eq(plotter.status, "arrested")


func test_foreign_recruitment_turns_only_the_weak() -> void:
	var game := _new_game(6)
	var session: GameSession = game[0]
	var actors: ActorSystem = game[2]
	var service := session.world.groups.values().filter(func(g: Group) -> bool: return g.type_id == "foreign_service")[0] as Group
	var weak := _home_person(session, "minister")
	weak.trait_ids.assign(["greedy", "gambler", "treacherous"])
	weak.attributes["loyalty_to_regime"] = -50
	weak.attributes["bribe_susceptibility"] = 90
	var strong := _home_person(session, "general")
	strong.trait_ids.assign(["loyalist", "incorruptible"])
	for target in [weak, strong]:
		var plan := actors.start_plan("recruit_official", service.commander_id, {"target_id": target.id, "sponsor_id": service.country_id})
		plan["step"] = 1   # straight to the approach
		actors._recruit_step(plan, "approach")
	assert_eq(weak.secret_employer, service.country_id, "the greedy gambler took the money")
	assert_eq(strong.secret_employer, "", "the incorruptible loyalist refused")


func test_rivals_only_move_against_a_weak_director() -> void:
	var game := _new_game(7)
	var session: GameSession = game[0]
	var actors: ActorSystem = game[2]
	var rival := _home_person(session, "minister")
	rival.attributes["ambition"] = 95
	session.actors.grievance[rival.id] = 90.0
	var action := registry.get_entry("actor_actions", "undermine_director")
	var needs := {"survival": 10.0, "growth": 90.0, "impact": 10.0}
	session.service.trust = 90
	assert_false(actors._can(rival, action, needs), "no intrigue against a trusted Director")
	session.service.trust = 30
	assert_true(actors._can(rival, action, needs), "a weak Director attracts intrigue")


func test_actor_state_survives_save_and_load() -> void:
	var game := _new_game(8)
	var session: GameSession = game[0]
	var actors: ActorSystem = game[2]
	var plotter := _home_person(session, "general")
	var plan := actors.start_plan("coup_plot", plotter.id)
	plotter.secret_employer = "country_2"
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.actors.plans.size(), 1, "plan kept")
	assert_eq(loaded.actors.plans[plan["id"]]["step_due"], plan["step_due"], "schedule kept")
	assert_eq(loaded.world.get_character(plotter.id).secret_employer, "country_2", "secret employer kept")
	assert_eq(loaded.actors.grievance.size(), session.actors.grievance.size(), "grievances kept")


func test_same_seed_same_history() -> void:
	var a: Array = _new_game(9)
	var b: Array = _new_game(9)
	(a[1] as Simulation).advance(24 * 365)
	(b[1] as Simulation).advance(24 * 365)
	assert_eq(JSON.stringify((a[0] as GameSession).actors.to_dict()), JSON.stringify((b[0] as GameSession).actors.to_dict()), "deterministic")


# --- Needs and actions ---------------------------------------------------------

func test_needs_follow_the_world() -> void:
	var game := _new_game(11)
	var session: GameSession = game[0]
	var c := _home_person(session, "general")
	var calm := Needs.compute(c, session, 30.0, {})
	session.actors.alerted[c.id] = session.tick + 1000
	session.actors.fear[c.id] = 1.0
	var threatened := Needs.compute(c, session, 30.0, {})
	assert_true(threatened["survival"] > calm["survival"] + 30.0, "being watched and afraid raises the need to survive")


func test_motivation_grows_with_needs() -> void:
	var w := {"survival": 1.0, "growth": 1.0, "impact": 1.0}
	var low := Needs.motivation({"survival": 20.0, "growth": 20.0, "impact": 20.0}, w)
	var high := Needs.motivation({"survival": 90.0, "growth": 20.0, "impact": 20.0}, w)
	assert_true(high > low * 3.0, "one pressing need outweighs several mild ones (squared)")


func test_a_frightened_conspirator_flees_or_lies_low() -> void:
	var fled := 0
	var hid := 0
	for seed_value in range(30, 42):
		var game := _new_game(seed_value)
		var session: GameSession = game[0]
		var actors: ActorSystem = game[2]
		var c := _home_person(session, "general")
		c.trait_ids.assign(["cowardly", "cautious"])
		var plan := actors.start_plan("coup_plot", c.id)
		plan["step"] = 3
		session.actors.alerted[c.id] = session.tick + 24 * 90
		session.actors.fear[c.id] = 1.0
		var needs := Needs.compute(c, session, 70.0, {"fall": 0.0, "crackdown": 0.5, "director": 0.0})
		var w := Needs.weights(c)
		var best := ""
		var best_score := -999.0
		for a in registry.get_all("actor_actions"):
			if actors._can(c, a, needs):
				var score := actors._score(c, a, needs, w, {"fall": 0.0})
				if score > best_score:
					best = a["id"]
					best_score = score
		if best == "flee":
			fled += 1
		elif best in ["lie_low", "betray_plot"]:
			hid += 1
	assert_true(fled + hid >= 10, "a cornered coward looks to survival first (%d fled, %d hid or betrayed)" % [fled, hid])


func test_actors_act_and_learn() -> void:
	var game := _new_game(12)
	var session: GameSession = game[0]
	var sim: Simulation = game[1]
	sim.advance(24 * 365)
	var acted := 0
	for id in session.actors.conduct:
		acted += session.actors.conduct[id].size()
	assert_true(acted >= 5, "people do things over a year (%d actions)" % acted)
	assert_false(session.actors.experience.is_empty(), "and remember how it went")
