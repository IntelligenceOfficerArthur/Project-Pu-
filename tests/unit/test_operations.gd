extends "res://tests/test_case.gd"
## Simulated operations: phases, readiness against detection, risk points,
## the defender's reaction, pace, bribes, and what each type yields.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, ops, stations, opportunities]
func _game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	var sim := Simulation.new(session)
	var opportunities := OpportunitySystem.new(sim, registry)
	sim.add_system(opportunities)
	var stations := StationSystem.new(sim, registry)
	sim.add_system(stations)
	stations.opportunities = opportunities
	opportunities.stations = stations
	var ops := OperationSystem.new(sim, registry)
	ops.stations = stations
	ops.opportunities = opportunities
	sim.add_system(ops)
	session.service.money = 5000
	session.service.red_tape = 10
	session.service.trust = 50
	return [session, sim, ops, stations, opportunities]


func _abroad(session: GameSession) -> Country:
	for c: Country in session.world.countries.values():
		if c.id != session.world.home_country_id and not c.is_superpower and not session.world.characters_in(c.id).is_empty():
			return c
	return null


func _home_person(session: GameSession, role: String = "minister") -> Character:
	for c in session.world.characters_in(session.world.home_country_id):
		if c.role == role and c.status == "active":
			return c
	return null


func _run(g: Array, op: Dictionary) -> void:
	for i in 60:
		if op["status"] != "active":
			return
		(g[1] as Simulation).advance(24)


func test_a_team_must_be_there() -> void:
	var g := _game(1)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	var country := _abroad(session)
	var target: Character = session.world.characters_in(country.id)[0]
	assert_ne(ops.blocker("burglary", target.id), "", "nobody of ours there")
	(g[3] as StationSystem).open_station(country.id, 2, 3)
	assert_eq(ops.blocker("burglary", target.id), "")
	assert_eq(ops.blocker("burglary", _home_person(session).id), "", "at home we are always there")


func test_at_home_it_takes_a_warrant_or_is_illegal() -> void:
	var g := _game(2)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	var target := _home_person(session)
	var warrants := session.service.red_tape
	var op := ops.launch("burglary", target.id)
	assert_false(op.is_empty())
	assert_eq(session.service.red_tape, warrants - 1)
	assert_false(op["illegal"])
	var other := _home_person(session, "general")
	var op2 := ops.launch("burglary", other.id, true)
	assert_true(op2["illegal"])
	assert_eq(str(session.service.skeletons[-1]["severity"]), "illegal")


func test_an_operation_runs_through_its_phases() -> void:
	var g := _game(3)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	var target := _home_person(session)
	var op := ops.launch("burglary", target.id)
	assert_eq(op["phase"], "prepare")
	assert_true(session.service.field_man_hours() > 0, "officers busy")
	(g[1] as Simulation).advance(24 * 5)
	assert_true(float(op["readiness"]) > 0.0, "preparation builds readiness")
	assert_true(float(op["detection"]) > 0.0, "and the other side notices a little")
	_run(g, op)
	assert_ne(op["status"], "active", "finished one way or another")
	assert_eq(session.service.field_man_hours(), 0, "officers freed")


func test_a_clean_burglary_finds_secrets() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	var target := _home_person(session)
	target.secret_employer = ops._some_foreign_power()
	var op := ops.launch("burglary", target.id)
	op["result"] = "clean"
	ops._complete(op)
	assert_eq(op["status"], "done")
	assert_true(session.knowledge.suspicion(target.id, "foreign_agent") >= OperationSystem.DOC_WEIGHT - 0.01)
	var ev: Array = session.service.evidence.get(target.id, [])
	assert_false(ev.is_empty(), "documents in hand")
	assert_eq(str(ev[-1]["level"]), "document")


func test_a_followed_burglary_brings_back_forgeries() -> void:
	var g := _game(5)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	var target := _home_person(session)
	target.secret_employer = ""
	var op := ops.launch("burglary", target.id)
	op["result"] = "followed"
	ops._complete(op)
	assert_true(session.knowledge.suspicion(target.id, "foreign_agent") > 0.0, "false papers point at an innocent")
	assert_false(bool(session.service.evidence[target.id][0]["true"]))


func test_detection_decides_the_reaction() -> void:
	var g := _game(6)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	var country := _abroad(session)
	(g[3] as StationSystem).open_station(country.id, 2, 3)
	var target: Character = session.world.characters_in(country.id)[0]
	var low := ops.launch("burglary", target.id)
	low["detection"] = 10.0
	low["readiness"] = 0.0
	# Force failure with a certain chance: detection low -> abort.
	low["bribe"] = -1.0
	assert_false(ops._risk_point(low, "action"))
	assert_eq(low["status"], "aborted")

	var target2: Character = session.world.characters_in(country.id)[1]
	var high := ops.launch("burglary", target2.id)
	high["detection"] = 90.0
	high["bribe"] = -1.0
	var trust := session.service.trust
	assert_false(ops._risk_point(high, "action"))
	assert_eq(high["status"], "failed", "ambushed")
	assert_true(session.service.trust < trust)
	assert_true((g[4] as OpportunitySystem).in_fight(country.id))
	assert_false(session.service.held_abroad.is_empty(), "one of ours is taken")


func test_pace_and_bribe() -> void:
	var g := _game(7)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	var a := ops.launch("burglary", _home_person(session).id)
	var b := ops.launch("burglary", _home_person(session, "general").id)
	ops.set_pace(int(a["id"]), "fast")
	ops.set_pace(int(b["id"]), "low")
	(g[1] as Simulation).advance(24 * 4)
	assert_true(float(a["detection"]) > float(b["detection"]), "fast is seen more")
	assert_true(float(a["progress"]) > float(b["progress"]), "lying low is slow")
	var money := session.service.money
	assert_true(ops.bribe(int(a["id"])))
	assert_true(session.service.money < money)
	assert_ne(ops.bribe_blocker(a), "", "one guard at a time")
	assert_true(ops.abort(int(b["id"])))
	assert_eq(b["status"], "aborted", "called off before the action: simply stops")


func test_bugging_names_their_agents() -> void:
	var g := _game(8)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	var power := ops._some_foreign_power()
	var agent := _home_person(session)
	agent.secret_employer = power
	var op := ops.launch("bugging", power)
	op["result"] = "clean"
	ops._complete(op)
	assert_ne(ops.blocker("bugging", power), "", "already listening")
	for i in 30:
		(g[1] as Simulation).advance(24 * 7)
		if session.knowledge.suspicion(agent.id, "foreign_agent") > 0.0:
			break
	assert_true(session.knowledge.suspicion(agent.id, "foreign_agent") > 0.0, "overheard")


func test_a_snatch_brings_home_a_captive() -> void:
	var g := _game(9)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	var traitor := _home_person(session)
	var country := _abroad(session)
	traitor.secret_employer = country.id
	traitor.status = "fled"
	assert_eq(ops.where("snatch", traitor.id), country.id, "the traitor is with his masters")
	assert_ne(ops.blocker("snatch", traitor.id), "")
	(g[3] as StationSystem).open_station(country.id, 2, 3)
	var op := ops.launch("snatch", traitor.id)
	assert_false(op.is_empty())
	ops._complete(op)
	assert_eq(traitor.status, "arrested")
	assert_eq(session.service.captives.size(), 1)
	assert_true((g[4] as OpportunitySystem).in_fight(country.id))


func test_evidence_helps_a_pitch() -> void:
	var g := _game(10)
	var session: GameSession = g[0]
	var sources := SourceSystem.new(g[1], registry)
	var country := _abroad(session)
	var c: Character = session.world.characters_in(country.id)[0]
	var before := sources.pitch_chance(c)
	OperationSystem.add_evidence(session.service, c.id, "gambler", "document", 0, true, "a gambler")
	assert_true(sources.pitch_chance(c) > before)


func test_operations_survive_saving() -> void:
	var g := _game(11)
	var session: GameSession = g[0]
	var ops: OperationSystem = g[2]
	ops.launch("burglary", _home_person(session).id)
	OperationSystem.add_evidence(session.service, "x", "addict", "allegation", 5, true, "an addict")
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.service.active_operations().size(), 1)
	assert_eq(int(loaded.service.evidence["x"][0]["tick"]), 5)
