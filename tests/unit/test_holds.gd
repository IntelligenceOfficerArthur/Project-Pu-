extends "res://tests/test_case.gd"
## Hold over people: built from what we have, used to nudge, burned when seen.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, holds]
func _game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	var sim := Simulation.new(session)
	var holds := HoldSystem.new(sim, registry)
	sim.add_system(holds)
	session.service.money = 5000
	session.service.trust = 50
	return [session, sim, holds]


func _person(session: GameSession, role: String, home: bool = true) -> Character:
	for c in session.world.characters.values():
		if c.role == role and c.status == "active" and (c.country_id == session.world.home_country_id) == home:
			return c
	return null


func test_hold_starts_at_nothing_and_grows_with_a_retainer() -> void:
	var g := _game(1)
	var holds: HoldSystem = g[2]
	var c := _person(g[0], "minister")
	assert_eq(holds.hold(c), 0)
	assert_true(holds.start_retainer(c))
	assert_eq(holds.hold(c), int(HoldSystem.RETAINER))
	assert_ne(holds.retainer_blocker(c), "", "only one retainer")


func test_a_source_and_secrets_give_hold() -> void:
	var g := _game(2)
	var session: GameSession = g[0]
	var holds: HoldSystem = g[2]
	var c := _person(session, "general")
	session.service.sources.append({"id": 1, "character_id": c.id, "country_id": c.country_id, "rank": "source", "status": "active"})
	OperationSystem.add_evidence(session.service, c.id, "corrupt", "document", 0, true, "corrupt")
	assert_eq(holds.hold(c), int(HoldSystem.FROM_RANK["source"] + HoldSystem.SECRET))


func test_leaning_on_someone_fades() -> void:
	var g := _game(3)
	var session: GameSession = g[0]
	var holds: HoldSystem = g[2]
	var c := _person(session, "minister")
	assert_ne(holds.lean_blocker(c), "", "nothing to lean with")
	OperationSystem.add_evidence(session.service, c.id, "corrupt", "document", 0, true, "corrupt")
	assert_true(holds.lean_on(c))
	var before := holds.hold(c)
	holds.on_month(g[1])
	assert_eq(holds.hold(c), before - int(HoldSystem.PRESSURE_FADE))


func test_a_foreign_service_caps_our_hold() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	var holds: HoldSystem = g[2]
	var c := _person(session, "minister")
	c.secret_employer = "x"
	session.service.sources.append({"id": 1, "character_id": c.id, "country_id": c.country_id, "rank": "agent", "status": "active"})
	assert_eq(holds.hold(c), 100 - int(HoldSystem.FOREIGN_HOLD))


func test_a_nudge_needs_hold_and_works() -> void:
	var g := _game(5)
	var session: GameSession = g[0]
	var holds: HoldSystem = g[2]
	var c := _person(session, "minister")
	var n := registry.get_entry("nudges", "sign_warrants")
	assert_ne(holds.nudge_blocker(c, n), "")
	session.service.sources.append({"id": 1, "character_id": c.id, "country_id": c.country_id, "rank": "source", "status": "active"})
	assert_eq(holds.nudge_blocker(c, n), "")
	var red := session.service.red_tape
	var result := holds.nudge(c, "sign_warrants")
	assert_true(result["ok"])
	assert_eq(session.service.red_tape, red + 2)
	assert_ne(holds.nudge_blocker(c, n), "", "not again so soon")


func test_an_exposed_nudge_burns_the_hold() -> void:
	var g := _game(6)
	var session: GameSession = g[0]
	var holds: HoldSystem = g[2]
	var c := _person(session, "minister")
	holds.start_retainer(c)
	holds._expose(c, registry.get_entry("nudges", "speak_for_us"))
	assert_eq(holds.hold(c), 0)
	assert_true(session.service.trust < 50)
	assert_false(session.service.skeletons.is_empty())


func test_nudges_depend_on_role_and_place() -> void:
	var g := _game(7)
	var session: GameSession = g[0]
	var holds: HoldSystem = g[2]
	var ids := func(c: Character) -> Array: return holds.nudges_for(c).map(func(n: Dictionary) -> String: return str(n["id"]))
	var general := _person(session, "general")
	assert_true(ids.call(general).has("stand_firm"))
	assert_false(ids.call(general).has("pass_papers"))
	var abroad := _person(session, "minister", false)
	if abroad != null:
		assert_true(ids.call(abroad).has("pass_papers"))
		assert_false(ids.call(abroad).has("speak_for_us"))


func test_holds_survive_saving() -> void:
	var g := _game(8)
	var session: GameSession = g[0]
	var holds: HoldSystem = g[2]
	var c := _person(session, "minister")
	holds.start_retainer(c)
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_true(bool(loaded.service.holds[c.id]["retainer"]))
