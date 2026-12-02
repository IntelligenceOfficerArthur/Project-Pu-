extends "res://tests/test_case.gd"
## Secrets and leaks: evidence from what we know, severity by regime, leaking
## true and false secrets, telling the government, and skeletons' knowers.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, secrets, politics, actors]
func _game(seed_value: int, regime: String = "established_democracy") -> Array:
	var session := GameSession.new(seed_value)
	session.world = WorldGenerator.new(session.rng, registry).generate(1978)
	session.world.home_country().regime_type = regime
	var sim := Simulation.new(session)
	var actors := ActorSystem.new(sim, registry)
	var secrets := SecretSystem.new(sim, registry)
	secrets.actors = actors
	sim.add_system(secrets)
	var politics := PoliticsSystem.new(sim, registry)
	actors.initialize()
	session.service.money = 5000
	session.service.trust = 50
	return [session, sim, secrets, politics, actors]


func _home(session: GameSession, role: String = "minister") -> Character:
	for c in session.world.characters_in(session.world.home_country_id):
		if c.role == role and c.status == "active":
			return c
	return null


func test_known_habits_and_suspicions_become_evidence() -> void:
	var g := _game(1)
	var session: GameSession = g[0]
	var secrets: SecretSystem = g[2]
	var c := _home(session)
	if not c.has_trait("gambler"):
		c.trait_ids.append("gambler")
	assert_true(secrets.secrets_on(c.id).is_empty(), "unknown habits are nothing to us")
	session.knowledge.learn_trait(c.id, "gambler")
	secrets.collect()
	assert_eq(secrets.secrets_on(c.id).size(), 1)
	assert_eq(str(secrets.secrets_on(c.id)[0]["level"]), "allegation")
	var other := _home(session, "general")
	other.secret_employer = ""
	session.knowledge.add_suspicion(other.id, "foreign_agent", 0.9, 1, "x")
	secrets.collect()
	var item: Dictionary = secrets.secrets_on(other.id)[0]
	assert_eq(str(item["kind"]), "treason")
	assert_eq(str(item["level"]), "document", "a near-certain suspicion counts as proof")
	assert_false(bool(item["true"]), "but it is wrong")


func test_severity_depends_on_the_regime() -> void:
	var open := _game(2, "established_democracy")
	var closed := _game(2, "military_junta")
	var a := _home(open[0])
	var b := _home(closed[0])
	assert_true((open[2] as SecretSystem).severity(a.id, "womanizer") > (closed[2] as SecretSystem).severity(b.id, "womanizer"))
	assert_eq((closed[2] as SecretSystem).severity(b.id, "treason"), 3, "treason ends careers everywhere")


func test_leaking_the_truth_can_bring_someone_down() -> void:
	var fallen := 0
	for seed_value in 8:
		var g := _game(10 + seed_value)
		var session: GameSession = g[0]
		var secrets: SecretSystem = g[2]
		var c := _home(session)
		OperationSystem.add_evidence(session.service, c.id, "corrupt", "document", 0, true, "corrupt")
		assert_eq(secrets.leak_blocker(c.id, "corrupt"), "")
		secrets.leak(c.id, "corrupt")
		assert_true(secrets.secrets_on(c.id).is_empty() or c.status != "active", "used up")
		if c.status == "disgraced":
			fallen += 1
	assert_true(fallen >= 3, "documents and a real scandal usually end a career (%d of 8)" % fallen)


func test_leaking_a_falsehood_rebounds() -> void:
	var g := _game(3)
	var session: GameSession = g[0]
	var secrets: SecretSystem = g[2]
	var c := _home(session)
	OperationSystem.add_evidence(session.service, c.id, "treason", "document", 0, false, "x")
	var trust := session.service.trust
	secrets.leak(c.id, "treason")
	assert_eq(c.status, "active")
	assert_true(session.service.trust <= trust + SecretSystem.TRUST_FALSE_LEAK)
	assert_false(session.service.skeletons.is_empty())


func test_a_leak_abroad_shakes_the_country() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	var secrets: SecretSystem = g[2]
	var foreigner: Character = null
	for c: Character in session.world.characters.values():
		if c.country_id != session.world.home_country_id and c.status == "active":
			foreigner = c
			break
	var country := session.world.get_country(foreigner.country_id)
	country.regime_type = "established_democracy"
	var stability := country.stability
	OperationSystem.add_evidence(session.service, foreigner.id, "addict", "allegation", 0, true, "an addict")
	secrets.leak(foreigner.id, "addict")
	assert_true(country.stability < stability)


func test_telling_the_government_once() -> void:
	var g := _game(5)
	var session: GameSession = g[0]
	var secrets: SecretSystem = g[2]
	var c := _home(session)
	OperationSystem.add_evidence(session.service, c.id, "heavy_drinker", "allegation", 0, true, "a heavy drinker")
	var trust := session.service.trust
	var need := session.service.need
	assert_true(secrets.give_to_government(c.id, "heavy_drinker"))
	assert_eq(session.service.trust, trust + SecretSystem.TRUST_GIVEN)
	assert_true(session.service.need > need)
	assert_ne(secrets.give_blocker(c.id, "heavy_drinker"), "", "once")


func test_skeletons_have_knowers_and_silence_can_be_bought() -> void:
	var g := _game(6)
	var session: GameSession = g[0]
	var politics: PoliticsSystem = g[3]
	PoliticsSystem.record(session.service, 0, "tapped a telephone", "illegal")
	var sk: Dictionary = politics.hidden_skeletons()[0]
	politics._assign_knowers(sk)
	assert_false((sk["knowers"] as Array).is_empty(), "the deputy knows")
	for id in sk["knowers"]:
		session.actors.grievance[str(id)] = 100.0
	var bitter := politics.knower_factor(sk)
	assert_true(bitter > 1.0, "a bitter knower talks")
	var money := session.service.money
	assert_true(politics.buy_silence(0))
	assert_true(session.service.money < money)
	assert_eq(politics.knower_factor(sk), PoliticsSystem.NO_KNOWERS_FACTOR)
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_true(loaded.service.skeletons[0].has("knowers"), "saved")
