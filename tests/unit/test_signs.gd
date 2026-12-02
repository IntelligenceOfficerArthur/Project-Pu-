extends "res://tests/test_case.gd"
## Leads as traces: signs of real activity, noise, plants, follow-ups, risk.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, opportunities, actors]
func _new_game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	var sim := Simulation.new(session)
	var opportunities := OpportunitySystem.new(sim, registry)
	var actors := ActorSystem.new(sim, registry)
	actors.trace_left.connect(opportunities.on_trace)
	actors.initialize()
	session.service.money = 10000
	session.service.red_tape = 1000
	return [session, sim, opportunities, actors]


func _home(session: GameSession, role: String, skip: Array = []) -> Character:
	for c in session.world.characters_in(session.world.home_country_id):
		if c.role == role and c.status == "active" and not skip.has(c.id):
			return c
	return null


## Accepts and runs a lead to completion. Returns the last report about the target.
func _run(game: Array, o: Dictionary) -> Dictionary:
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	assert_true(system.accept(o["id"]), "accepted " + str(o.get("template")))
	(game[1] as Simulation).advance(int(registry.get_entry("opportunities", o["template"])["duration_days"]) * 24)
	var reports := session.knowledge.reports_on(o["target_id"])
	return reports[-1] if not reports.is_empty() else {}


func _no_risk(template_ids: Array) -> void:
	for id in template_ids:
		registry.get_entry("opportunities", id)["risk"] = 0.0


func test_suspicion_combines_evidence() -> void:
	var k := Knowledge.new()
	assert_eq(k.suspicion("x", "conspiracy"), 0.0)
	k.add_suspicion("x", "conspiracy", 0.5, 1)
	assert_true(absf(k.suspicion("x", "conspiracy") - 0.5) < 0.001)
	k.add_suspicion("x", "conspiracy", 0.5, 2)
	assert_true(absf(k.suspicion("x", "conspiracy") - 0.75) < 0.001, "two independent pieces: 75%")
	assert_eq(Knowledge.suspicion_words(0.75), "probably")
	assert_eq(Knowledge.suspicion_words(0.1), "faintly")


func test_real_traces_can_become_leads() -> void:
	var game := _new_game(1)
	var session: GameSession = game[0]
	var actors: ActorSystem = game[3]
	var plotter := _home(session, "general")
	var plan := actors.start_plan("coup_plot", plotter.id)
	var created := [0]
	(game[2] as OpportunitySystem).opportunity_added.connect(func(_o: Dictionary) -> void: created[0] += 1)
	for i in 60:
		actors.trace_left.emit({"tick": 0, "plan_id": plan["id"], "character_id": plotter.id, "kind": "night_meetings"})
		for o in session.opportunities.with_status(OpportunityBoard.OPEN):
			session.opportunities.remove(o["id"])
	assert_true(created[0] > 5, "night meetings are noticed now and then (%d of 60)" % created[0])


func test_a_real_conspiracy_is_confirmed() -> void:
	var game := _new_game(2)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	_no_risk(["night_drives"])
	var plotter := _home(session, "general")
	(game[3] as ActorSystem).start_plan("coup_plot", plotter.id)
	for i in 6:   # each confirms with ~70%; two confirmations are enough
		_run(game, system.create("night_drives", plotter.id))
	assert_true(session.knowledge.suspicion(plotter.id, "conspiracy") >= 0.63, "probably conspiring after a few confirmations")


func test_an_innocent_is_usually_cleared() -> void:
	var game := _new_game(3)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	_no_risk(["night_drives"])
	var innocent := _home(session, "general")
	for i in 4:
		var report := _run(game, system.create("night_drives", innocent.id))
		assert_false(str(report.get("body", "")).contains("holds up"), "no confirmation for an innocent")
	assert_true(session.knowledge.suspicion(innocent.id, "conspiracy") < 0.63, "not suspected")


func test_planted_leads_frame_the_innocent() -> void:
	var game := _new_game(4)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	_no_risk(["embassy_side_door"])
	var loyal := _home(session, "minister")
	var o := system.create("embassy_side_door", loyal.id, {"planted": true, "planted_by": "country_2"})
	var report := _run(game, o)
	assert_true(report.get("planted", false), "the report is secretly planted")
	assert_true(session.knowledge.suspicion(loyal.id, "foreign_agent") > 0.0, "suspicion on an innocent")
	assert_eq(loyal.secret_employer, "", "who is in fact innocent")


func test_follow_the_money_names_the_real_employer() -> void:
	var game := _new_game(5)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	_no_risk(["follow_the_money"])
	var agent := _home(session, "minister")
	var employer := ""
	for c: Country in session.world.countries.values():
		if c.is_superpower:
			employer = c.id
	agent.secret_employer = employer
	_run(game, system.create("follow_the_money", agent.id))
	assert_true(session.knowledge.suspicion(agent.id, "foreign_agent") >= 0.4, "suspected")
	assert_eq(session.knowledge.suspicion_detail(agent.id, "foreign_agent"), employer, "the right employer")


func test_watching_the_meeting_place_reveals_conspirators() -> void:
	var game := _new_game(6)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	_no_risk(["watch_meeting_place"])
	var plotter := _home(session, "general")
	var friend := _home(session, "military_intelligence_chief")
	var plan := (game[3] as ActorSystem).start_plan("coup_plot", plotter.id)
	plan["members"].append(friend.id)
	for i in 3:
		_run(game, system.create("watch_meeting_place", plotter.id))
	assert_true(session.knowledge.suspicion(friend.id, "conspiracy") > 0.0, "the fellow conspirator was seen")


func test_a_confirmed_sign_opens_follow_ups() -> void:
	var game := _new_game(7)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	_no_risk(["night_drives"])
	var plotter := _home(session, "general")
	(game[3] as ActorSystem).start_plan("coup_plot", plotter.id)
	var follow_up := false
	for i in 6:
		_run(game, system.create("night_drives", plotter.id))
		for o in session.opportunities.entries.values():
			if ["watch_meeting_place", "tap_plotter"].has(o["template"]):
				follow_up = true
	assert_true(follow_up, "watch or tap offered after a confirmation")


func test_a_mishap_alerts_the_target_who_lies_low() -> void:
	var game := _new_game(8)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	var actors: ActorSystem = game[3]
	registry.get_entry("opportunities", "night_drives")["risk"] = 1.0
	var plotter := _home(session, "general")
	var plan := actors.start_plan("coup_plot", plotter.id)
	var report := {}
	for i in 10:   # risk is capped below 100%
		report = _run(game, system.create("night_drives", plotter.id))
		if report.get("kind") == "mishap":
			break
	registry.get_entry("opportunities", "night_drives")["risk"] = 0.15
	assert_eq(report.get("kind"), "mishap", "the operation was compromised")
	assert_true(session.actors.is_alerted(plotter.id, session.tick), "the plotter knows")
	var due_before := int(plan["step_due"])
	plan["step_due"] = session.tick
	actors.on_day(game[1])
	assert_true(int(plan["step_due"]) > session.tick, "the plan waits while they lie low")
	assert_eq(plan["status"], "active")


func test_risk_words_do_not_reveal_hidden_traits() -> void:
	var game := _new_game(9)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	var a := _home(session, "general")
	var o := system.create("tap_plotter", a.id)
	var before := system.risk_words(o)
	a.trait_ids.append("paranoid")
	assert_eq(system.risk_words(o), before, "the shown risk ignores what the service cannot know")
	assert_true(system.true_risk(o) > float(registry.get_entry("opportunities", "tap_plotter")["risk"]), "but the real risk is higher")


func test_suspicions_and_alerts_survive_save_and_load() -> void:
	var game := _new_game(10)
	var session: GameSession = game[0]
	var c := _home(session, "general")
	session.knowledge.add_suspicion(c.id, "conspiracy", 0.5, 3, "")
	session.actors.alerted[c.id] = 999
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_true(absf(loaded.knowledge.suspicion(c.id, "conspiracy") - 0.5) < 0.001, "suspicion kept")
	assert_true(loaded.actors.is_alerted(c.id, 10), "alert kept")


func test_no_planted_leads_outside_a_tradecraft_fight() -> void:
	var game := _new_game(5)
	var session: GameSession = game[0]
	var system: OpportunitySystem = game[2]
	for i in 24:
		system._plant_leads()
	var planted := session.opportunities.entries.values().filter(func(o: Dictionary) -> bool: return o.get("planted", false))
	assert_eq(planted.size(), 0, "no fight, no plants")
	var hostile: Country = null
	for c: Country in session.world.countries.values():
		if c.id != session.world.home_country_id:
			hostile = c
	system.start_fight(hostile.id, 365, "a test")
	assert_true(system.in_fight(hostile.id))
	for i in 24:
		system._plant_leads()
	planted = session.opportunities.entries.values().filter(func(o: Dictionary) -> bool: return o.get("planted", false))
	assert_true(planted.size() > 0, "in a fight, the other side plants false trails")
