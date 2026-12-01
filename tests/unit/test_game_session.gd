extends "res://tests/test_case.gd"


func test_new_session_starts_in_january_1978() -> void:
	var s := GameSession.new(123)
	assert_eq(s.date.format_iso(), "1978-01-02")
	assert_eq(s.turn, 0)
	assert_eq(s.phase, GamePhase.Id.CAMPAIGN)


func test_advance_turn_moves_one_week() -> void:
	var s := GameSession.new(123)
	s.advance_turn()
	assert_eq(s.turn, 1)
	assert_eq(s.date.format_iso(), "1978-01-09")


func test_save_round_trip_through_json() -> void:
	var s := GameSession.new(555)
	s.advance_turn()
	s.advance_turn()
	s.phase = GamePhase.Id.CRISIS
	s.rng.rand_float()
	var json := JSON.stringify(s.to_dict())
	var loaded := GameSession.from_dict(JSON.parse_string(json))
	assert_true(loaded != null, "loaded")
	assert_eq(loaded.seed_value, 555)
	assert_eq(loaded.turn, 2)
	assert_eq(loaded.date.format_iso(), "1978-01-16")
	assert_eq(loaded.phase, GamePhase.Id.CRISIS)
	assert_eq(loaded.rng.rand_int(0, 1_000_000), s.rng.rand_int(0, 1_000_000), "rng continues")


func test_incompatible_save_version_is_rejected() -> void:
	var data := GameSession.new(1).to_dict()
	data["version"] = 999
	assert_eq(GameSession.from_dict(data), null)


func test_phase_keys_round_trip() -> void:
	for id in GamePhase.Id.values():
		assert_eq(GamePhase.from_key(GamePhase.to_key(id)), id)
	assert_eq(GamePhase.from_key("NOT_A_PHASE"), GamePhase.Id.NONE)


func test_game_ends_at_end_date() -> void:
	var s := GameSession.new(1)
	s.date = GameDate.new(1991, 12, 28)
	s.advance_turn()
	assert_true(s.has_reached_end_date(), "end date reached")
	assert_eq(s.phase, GamePhase.Id.GAME_OVER)


func test_game_does_not_end_early() -> void:
	var s := GameSession.new(1)
	for i in 52:
		s.advance_turn()
	assert_eq(s.phase, GamePhase.Id.CAMPAIGN)
