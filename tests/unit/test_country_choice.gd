extends "res://tests/test_case.gd"
## Choosing which country to serve, and what its strengths and weaknesses do.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


func _world(seed_value: int, home_history_id: String = "") -> World:
	var rng := GameRandom.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(rng, registry, map).generate()
	return WorldGenerator.new(rng, registry).generate(1978, 0, map, history, home_history_id)


func test_several_different_countries_are_offered() -> void:
	for seed_value in [1, 2, 3]:
		var w := _world(seed_value)
		assert_true(w.home_candidates.size() >= 3, "seed %d: at least three offers" % seed_value)
		var regimes := {}
		for id in w.home_candidates:
			var c := w.get_country(id)
			assert_false(c.is_superpower, "never a superpower")
			regimes[c.regime_type] = true
		assert_true(regimes.size() >= 2, "seed %d: different kinds of government" % seed_value)
		assert_eq(w.home_country_id, w.home_candidates[0], "the first offer by default")


func test_choosing_another_country_keeps_the_same_world() -> void:
	var first := _world(5)
	var other := first.get_country(first.home_candidates[1])
	var second := _world(5, other.history_id)
	assert_eq(second.home_country().history_id, other.history_id, "the chosen country is home")
	assert_eq(second.countries.size(), first.countries.size(), "same countries")
	for c: Country in first.countries.values():
		var twin: Country = second.countries.get(c.id)
		assert_eq(twin.name, c.name)
		assert_eq(twin.regime_type, c.regime_type)
		assert_eq(twin.bloc, c.bloc)


func test_every_offer_has_strengths_and_weaknesses() -> void:
	var w := _world(7)
	for id in w.home_candidates:
		var c := w.get_country(id)
		var ids := CountryProfile.traits_for(c, w, registry)
		var kinds := {}
		for t in ids:
			kinds[registry.get_entry("country_traits", t)["kind"]] = true
		assert_true(kinds.has("strength") or kinds.has("weakness"), "%s has something said about it" % c.name)
		var doc := CountryProfile.dossier(c, w, registry)
		assert_true(str(doc["body"]).contains("STRENGTHS"), "the dossier lists strengths")
		assert_true(str(doc["body"]).contains("WEAKNESSES"), "the dossier lists weaknesses")


func test_effects_combine() -> void:
	var mods := CountryProfile.effects_of(["generous_treasury", "thin_budget", "front_line", "courted_by_both"], registry)
	assert_eq(int(mods["money"]), 15, "40 - 25")
	assert_true(absf(float(mods["plant_mult"]) - 0.75) < 0.001, "1.5 x 0.5")


func test_the_profile_is_applied_and_saved() -> void:
	var session := GameSession.new(9)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	var money_before := session.service.money
	CountryProfile.apply(session, registry)
	var traits: Array = session.profile["traits"]
	assert_false(traits.is_empty(), "the home country has traits")
	assert_eq(session.service.money, maxi(money_before + int(session.mod("money")) * ServiceState.MONEY_SCALE, 50), "money effect applied")
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.profile["traits"], session.profile["traits"], "saved and loaded")


func test_any_country_can_be_chosen_even_a_superpower() -> void:
	GameState.prepare_new_game(41)
	var world: World = GameState.prepared_session().world
	var picked: Country = null
	for c: Country in world.countries.values():
		if c.is_superpower:
			picked = c
	var history_id := picked.history_id
	GameState.choose_country(history_id)
	var home := GameState.prepared_session().world.home_country()
	assert_eq(home.history_id, history_id, "the superpower is home")
	var traits := CountryProfile.traits_for(home, GameState.prepared_session().world, Data.registry)
	assert_false(traits.has("superpower_patron"), "a superpower has no patron")
	assert_true(traits.has("great_power"), "it is a great power")
