extends "res://tests/test_case.gd"
## Captured spies: ours to decide (interrogate, try, execute, exchange, release,
## turn) and ours held abroad.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, captives, actions, opportunities]
func _game(seed_value: int, regime: String = "") -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	if regime != "":
		session.world.home_country().regime_type = regime
	var sim := Simulation.new(session)
	var opportunities := OpportunitySystem.new(sim, registry)
	sim.add_system(opportunities)
	var actors := ActorSystem.new(sim, registry)
	var actions := ActionSystem.new(sim, registry, actors)
	sim.add_system(actions)
	var captives := CaptiveSystem.new(sim, registry)
	captives.actions = actions
	captives.opportunities = opportunities
	sim.add_system(captives)
	actors.initialize()
	session.service.money = 5000
	session.service.red_tape = 100
	session.service.trust = 50
	return [session, sim, captives, actions, opportunities]


func _foreign(session: GameSession) -> String:
	for c: Country in session.world.countries.values():
		if c.id != session.world.home_country_id:
			return c.id
	return ""


## Arrests a home official who really is a foreign agent.
func _caught(g: Array, role: String = "minister") -> Character:
	var session: GameSession = g[0]
	for c in session.world.characters_in(session.world.home_country_id):
		if c.role == role and c.status == "active":
			c.secret_employer = _foreign(session)
			(g[3] as ActionSystem).resolve_arrest(c)
			return c
	return null


func test_arresting_a_foreign_agent_takes_a_prisoner() -> void:
	var g := _game(1)
	var captives: CaptiveSystem = g[2]
	var c := _caught(g)
	assert_false(captives.captive_of(c.id).is_empty(), "held")
	assert_eq(captives.held().size(), 1)


func test_interrogation_takes_time_and_can_name_others() -> void:
	var g := _game(2)
	var session: GameSession = g[0]
	var captives: CaptiveSystem = g[2]
	var c := _caught(g)
	var other: Character = null
	for x in session.world.characters_in(session.world.home_country_id):
		if x.role == "general" and x.status == "active":
			other = x
	other.secret_employer = c.secret_employer
	var money := session.service.money
	assert_true(captives.interrogate(c.id))
	assert_true(session.service.money < money, "costs money")
	assert_true(session.service.field_man_hours() > 0, "officers busy")
	assert_ne(captives.blocker(captives.captive_of(c.id), "interrogate"), "", "one session at a time")
	var reports := session.knowledge.reports.size()
	(g[1] as Simulation).advance(CaptiveSystem.INTERROGATE_DAYS * 24 + 1)
	assert_true(session.knowledge.reports.size() > reports, "a report on what was said")
	assert_eq(session.service.field_man_hours(), 0, "officers freed")
	assert_eq(int(captives.captive_of(c.id)["rounds"]), 1)


func test_harsh_interrogation_is_a_skeleton_in_a_democracy() -> void:
	var g := _game(3, "established_democracy")
	var session: GameSession = g[0]
	var captives: CaptiveSystem = g[2]
	var c := _caught(g)
	captives.interrogate(c.id, true)
	assert_false(session.service.skeletons.is_empty())
	assert_eq(str(session.service.skeletons[-1]["severity"]), "illegal")


func test_execution_is_barred_in_a_democracy_and_bitter_elsewhere() -> void:
	var g := _game(4, "established_democracy")
	var captives: CaptiveSystem = g[2]
	var c := _caught(g)
	assert_ne(captives.blocker(captives.captive_of(c.id), "execute"), "")
	assert_false(captives.execute(c.id))

	var g2 := _game(5, "military_junta")
	var captives2: CaptiveSystem = g2[2]
	var c2 := _caught(g2)
	assert_true(captives2.execute(c2.id))
	assert_eq(c2.status, "dead")
	assert_true((g2[4] as OpportunitySystem).in_fight(c2.secret_employer), "a long fight")


func test_trial_and_release() -> void:
	var g := _game(6)
	var session: GameSession = g[0]
	var captives: CaptiveSystem = g[2]
	var c := _caught(g)
	var trust := session.service.trust
	assert_true(captives.trial(c.id))
	assert_eq(session.service.trust, trust + CaptiveSystem.TRUST_TRIAL)
	assert_eq(c.status, "imprisoned")
	var c2 := _caught(g, "general")
	assert_true(captives.release(c2.id))
	assert_eq(c2.status, "expelled")
	assert_true(captives.held().is_empty())


func test_exchange_needs_one_of_ours_held_by_them() -> void:
	var g := _game(7)
	var session: GameSession = g[0]
	var captives: CaptiveSystem = g[2]
	var c := _caught(g)
	assert_ne(captives.blocker(captives.captive_of(c.id), "exchange"), "", "they hold none of ours")
	var ours: Character = session.world.characters_in(c.secret_employer)[0]
	ours.status = "arrested"
	CaptiveSystem.lost_abroad(session.service, ours.id, c.secret_employer, session.tick, "source")
	assert_eq(captives.blocker(captives.captive_of(c.id), "exchange"), "")
	assert_true(captives.exchange(c.id))
	assert_eq(ours.status, "resettled", "our source is safe")
	assert_true(captives.ours_held().is_empty())


func test_turning_a_prisoner() -> void:
	var g := _game(8)
	var session: GameSession = g[0]
	var captives: CaptiveSystem = g[2]
	var c := _caught(g)
	assert_true(captives.turn(c.id))
	if session.service.double_agents.has(c.id):
		assert_eq(c.status, "active", "back in place")
	else:
		assert_ne(captives.blocker(captives.captive_of(c.id), "interrogate"), "", "refused: nothing more to get")


func test_harsh_regimes_may_execute_ours() -> void:
	var g := _game(9)
	var session: GameSession = g[0]
	var captives: CaptiveSystem = g[2]
	var country := session.world.get_country(_foreign(session))
	country.regime_type = "military_junta"
	var ours: Character = session.world.characters_in(country.id)[0]
	CaptiveSystem.lost_abroad(session.service, ours.id, country.id, session.tick, "source")
	for i in 400:
		captives.on_month(g[1])
		if captives.ours_held().is_empty():
			break
	assert_true(captives.ours_held().is_empty(), "sooner or later")
	assert_eq(ours.status, "dead")


func test_captives_survive_saving() -> void:
	var g := _game(10)
	var session: GameSession = g[0]
	_caught(g)
	CaptiveSystem.lost_abroad(session.service, "x", _foreign(session), session.tick, "officer")
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.service.captives.size(), 1)
	assert_eq(loaded.service.held_abroad.size(), 1)
	assert_eq(int(loaded.service.captives[0]["rounds"]), 0)
