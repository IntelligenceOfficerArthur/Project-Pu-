extends "res://tests/test_case.gd"


func test_same_seed_gives_same_sequence() -> void:
	var a := GameRandom.new(1978)
	var b := GameRandom.new(1978)
	for i in 50:
		assert_eq(a.rand_int(0, 1000), b.rand_int(0, 1000), "draw %d" % i)


func test_different_seeds_differ() -> void:
	var a := GameRandom.new(1)
	var b := GameRandom.new(2)
	var same := 0
	for i in 20:
		if a.rand_int(0, 1_000_000) == b.rand_int(0, 1_000_000):
			same += 1
	assert_true(same < 20, "two seeds produced identical sequences")


func test_save_and_restore_continues_sequence() -> void:
	var a := GameRandom.new(42)
	for i in 10:
		a.rand_float()
	var saved := a.to_dict()
	var expected: Array[int] = []
	for i in 10:
		expected.append(a.rand_int(0, 1000))
	var b := GameRandom.new()
	b.load_dict(saved)
	for i in 10:
		assert_eq(b.rand_int(0, 1000), expected[i], "draw %d after restore" % i)


func test_save_survives_json_round_trip() -> void:
	var a := GameRandom.new(9_007_199_254_740_993)  # above 2^53: would break as a JSON number
	a.rand_float()
	var restored := GameRandom.new()
	restored.load_dict(JSON.parse_string(JSON.stringify(a.to_dict())))
	assert_eq(restored.seed_value, a.seed_value, "seed")
	assert_eq(restored.rand_int(0, 1_000_000), a.rand_int(0, 1_000_000), "next draw")


func test_weighted_pick_never_picks_zero_weight() -> void:
	var rng := GameRandom.new(7)
	for i in 200:
		assert_ne(rng.weighted_pick(["never", "always"], [0, 5]), "never")


func test_weighted_pick_with_no_weight_returns_null() -> void:
	var rng := GameRandom.new(7)
	assert_eq(rng.weighted_pick(["a", "b"], [0, 0]), null)


func test_pick_from_empty_returns_null() -> void:
	assert_eq(GameRandom.new(1).pick([]), null)


func test_shuffle_is_deterministic_and_keeps_elements() -> void:
	var a := [1, 2, 3, 4, 5, 6, 7, 8]
	var b := a.duplicate()
	GameRandom.new(5).shuffle(a)
	GameRandom.new(5).shuffle(b)
	assert_eq(a, b, "same seed, same order")
	var sorted := a.duplicate()
	sorted.sort()
	assert_eq(sorted, [1, 2, 3, 4, 5, 6, 7, 8], "same elements")
