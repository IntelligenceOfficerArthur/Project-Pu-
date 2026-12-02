extends "res://tests/test_case.gd"
## The Director and home politics: need, deputy, personal contact, legality, signals.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, politics, opportunities, actors, actions, agenda]
func _game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	var sim := Simulation.new(session)
	var opportunities := OpportunitySystem.new(sim, registry)
	sim.add_system(opportunities)
	var actors := ActorSystem.new(sim, registry)
	sim.add_system(actors)
	var actions := ActionSystem.new(sim, registry, actors)
	actions.opportunities = opportunities
	sim.add_system(actions)
	var politics := PoliticsSystem.new(sim, registry)
	politics.opportunities = opportunities
	sim.add_system(politics)
	opportunities.fight_started.connect(politics.on_fight_started)
	var agenda := AgendaSystem.new(sim, registry)
	agenda.politics = politics
	actors.initialize()
	session.service.money = 5000
	session.service.red_tape = 10
	return [session, sim, politics, opportunities, actors, actions, agenda]


func _home(session: GameSession, role: String) -> Character:
	for c in session.world.characters_in(session.world.home_country_id):
		if c.role == role and c.status == "active":
			return c
	return null


func _foreign_service(session: GameSession) -> String:
	for c: Country in session.world.countries.values():
		if c.id != session.world.home_country_id and c.is_superpower:
			return c.id
	return ""


func test_threats_raise_need_and_need_shapes_the_budget() -> void:
	var g := _game(1)
	var session: GameSession = g[0]
	var politics: PoliticsSystem = g[2]
	var need := session.service.need
	politics.on_report({"kind": "news", "event": "bombing", "title": "x"})
	assert_true(session.service.need > need, "a bombing makes the service needed")
	session.service.need = 100.0
	var high := politics.budget_factor()
	session.service.need = 0.0
	assert_true(politics.budget_factor() < high, "no threat, less money")
	# Quiet months: need falls toward (and below) the baseline.
	session.service.need = 80.0
	politics.on_month(g[1])
	assert_true(session.service.need < 80.0)


func test_a_friend_in_government_softens_the_review() -> void:
	var g := _game(2)
	var session: GameSession = g[0]
	var politics: PoliticsSystem = g[2]
	var minister := _home(session, "minister")
	assert_eq(politics.contact_blocker(minister), "")
	assert_ne(politics.contact_blocker(_home(session, "journalist")), "", "not just anyone")
	assert_true(politics.cultivate_contact(minister))
	assert_eq(politics.review_cushion(2), 0, "not yet established")
	(g[1] as Simulation).advance(24 * 120)
	assert_true(session.service.personal_contact.get("established", false), "established within a few months")
	assert_eq(politics.review_cushion(2), 2 * PoliticsSystem.REVIEW_CUSHION)
	# Only one at a time.
	var general := _home(session, "general")
	assert_true(politics.cultivate_contact(general))
	assert_eq(str(session.service.personal_contact["character_id"]), general.id)
	assert_eq(politics.review_cushion(2), 0, "the old friendship is set aside")


func test_a_fallen_friend_tars_the_director() -> void:
	var g := _game(3)
	var session: GameSession = g[0]
	var politics: PoliticsSystem = g[2]
	var minister := _home(session, "minister")
	politics.cultivate_contact(minister)
	session.service.personal_contact["established"] = true
	minister.status = "arrested"
	var trust := session.service.trust
	politics.on_month(g[1])
	assert_true(session.service.trust < trust)
	assert_true(session.service.personal_contact.is_empty())


func test_work_without_a_warrant_is_a_skeleton_that_can_come_out() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	var politics: PoliticsSystem = g[2]
	var opportunities: OpportunitySystem = g[3]
	var target := _home(session, "minister")
	var o := {}
	for t in registry.get_all("opportunities"):
		if int(t.get("cost", {}).get("red_tape", 0)) > 0:
			o = opportunities.create(str(t["id"]), target.id)
			if not o.is_empty() and int(o["cost"]["red_tape"]) > 0:
				break
	assert_false(o.is_empty(), "a lead that needs a warrant")
	session.service.red_tape = 0
	assert_ne(opportunities.shortfall(o), "", "no warrant, no legal way")
	assert_eq(opportunities.shortfall_without_warrant(o), "")
	assert_true(opportunities.accept(int(o["id"]), true))
	assert_eq(politics.hidden_skeletons().size(), 1, "an illegal act on file")
	var trust := session.service.trust
	politics._skeletons_surface(1.0)
	assert_true(session.service.trust < trust, "when it comes out, confidence falls")
	assert_eq(politics.hidden_skeletons().size(), 0)


func test_an_arrest_without_a_warrant() -> void:
	var g := _game(5)
	var session: GameSession = g[0]
	var politics: PoliticsSystem = g[2]
	var actions: ActionSystem = g[5]
	var general := _home(session, "general")
	session.knowledge.add_suspicion(general.id, "conspiracy", 0.5, 1)
	session.service.red_tape = 0
	assert_ne(actions.shortfall(actions.cost_for("arrest", general)), "")
	assert_false(actions.order_against("arrest", general, true).is_empty())
	assert_eq(politics.hidden_skeletons().size(), 1)


func test_signals_between_services() -> void:
	var g := _game(6)
	var session: GameSession = g[0]
	var politics: PoliticsSystem = g[2]
	var opportunities: OpportunitySystem = g[3]
	var enemy := _foreign_service(session)
	assert_ne(politics.signal_blocker(enemy), "", "no fight, nothing to signal")
	var need := session.service.need
	opportunities.start_fight(enemy, 180, "a test")
	assert_true(session.service.need > need, "a fight makes the service needed")
	assert_eq(politics.signal_blocker(enemy), "")
	# An olive branch answered with calm always ends the fight.
	session.service.signals_in[enemy] = {"kind": "olive", "tick": session.tick}
	politics.send_signal(enemy, "calm")
	assert_false(opportunities.in_fight(enemy), "the fight is over")
	# A warning with leverage (one of their agents turned) usually works; without, it may escalate.
	opportunities.start_fight(enemy, 180, "again")
	session.service.signal_cooldowns.clear()
	session.service.double_agents["x"] = {"employer": enemy, "since": 0}
	assert_true(politics.leverage_over(enemy))
	politics.send_signal(enemy, "warn")
	assert_ne(politics.signal_blocker(enemy), "", "one message at a time")


func test_the_deputy_is_offered_after_a_fall_but_tainted() -> void:
	var g := _game(7)
	var session: GameSession = g[0]
	var politics: PoliticsSystem = g[2]
	var agency := AgencySystem.new(g[1], registry)
	var candidates := agency.offer_candidates()
	agency.appoint(candidates[0], true)
	var deputy := politics.deputy()
	assert_true(deputy != null, "the officer corps has a head")
	agency.dismiss_chief("The government lost confidence in the Director.")
	assert_true(session.agency.candidates.has(deputy.id), "the deputy is offered")
	assert_true(agency.candidate_dossier(deputy.id)["body"].contains("THE DEPUTY"))
	assert_true(agency.appoint(deputy.id))
	assert_eq(session.world.player_character_id, deputy.id)
	assert_eq(session.service.trust, AgencySystem.NEW_CHIEF_TRUST - AgencySystem.TAINT + int(registry.get_entry("chief_backgrounds", "career_officer").get("effects", {}).get("trust", 0)))
	assert_ne(politics.deputy(), deputy, "a new head of the officer corps")
	agency.dismiss_chief("A coup brought someone to power.")
	assert_false(session.agency.candidates.has(politics.deputy().id), "no deputy after a coup")


func test_politics_survives_saving() -> void:
	var g := _game(8)
	var session: GameSession = g[0]
	var politics: PoliticsSystem = g[2]
	politics.cultivate_contact(_home(session, "minister"))
	PoliticsSystem.record(session.service, 5, "did something", "illegal")
	session.service.need = 66.0
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.service.need, 66.0)
	assert_eq(loaded.service.skeletons.size(), 1)
	assert_false(loaded.service.personal_contact.is_empty())
