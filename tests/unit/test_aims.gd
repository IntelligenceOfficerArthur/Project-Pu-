extends "res://tests/test_case.gd"
## National aims: chosen from the situation, judged at reviews.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


func _game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	var sim := Simulation.new(session)
	var holds := HoldSystem.new(sim, registry)
	var aims := AimsSystem.new(sim, registry)
	aims.holds = holds
	sim.add_system(aims)
	return [session, sim, aims, holds]


func test_aims_fit_the_situation() -> void:
	var g := _game(1)
	var session: GameSession = g[0]
	var aims: AimsSystem = g[2]
	var home := session.world.home_country()
	home.stability = 30
	home.regime_type = "military_junta"
	var chosen := aims.choose(home)
	assert_eq(chosen[0], "restore_order")
	assert_true(chosen.has("regime_survives"))
	assert_true(chosen.size() <= AimsSystem.MAX_AIMS)
	for id in chosen:
		assert_false(registry.get_entry("national_aims", id).is_empty(), id)


func test_aims_are_judged() -> void:
	var g := _game(2)
	var session: GameSession = g[0]
	var aims: AimsSystem = g[2]
	var home := session.world.home_country()
	home.stability = 30
	home.regime_type = "military_junta"
	aims.set_home_aims(false)
	assert_false(aims.is_met("restore_order"))
	home.stability = 36
	assert_true(aims.is_met("restore_order"), "5 better than when set")
	assert_true(aims.is_met("regime_survives"))
	home.leader_id = "someone_else"
	assert_false(aims.is_met("regime_survives"))
	var result := aims.check()
	assert_eq((result["lines"] as Array).size(), aims.aims_of(home.id).size())


func test_friends_abroad_needs_a_hold() -> void:
	var g := _game(3)
	var session: GameSession = g[0]
	var aims: AimsSystem = g[2]
	var holds: HoldSystem = g[3]
	assert_false(aims.is_met("friends_abroad"))
	for c in session.world.characters.values():
		if c.country_id != session.world.home_country_id and c.role == "head_of_state" and c.status == "active":
			session.service.sources.append({"id": 1, "character_id": c.id, "country_id": c.country_id, "rank": "source", "status": "active"})
			session.service.holds[c.id] = {}
			break
	assert_true(aims.is_met("friends_abroad"))
	assert_true(holds != null)


func test_aims_survive_saving() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	var aims: AimsSystem = g[2]
	aims.set_home_aims(false)
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq((loaded.service.aims[session.world.home_country_id] as Array).size(), aims.aims_of(session.world.home_country_id).size())
