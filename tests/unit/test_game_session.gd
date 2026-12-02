extends "res://tests/test_case.gd"


func test_new_session_starts_on_3_january_1949_at_midnight() -> void:
	var s := GameSession.new(123)
	assert_eq(s.date.format_iso(), "1949-01-03")
	assert_eq(s.tick, 0)
	assert_eq(s.hour(), 0)
	assert_eq(s.weekday(), 0, "Monday")
	assert_eq(s.phase, GamePhase.Id.CAMPAIGN)
	assert_eq(s.end_date, null, "no end date until it is decided")


func test_format_datetime() -> void:
	var s := GameSession.new(1)
	s.tick = 8
	assert_eq(s.format_datetime(), "3 January 1949, 08:00")


func test_save_round_trip_through_json() -> void:
	var s := GameSession.new(555)
	s.world = WorldGenerator.new(s.rng, _registry()).generate(1978)
	var sim := Simulation.new(s)
	sim.advance(50)
	s.scheduler.schedule(100, "test_event", {"value": 7})
	s.end_date = GameDate.new(1990, 1, 1)
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	assert_true(loaded != null, "loaded")
	assert_eq(loaded.seed_value, 555)
	assert_eq(loaded.tick, 50)
	assert_eq(loaded.date.format_iso(), s.date.format_iso())
	assert_eq(loaded.end_date.format_iso(), "1990-01-01")
	assert_eq(loaded.scheduler.size(), 1, "scheduled event kept")
	assert_eq(loaded.world.countries.size(), s.world.countries.size(), "countries kept")
	assert_eq(loaded.world.characters.size(), s.world.characters.size(), "characters kept")
	assert_eq(loaded.world.player_character().full_name(), s.world.player_character().full_name())
	assert_eq(loaded.rng.rand_int(0, 1_000_000), s.rng.rand_int(0, 1_000_000), "rng continues")


func test_incompatible_save_version_is_rejected() -> void:
	var data := GameSession.new(1).to_dict()
	data["version"] = 999
	assert_eq(GameSession.from_dict(data), null)


func test_phase_keys_round_trip() -> void:
	for id in GamePhase.Id.values():
		assert_eq(GamePhase.from_key(GamePhase.to_key(id)), id)
	assert_eq(GamePhase.from_key("NOT_A_PHASE"), GamePhase.Id.NONE)


func _registry() -> DataRegistry:
	var r := DataRegistry.new()
	r.load_directory("res://data")
	return r
