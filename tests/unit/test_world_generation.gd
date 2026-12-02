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


func test_groups_have_a_titled_commander_and_background_members() -> void:
	var w := _generate(11)
	var home_types := registry.get_all("groups").filter(func(g: Dictionary) -> bool: return g["scope"] == "home")
	assert_eq(w.groups_in(w.home_country_id).size(), home_types.size(), "one of each home group")
	for g: Group in w.groups.values():
		var commander := w.get_character(g.commander_id)
		assert_true(commander != null, "%s has no commander" % g.name)
		if commander == null:
			continue
		assert_eq(commander.country_id, g.country_id, "commander lives in the group's country")
		assert_ne(commander.title, "", "%s's commander has a title" % g.name)
		var count_range: Array = registry.get_entry("groups", g.type_id)["member_count"]
		var n := g.member_names.size()
		assert_true(n >= int(count_range[0]) and n <= int(count_range[1]), "%s has %d members" % [g.name, n])


func test_each_superpower_has_an_intelligence_service() -> void:
	var w := _generate(5)
	for c: Country in w.countries.values():
		if c.is_superpower:
			var types := w.groups_in(c.id).map(func(g: Group) -> String: return g.type_id)
			assert_true(types.has("foreign_service"), c.name + " has no intelligence service")


func test_leaders_and_player_have_titles() -> void:
	var w := _generate(3)
	assert_eq(w.player_character().title, "Director")
	for c: Country in w.countries.values():
		assert_ne(w.get_character(c.leader_id).title, "", c.name + "'s leader has no title")


func test_map_data_loads() -> void:
	var map := MapData.load_from()
	assert_true(map != null, "map.json loads")
	assert_true(map.region_count() >= 3, "enough regions")
	var image: Image = load("res://assets/map/countries.png").get_image()
	assert_eq(image.get_width(), map.width, "id map width matches")
	# Province number = red + 256 x green; every pixel, so small islands count too.
	image.convert(Image.FORMAT_RGB8)
	var data := image.get_data()
	var seen := {}
	for i in range(0, data.size(), 3):
		seen[data[i] + 256 * data[i + 1]] = true
	for r in map.regions:
		assert_true(seen.has(r["index"]), "region %d appears in countries.png" % r["index"])


func test_countries_are_placed_on_the_map() -> void:
	var map := MapData.load_from()
	var w := WorldGenerator.new(GameRandom.new(21), registry).generate(1978, 0, map)
	assert_eq(w.countries.size(), map.region_count(), "one country per region")
	var used := {}
	for c: Country in w.countries.values():
		assert_true(c.map_index > 0, c.name + " is on the map")
		assert_false(used.has(c.map_index), "region used twice")
		used[c.map_index] = true
	var superpower_areas: Array = []
	for c: Country in w.countries.values():
		if c.is_superpower:
			superpower_areas.append(map.region(c.map_index)["area"])
	var largest: float = map.regions.map(func(r: Dictionary) -> float: return r["area"]).max()
	assert_true(superpower_areas.has(largest), "the largest region is a superpower")


func test_superpowers_have_a_culture_of_their_bloc() -> void:
	var w := WorldGenerator.new(GameRandom.new(31), registry).generate(1978, 0, MapData.load_from())
	for c: Country in w.countries.values():
		if c.is_superpower:
			assert_eq(registry.get_entry("cultures", c.culture_id).get("group"), c.bloc, c.name + " culture matches its bloc")


func test_blocs_follow_culture() -> void:
	# Over many countries, Western-group cultures should mostly be in the Western bloc
	# and Eastern-group cultures mostly in the Eastern bloc.
	var western_in_west := 0
	var western_total := 0
	var eastern_in_east := 0
	var eastern_total := 0
	for seed_value in [1, 2, 3]:
		var w := WorldGenerator.new(GameRandom.new(seed_value), registry).generate(1978, 0, MapData.load_from())
		for c: Country in w.countries.values():
			match registry.get_entry("cultures", c.culture_id).get("group"):
				"western":
					western_total += 1
					western_in_west += 1 if c.bloc == "western" else 0
				"eastern":
					eastern_total += 1
					eastern_in_east += 1 if c.bloc == "eastern" else 0
	assert_true(western_total > 0 and eastern_total > 0, "both groups appear")
	assert_true(western_in_west > western_total / 2, "western cultures mostly western (%d/%d)" % [western_in_west, western_total])
	assert_true(eastern_in_east > eastern_total / 2, "eastern cultures mostly eastern (%d/%d)" % [eastern_in_east, eastern_total])


func test_people_are_named_after_their_country_culture() -> void:
	var w := _generate(13)
	for c: Character in w.characters.values():
		var culture := registry.get_entry("cultures", w.get_country(c.country_id).culture_id)
		var names: Array = culture["given_female"] if c.gender == "female" else culture["given_male"]
		assert_true(names.has(c.given_name), "%s fits the %s culture" % [c.given_name, culture["id"]])


func test_neighbours_on_a_continent_tend_to_share_a_culture() -> void:
	var map := MapData.load_from()
	var w := WorldGenerator.new(GameRandom.new(17), registry).generate(1978, 0, map)
	var culture_at := {}
	for c: Country in w.countries.values():
		culture_at[c.map_index] = c.culture_id
	var same := 0
	var pairs := 0
	for r in map.regions:
		for n in r["neighbours"]:
			pairs += 1
			same += 1 if culture_at[r["index"]] == culture_at[n] else 0
	assert_true(pairs > 0 and same > pairs / 3, "%d of %d neighbouring pairs share a culture" % [same, pairs])


func test_only_intelligence_people_have_intelligence_skills() -> void:
	var w := _generate(21)
	for c: Character in w.characters.values():
		var intel := c.role in ["intelligence_chief", "intelligence_officer", "section_chief", "foreign_intelligence_chief", "military_intelligence_chief"]
		assert_eq(c.has_attribute("tradecraft"), intel, "%s (%s)" % [c.display_name(), c.role])
		assert_false(c.has_attribute("charisma"), "charisma is gone")
