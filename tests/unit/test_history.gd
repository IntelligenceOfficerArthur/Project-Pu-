extends "res://tests/test_case.gd"
## 500 years of history and the world of 1978 that comes out of it.

var registry := DataRegistry.new()
var map: MapData


func _init() -> void:
	registry.load_directory("res://data")
	map = MapData.load_from()


func _history(seed_value: int) -> History:
	return HistoryGenerator.new(GameRandom.new(seed_value), registry, map).generate()


func test_same_seed_same_history() -> void:
	assert_eq(JSON.stringify(_history(7).to_dict()), JSON.stringify(_history(7).to_dict()))


func test_every_province_has_one_owner_and_no_colonies_remain() -> void:
	for seed_value in [1, 2, 3]:
		var h := _history(seed_value)
		var owners := {}
		for p in h.alive_polities():
			assert_false(p["regions"].is_empty(), "%s is alive without land" % p["name"])
			for r in p["regions"]:
				assert_false(owners.has(r), "province %d owned twice" % r)
				owners[r] = p["id"]
		assert_eq(owners.size(), map.region_count(), "every province owned")


func test_two_superpowers_of_the_right_kind() -> void:
	for seed_value in [1, 2, 3, 4]:
		var h := _history(seed_value)
		var west := h.polity(h.superpowers.get("western", ""))
		var east := h.polity(h.superpowers.get("eastern", ""))
		assert_false(west.is_empty() or east.is_empty(), "both exist")
		assert_ne(west.get("id"), east.get("id"), "different states")
		assert_eq(west.get("government"), "republic", "the West is a republic")
		assert_eq(east.get("government"), "peoples_republic", "the East is socialist")
		assert_eq(int(west["ended"]), -1, "the West survives")
		assert_eq(int(east["ended"]), -1, "the East survives")


func test_the_chronicle_is_in_order_and_has_the_great_wars() -> void:
	var h := _history(5)
	var last := History.START_YEAR
	var great := 0
	for e in h.events:
		assert_true(int(e["year"]) >= last, "events in order")
		assert_true(int(e["year"]) >= History.START_YEAR and int(e["year"]) <= History.END_YEAR + 1, "within the period")
		last = int(e["year"])
		if e["kind"] == "great_war":
			great += 1
	assert_eq(great, 4, "two great wars, each with a beginning and an end")


func test_rulers_and_states_change_over_time() -> void:
	var h := _history(6)
	assert_true(h.polities.size() > h.alive_polities().size(), "states fell along the way")
	var rulers := 0
	for p in h.polities.values():
		rulers += p["rulers"].size()
	assert_true(rulers > 200, "many rulers over 500 years (%d)" % rulers)


func test_the_world_of_1978_comes_from_the_history() -> void:
	var rng := GameRandom.new(8)
	var h := HistoryGenerator.new(rng, registry, map).generate()
	var w := WorldGenerator.new(rng, registry).generate(1978, 0, map, h)
	assert_eq(w.countries.size(), h.alive_polities().size(), "one country per surviving state")
	var covered := {}
	for c: Country in w.countries.values():
		var p := h.polity(c.history_id)
		assert_eq(c.name, p["name"], "name from history")
		for i in c.map_indices:
			assert_false(covered.has(i), "province in two countries")
			covered[i] = true
		var leader := w.get_character(c.leader_id)
		assert_eq(leader.given_name.split(" ")[0], str(p["ruler"]["given"]), "the leader is the last ruler")
	assert_eq(covered.size(), map.region_count(), "every province in a country")
	assert_false(w.home_country().is_superpower, "home is not a superpower")
	var superpowers := w.countries.values().filter(func(c: Country) -> bool: return c.is_superpower)
	assert_eq(superpowers.size(), 2)


func test_world_with_history_survives_save_and_load() -> void:
	var rng := GameRandom.new(9)
	var h := HistoryGenerator.new(rng, registry, map).generate()
	var w := WorldGenerator.new(rng, registry).generate(1978, 0, map, h)
	var loaded := World.from_dict(JSON.parse_string(JSON.stringify(w.to_dict())))
	assert_true(loaded.history != null, "history kept")
	assert_eq(loaded.history.events.size(), h.events.size())
	assert_eq(loaded.home_country().map_indices, w.home_country().map_indices, "provinces kept")


func test_every_province_has_a_people() -> void:
	var h := _history(10)
	for r in map.regions:
		var province: Dictionary = h.provinces[int(r["index"])]
		assert_true(h.peoples.has(str(province["people"])), "province %d has a known people" % r["index"])
		var o := float(province["oppression"])
		assert_true(o >= 0.0 and o <= 100.0, "oppression in range")
	for people in h.peoples.values():
		assert_false(people["provinces"].is_empty(), "%s have a homeland" % people["name"])


func test_minorities_are_repressed_and_rise_up() -> void:
	var kinds := {}
	for seed_value in [11, 12, 13]:
		for e in _history(seed_value).events:
			kinds[e["kind"]] = true
	for kind in ["repression", "uprising", "awakening", "concession"]:
		assert_true(kinds.has(kind), "the history has %s events" % kind)


func test_figures_are_named_and_remembered() -> void:
	var h := _history(14)
	var roles := {}
	for f in h.figures.values():
		roles[f["role"]] = true
		assert_ne(str(f["name"]), "", "a figure has a name")
		assert_true(int(f["born"]) < History.END_YEAR, "born in the period")
	for role in ["rebel leader", "general", "coup leader"]:
		assert_true(roles.has(role), "there are %ss" % role)
	var named := 0
	for f in h.figures.values():
		for e in h.events:
			if str(e["text"]).contains(str(f["name"])):
				named += 1
				break
	assert_true(named > 10, "events name figures (%d)" % named)


func test_some_1978_people_descend_from_history() -> void:
	var found := false
	for seed_value in [15, 16, 17, 18]:
		var rng := GameRandom.new(seed_value)
		var h := HistoryGenerator.new(rng, registry, map).generate()
		var w := WorldGenerator.new(rng, registry).generate(1978, 0, map, h)
		for c: Character in w.characters.values():
			if c.heritage != "":
				found = true
				assert_true(c.heritage.begins_with("Of the house of") or c.heritage.begins_with("A descendant of"), c.heritage)
	assert_true(found, "someone in 1978 has a famous ancestor")


func test_every_history_has_a_second_great_war_and_a_settlement() -> void:
	var kinds := {}
	for seed_value in range(1, 13):
		var h := _history(seed_value)
		var settled := h.events.filter(func(e: Dictionary) -> bool: return e["kind"] == "settlement")
		assert_eq(settled.size(), 1, "seed %d: one post-war settlement" % seed_value)
		kinds[str(h.settlement.get("kind", ""))] = true
		if h.settlement.get("kind") == "divided":
			var west := h.polity(str(h.settlement["polity"]))
			var east := h.polity(str(h.settlement["twin"]))
			assert_eq(west["patron"], "western")
			assert_eq(east["patron"], "eastern")
			assert_eq(west["people"], east["people"], "one people, two states")
	assert_true(kinds.has("divided"), "division happens in some worlds")


func test_foreign_countries_have_a_cast() -> void:
	var rng := GameRandom.new(14)
	var h := HistoryGenerator.new(rng, registry, map).generate()
	var w := WorldGenerator.new(rng, registry).generate(1949, 0, map, h)
	for c: Country in w.countries.values():
		if c.id == w.home_country_id:
			continue
		var roles := {}
		for person in w.characters_in(c.id):
			roles[person.role] = true
		for role in ["head_of_state", "minister", "general", "police_chief", "industrialist"]:
			assert_true(roles.has(role), "%s has a %s" % [c.name, role])
