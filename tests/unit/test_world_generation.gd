extends "res://tests/test_case.gd"

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


func _generate(seed_value: int) -> World:
	return WorldGenerator.new(GameRandom.new(seed_value), registry).generate(1978)


func test_same_seed_gives_same_world() -> void:
	var a := _generate(1978)
	var b := _generate(1978)
	assert_eq(JSON.stringify(a.to_dict()), JSON.stringify(b.to_dict()))


func test_different_seeds_give_different_worlds() -> void:
	assert_ne(JSON.stringify(_generate(1).to_dict()), JSON.stringify(_generate(2).to_dict()))


func test_world_structure() -> void:
	var w := _generate(42)
	assert_eq(w.countries.size(), WorldGenerator.DEFAULT_COUNTRY_COUNT)
	assert_true(w.home_country() != null, "home country exists")
	assert_eq(w.home_country().detail, Country.Detail.FULL)
	var superpowers := w.countries.values().filter(func(c: Country) -> bool: return c.is_superpower)
	assert_eq(superpowers.size(), 2, "two superpowers")
	var player := w.player_character()
	assert_true(player != null, "player exists")
	assert_eq(player.role, "intelligence_chief")
	assert_eq(player.country_id, w.home_country_id)


func test_every_country_has_a_unique_name_and_a_leader() -> void:
	var w := _generate(7)
	var names := {}
	for c: Country in w.countries.values():
		assert_false(names.has(c.name), "duplicate country name " + c.name)
		names[c.name] = true
		var leader := w.get_character(c.leader_id)
		assert_true(leader != null, c.name + " has no leader")
		if leader != null:
			assert_eq(leader.country_id, c.id)


func test_characters_are_valid() -> void:
	for seed_value in [1, 2, 3]:
		var w := _generate(seed_value)
		for c: Character in w.characters.values():
			assert_true(c.trait_ids.size() >= CharacterGenerator.MIN_TRAITS, "%s has too few traits" % c.id)
			assert_true(c.faction_ids.size() >= 1, "%s has no faction" % c.id)
			for t in c.trait_ids:
				for opposite in registry.get_entry("traits", t).get("opposites", []):
					assert_false(c.trait_ids.has(opposite), "%s has opposite traits %s and %s" % [c.id, t, opposite])
			for a in registry.get_all("character_attributes"):
				var v := c.get_attribute(str(a["id"]))
				assert_true(v >= int(a["min"]) and v <= int(a["max"]), "%s.%s out of range" % [c.id, a["id"]])
			var age := c.age_in(1978)
			assert_true(age >= 18 and age <= 90, "%s has an odd age %d" % [c.id, age])


func test_world_save_round_trip() -> void:
	var w := _generate(99)
	var loaded := World.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	assert_eq(JSON.stringify(loaded.to_dict()), JSON.stringify(w.to_dict()))
	assert_eq(loaded.new_id("char"), w.new_id("char"), "id counters restored")
