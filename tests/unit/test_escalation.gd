extends "res://tests/test_case.gd"
## The escalation ladder: real and shown rungs, the taboo, our readings, and the
## government's requests for an assessment.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, esc, stations]
func _game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	var sim := Simulation.new(session)
	var opportunities := OpportunitySystem.new(sim, registry)
	var stations := StationSystem.new(sim, registry)
	stations.opportunities = opportunities
	opportunities.stations = stations
	var esc := EscalationSystem.new(sim, registry)
	esc.stations = stations
	sim.add_system(esc)
	session.service.money = 5000
	session.service.trust = 50
	return [session, sim, esc, stations]


func _foreign_power(g: Array) -> String:
	var session: GameSession = g[0]
	for id in (g[2] as EscalationSystem).powers():
		if id != session.world.home_country_id:
			return id
	return ""


func test_two_powers_on_the_ladder() -> void:
	var g := _game(1)
	var esc: EscalationSystem = g[2]
	assert_eq(esc.powers().size(), 2)
	for i in 36:
		esc.on_month(g[1])
		for id in esc.powers():
			var s := esc.state_of(id)
			assert_true(int(s["real"]) >= 0 and int(s["real"]) <= EscalationSystem.TOP)
			assert_true(int(s["shown"]) >= 0 and int(s["shown"]) <= EscalationSystem.TOP)
			assert_true(int(s["real"]) <= int(s["taboo"]), "the taboo moves with whoever crosses it")


func test_tension_pushes_them_up() -> void:
	var calm := _game(2)
	var tense := _game(2)
	(tense[0] as GameSession).story.tension_until = 10 ** 9
	for i in 24:
		(calm[2] as EscalationSystem).on_month(calm[1])
		(tense[2] as EscalationSystem).on_month(tense[1])
	var a := 0
	var b := 0
	for id in (calm[2] as EscalationSystem).powers():
		a += int((calm[2] as EscalationSystem).state_of(id)["real"])
		b += int((tense[2] as EscalationSystem).state_of(id)["real"])
	assert_true(b > a, "tense times climb higher (%d vs %d)" % [b, a])


func test_without_eyes_we_know_only_what_is_shown() -> void:
	var g := _game(3)
	var esc: EscalationSystem = g[2]
	var power := _foreign_power(g)
	var s := esc.state_of(power)
	s["real"] = 4
	s["shown"] = 2
	esc._read(power)
	assert_eq(float(s["estimate"]), 2.0)
	assert_true(esc.estimate_words(power).contains("only what they show"))


func test_a_station_finds_hidden_escalation() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	var esc: EscalationSystem = g[2]
	var power := _foreign_power(g)
	var st := (g[3] as StationSystem).open_station(power, 3, 5)
	st["network"] = 100.0
	var s := esc.state_of(power)
	s["real"] = 4
	s["shown"] = 3
	var trust := session.service.trust
	esc._read(power)
	assert_true(float(s["estimate"]) > 3.0, "closer to the truth")
	assert_eq(int(s["found"]), 4)
	assert_eq(session.service.trust, trust + EscalationSystem.FOUND_TRUST)
	esc._read(power)
	assert_eq(session.service.trust, trust + EscalationSystem.FOUND_TRUST, "only once per rung")


func test_a_sudden_jump_brings_a_request_and_a_right_answer_pays() -> void:
	var g := _game(5)
	var session: GameSession = g[0]
	var esc: EscalationSystem = g[2]
	var power := _foreign_power(g)
	var s := esc.state_of(power)
	s["real"] = 2
	s["shown"] = 4
	esc._maybe_ask(power, 1)
	assert_false(esc.pending().is_empty(), "the government asks")
	var trust := session.service.trust
	esc.answer("bluff")
	assert_eq(session.service.trust, trust + EscalationSystem.TRUST_RIGHT)
	assert_true(esc.pending().is_empty())


func test_a_false_alarm_costs_most() -> void:
	var g := _game(6)
	var session: GameSession = g[0]
	var esc: EscalationSystem = g[2]
	var power := _foreign_power(g)
	var s := esc.state_of(power)
	s["real"] = 2
	s["shown"] = 4
	esc._maybe_ask(power, 1)
	var trust := session.service.trust
	var stability := session.world.home_country().stability
	esc.answer("real")
	assert_eq(session.service.trust, trust + EscalationSystem.TRUST_FALSE_ALARM)
	assert_true(session.world.home_country().stability < stability)


func test_silence_is_noticed() -> void:
	var g := _game(7)
	var session: GameSession = g[0]
	var esc: EscalationSystem = g[2]
	var power := _foreign_power(g)
	var s := esc.state_of(power)
	s["real"] = 5
	s["shown"] = 5
	esc._maybe_ask(power, 2)
	var trust := session.service.trust
	(g[1] as Simulation).advance(EscalationSystem.ANSWER_DAYS * 24 + 1)
	assert_true(esc.pending().is_empty())
	assert_true(session.service.trust < trust)


func test_escalation_survives_saving() -> void:
	var g := _game(8)
	var session: GameSession = g[0]
	var esc: EscalationSystem = g[2]
	var power := _foreign_power(g)
	esc.state_of(power)["real"] = 3
	esc.state_of(power)["shown"] = 5
	esc._maybe_ask(power, 1)
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(int(loaded.service.escalation[power]["real"]), 3)
	assert_eq(str(loaded.service.assessment["country_id"]), power)
	var r: Dictionary = loaded.knowledge.reports[-1]
	assert_eq(str(r["assessment"]), power, "the request report keeps its link")
