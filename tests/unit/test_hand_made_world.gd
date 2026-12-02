extends "res://tests/test_case.gd"
## The hybrid world: a hand-made map with its own provinces, peoples and fixed
## superpower heartlands, and a history that is still generated on top of it.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## The placeholder map dressed up as a hand-made one: every province named,
## two peoples per continent, and two anchors.
func _hand_made_map() -> MapData:
	var map := MapData.load_from()
	for continent in map.continents.size():
		map.peoples.append({"id": "west_%d" % continent, "name": "the Westians %d" % continent,
				"adjective": "Westian %d" % continent, "culture": "anglo"})
		map.peoples.append({"id": "east_%d" % continent, "name": "the Eastians %d" % continent,
				"adjective": "Eastian %d" % continent, "culture": "slavic"})
	for r in map.regions:
		r["name"] = "Province %d" % r["index"]
		r["people"] = ("west_%d" if int(r["index"]) % 3 != 0 else "east_%d") % int(r["continent"])
	# Two neighbouring provinces each, at the far west and far east (islands
	# without neighbours are skipped).
	var linked := map.regions.filter(func(r): return not r["neighbours"].is_empty())
	var first: Dictionary = linked[0]
	var last: Dictionary = linked[-1]
	map.anchors["western_superpower"] = [int(first["index"]), int(first["neighbours"][0])]
	map.anchors["eastern_superpower"] = [int(last["index"]), int(last["neighbours"][0])]
	return map


func _history(map: MapData, seed_value: int) -> History:
	return HistoryGenerator.new(GameRandom.new(seed_value), registry, map).generate()


func test_the_map_file_can_carry_peoples_names_and_anchors() -> void:
	var path := "user://test_hand_made_map.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({
		"width": 100, "height": 50,
		"continents": [{"id": 0, "label": [0.5, 0.5], "area": 1.0}],
		"peoples": [{"id": "aquians", "name": "the Aquians", "adjective": "Aquian", "culture": "franco"}],
		"anchors": {"western_superpower": [1], "eastern_superpower": []},
		"regions": [
			{"index": 1, "continent": 0, "label": [0.2, 0.5], "area": 0.5, "neighbours": [2], "coastal": true,
				"name": "Proano", "people": "aquians"},
			{"index": 2, "continent": 0, "label": [0.7, 0.5], "area": 0.5, "neighbours": [1], "coastal": true,
				"name": "Nevville", "people": "aquians"},
		],
	}))
	file.close()
	var map := MapData.load_from(path)
	assert_true(map.has_authored_peoples(), "peoples given for every province")
	assert_eq(map.region(1)["name"], "Proano")
	assert_eq(map.peoples[0]["adjective"], "Aquian")
	assert_eq(map.anchors.get("western_superpower"), [1])
	assert_false(map.anchors.has("eastern_superpower"), "an empty anchor is ignored")
	DirAccess.remove_absolute(path)


func test_the_world_map_is_hand_made() -> void:
	var map := MapData.load_from()
	assert_true(map.has_authored_peoples(), "the world map names its peoples")
	assert_true(map.anchors.has("western_superpower") and map.anchors.has("eastern_superpower"), "and the superpowers' heartlands")


func test_provinces_keep_their_names_and_peoples() -> void:
	var map := _hand_made_map()
	var h := _history(map, 3)
	for r in map.regions:
		var province: Dictionary = h.provinces[int(r["index"])]
		assert_eq(province["name"], r["name"], "the map's name is kept")
		assert_eq(province["people"], r["people"], "the map's people is kept")
	var used := {}
	for r in map.regions:
		used[r["people"]] = true
	assert_eq(h.peoples.size(), used.size(), "only the map's peoples, and only those with a home")
	assert_eq(h.peoples["east_0"]["culture"], "slavic", "the people's naming style")


func test_anchors_become_the_superpowers() -> void:
	var map := _hand_made_map()
	for seed_value in [1, 2, 3, 4, 5]:
		var h := _history(map, seed_value)
		var west := h.polity(h.superpowers.get("western", ""))
		var east := h.polity(h.superpowers.get("eastern", ""))
		assert_eq(str(west.get("anchor", "")), "western_superpower", "seed %d: the western anchor leads the West" % seed_value)
		assert_eq(str(east.get("anchor", "")), "eastern_superpower", "seed %d: the eastern anchor leads the East" % seed_value)
		assert_eq(west["government"], "republic")
		assert_eq(east["government"], "peoples_republic")
		for role in ["western_superpower", "eastern_superpower"]:
			var sp := west if role == "western_superpower" else east
			for r in map.anchors[role]:
				var province: Dictionary = h.provinces[r]
				# Only the province's own people, rising up, can take it away.
				assert_true(sp["regions"].has(r) or province["people"] != sp["people"],
						"seed %d: %s keeps province %d of its heartland" % [seed_value, role, r])


func test_the_history_still_differs_between_games() -> void:
	var map := _hand_made_map()
	assert_ne(JSON.stringify(_history(map, 1).to_dict()), JSON.stringify(_history(map, 2).to_dict()))


func test_a_1978_world_grows_on_the_hand_made_map() -> void:
	var map := _hand_made_map()
	var rng := GameRandom.new(11)
	var h := HistoryGenerator.new(rng, registry, map).generate()
	var world := WorldGenerator.new(rng, registry).generate(1978, 0, map, h)
	assert_true(world.countries.size() >= 10, "many countries")
	var superpowers := 0
	for c: Country in world.countries.values():
		if c.is_superpower:
			superpowers += 1
	assert_eq(superpowers, 2)
	assert_false(world.home_country_id == "", "a home country")
