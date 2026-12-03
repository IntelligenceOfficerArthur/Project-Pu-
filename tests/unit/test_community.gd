extends "res://tests/test_case.gd"
## The intelligence community: origins, branches and forms, capabilities and
## programmes, renewals, dark money, extortion, cuts and saving.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## [session, sim, community, agency_system]
func _game(seed_value: int, origin: String = "", regime: String = "", layout: int = -1) -> Array:
	var session := GameSession.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	if regime != "":
		session.world.home_country().regime_type = regime
	var sim := Simulation.new(session)
	var agency := AgencySystem.new(sim, registry)
	agency.offer_candidates()
	agency.found("", {"origin": origin, "layout": layout})
	agency.appoint(session.agency.candidates[0], true)
	_ordinary_director(session)
	var community := CommunitySystem.new(sim, registry)
	sim.add_system(community)
	session.service.money = 5000
	session.service.trust = 50
	return [session, sim, community, agency]


## Sets the Director's five attributes to 50, so their effects are neutral.
func _ordinary_director(session: GameSession) -> void:
	var chief := session.world.get_character(session.world.player_character_id)
	for id in Agency.DIRECTOR_ATTRIBUTES:
		chief.attributes[id] = 50
	session.agency.recompute(registry, chief)


func _ids(list: Array) -> Array:
	return list.map(func(e: Dictionary) -> String: return str(e["id"]))


func test_origins_depend_on_the_regime_and_a_patron() -> void:
	var democracy := _game(1, "", "established_democracy")
	var party := _game(1, "", "one_party_state")
	assert_false(_ids((democracy[2] as CommunitySystem).available_origins()).has("party_organs"))
	assert_true(_ids((party[2] as CommunitySystem).available_origins()).has("party_organs"))
	assert_false(_ids((democracy[2] as CommunitySystem).available_forms()).has("party"))
	var session: GameSession = democracy[0]
	var has_patron := not session.world.home_country().is_superpower
	assert_eq(_ids((democracy[2] as CommunitySystem).available_origins()).has("old_hands"), has_patron)


func test_an_origin_sets_up_the_community() -> void:
	var g := _game(2, "party_organs", "one_party_state")
	var session: GameSession = g[0]
	var agency := session.agency
	assert_eq(agency.origin, "party_organs")
	assert_eq(agency.branches.size(), 2)
	assert_eq(str(agency.branches[0]["form"]), "party")
	assert_true((agency.branches[0]["duties"] as Array).has("home"))
	assert_eq(agency.capability("deep_state"), 2)
	assert_false(session.service.skeletons.is_empty(), "the old purge is in the cupboard")
	# Party form at home, the ministry, deep state and the second branch give warrants.
	var plain: GameSession = _game(2, "", "one_party_state")[0]
	assert_true(session.mod("red_tape") >= plain.mod("red_tape") + 4.0)
	assert_eq(agency.branch_for("foreign"), 1)


func test_a_layout_merges_branches_and_their_craft() -> void:
	var g := _game(3, "civilian_services", "established_democracy", 0)
	var agency := (g[0] as GameSession).agency
	assert_eq(agency.branches.size(), 1)
	var craft := float(agency.branches[0]["tradecraft"])
	assert_true(craft > 35.0 and craft < 40.0, "the average of both services' craft, by duty")
	assert_eq((g[2] as CommunitySystem).layout(), 0)


func test_more_branches_soften_scandals() -> void:
	var one := _game(4, "police_branch")
	var three := _game(4, "civilian_services", "established_democracy", 2)
	assert_eq((three[0] as GameSession).agency.branches.size(), 3)
	assert_true((three[0] as GameSession).agency.scandal_factor() < (one[0] as GameSession).agency.scandal_factor())
	assert_true((three[0] as GameSession).mod("recruit_mult", 1.0) > 1.0, "but more doors for foreign services")


func test_a_capability_programme_takes_money_and_time() -> void:
	var g := _game(5)
	var session: GameSession = g[0]
	var sim: Simulation = g[1]
	var community: CommunitySystem = g[2]
	var before := session.mod("source_mult", 1.0)
	var money := session.service.money
	assert_true(community.start_capability("persuasion"))
	assert_eq(session.service.money, money - CommunitySystem.CAPABILITY_COST)
	assert_ne(community.capability_blocker("persuasion"), "", "already being built up")
	sim.advance((CommunitySystem.CAPABILITY_DAYS - 1) * 24)
	assert_eq(session.agency.capability("persuasion"), 0)
	sim.advance(2 * 24)
	assert_eq(session.agency.capability("persuasion"), 1)
	assert_true(session.mod("source_mult", 1.0) > before)


func test_only_two_programmes_at_once() -> void:
	var g := _game(6)
	var community: CommunitySystem = g[2]
	assert_true(community.start_capability("politics"))
	assert_true(community.start_training(0))
	assert_ne(community.capability_blocker("press"), "")
	assert_ne(community.hiring_blocker(0), "")


func test_technical_capabilities_need_a_big_country() -> void:
	var g := _game(7)
	var session: GameSession = g[0]
	var community: CommunitySystem = g[2]
	session.world.home_country().is_superpower = false
	session.world.home_country().population_millions = 4.0
	assert_eq(community.cap_limit("signals"), CommunitySystem.TECHNICAL_CAP_SMALL)
	assert_eq(community.cap_limit("persuasion"), Agency.MAX_CAPABILITY)
	session.agency.capabilities["signals"] = CommunitySystem.TECHNICAL_CAP_SMALL
	assert_ne(community.capability_blocker("signals"), "")


func test_training_and_hiring() -> void:
	var g := _game(8)
	var session: GameSession = g[0]
	var sim: Simulation = g[1]
	var community: CommunitySystem = g[2]
	var craft := float(session.agency.branches[0]["tradecraft"])
	var hours := session.mod("man_hours")
	assert_true(community.start_training(0))
	assert_true(community.start_hiring(0))
	sim.advance(CommunitySystem.TRAINING_DAYS * 24 + 24)
	assert_eq(float(session.agency.branches[0]["tradecraft"]), craft + CommunitySystem.TRAINING_GAIN - CommunitySystem.HIRING_DILUTION)
	assert_eq(session.mod("man_hours"), hours + CommunitySystem.HIRING_HOURS)


func test_better_craft_lowers_risk() -> void:
	var g := _game(9)
	var session: GameSession = g[0]
	var before := session.mod("foreign_risk_mult", 1.0)
	session.agency.branches[0]["tradecraft"] = 80.0
	session.agency.recompute(registry, null)
	assert_true(session.mod("foreign_risk_mult", 1.0) < before)


func test_an_unpaid_renewal_runs_a_capability_down() -> void:
	var g := _game(10)
	var session: GameSession = g[0]
	var sim: Simulation = g[1]
	var community: CommunitySystem = g[2]
	session.agency.capabilities["signals"] = 2
	session.agency.capabilities["military"] = 2
	session.agency.renewals["signals"] = session.tick + 48
	session.agency.renewals["military"] = session.tick + 48
	assert_true(community.renew("military"))
	sim.advance(72)
	assert_eq(session.agency.capability("signals"), 1, "run down")
	assert_eq(session.agency.capability("military"), 2, "paid for")


func test_dark_money_pays_bribes_and_can_be_laundered() -> void:
	var g := _game(11, "resistance_network")
	var session: GameSession = g[0]
	var community: CommunitySystem = g[2]
	assert_true(session.mod("illicit_income") > 0.0, "a secret organisation pays itself")
	community.on_month(g[1])
	assert_true(session.service.illicit > 0)
	session.service.illicit = 100
	var money := session.service.money
	assert_true(session.service.pay_covert(60))
	assert_eq(session.service.illicit, 40)
	assert_eq(session.service.money, money, "dark money goes first")
	session.service.illicit = 1000
	assert_eq(community.launder(), 700)
	assert_eq(session.service.illicit, 0)
	assert_eq(session.service.money, money + 700)


func test_extortion_brings_dark_money_and_an_enemy() -> void:
	var g := _game(12)
	var session: GameSession = g[0]
	var secrets := SecretSystem.new(g[1], registry)
	var c: Character = null
	for x in session.world.characters_in(session.world.home_country_id):
		if x.role == "minister" and x.status == "active":
			c = x
			break
	OperationSystem.add_evidence(session.service, c.id, "corrupt", "document", 0, true, "corrupt")
	var skeletons := session.service.skeletons.size()
	var amount := secrets.extort(c.id, "corrupt")
	assert_true(amount > 0)
	assert_eq(session.service.illicit, amount)
	assert_eq(session.service.skeletons.size(), skeletons + 1)
	assert_ne(secrets.extort_blocker(c.id, "corrupt"), "", "once")


func test_the_government_demands_cuts() -> void:
	var g := _game(13)
	var session: GameSession = g[0]
	var community: CommunitySystem = g[2]
	session.service.trust = 20
	community.on_month(g[1])
	assert_true(community.downsizing_pending())
	var hours := session.mod("man_hours")
	assert_true(community.answer_downsizing("cut"))
	assert_eq(session.service.trust, 20 + CommunitySystem.CUT_TRUST)
	assert_eq(session.mod("man_hours"), hours - CommunitySystem.CUT_HOURS)
	session.service.trust = 20
	community.on_month(g[1])
	assert_false(community.downsizing_pending(), "at most once a year")


func test_an_unanswered_demand_counts_as_refusal() -> void:
	var g := _game(14)
	var session: GameSession = g[0]
	var community: CommunitySystem = g[2]
	session.service.trust = 20
	community.on_month(g[1])
	(g[1] as Simulation).advance(CommunitySystem.DOWNSIZE_DAYS * 24 + 24)
	assert_false(community.downsizing_pending())
	assert_true(session.service.trust < 20)


func test_restructuring_in_play() -> void:
	var g := _game(15)
	var session: GameSession = g[0]
	var community: CommunitySystem = g[2]
	assert_eq(community.layout(), 0)
	assert_true(community.restructure(1, ["", "ministry"]))
	assert_eq(session.agency.branches.size(), 2)
	assert_eq(str(session.agency.branches[1]["form"]), "ministry")
	assert_ne(community.restructure_blocker(0), "", "not twice in a year")


func test_the_community_survives_saving() -> void:
	var g := _game(16, "civilian_services", "established_democracy")
	var session: GameSession = g[0]
	var community: CommunitySystem = g[2]
	community.start_capability("press")
	session.service.illicit = 77
	session.agency.renewals["politics"] = 999
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.agency.origin, "civilian_services")
	assert_eq(loaded.agency.branches.size(), 2)
	assert_eq((loaded.agency.branches[1]["duties"] as Array).size(), 3)
	assert_eq(loaded.agency.capability("politics"), 1)
	assert_eq(loaded.agency.programmes.size(), 1)
	assert_eq(int(loaded.agency.renewals["politics"]), 999)
	assert_eq(loaded.service.illicit, 77)


func test_director_candidates_have_five_numbers() -> void:
	var g := _game(17)
	var session: GameSession = g[0]
	var agency_system: AgencySystem = g[3]
	agency_system.offer_candidates()
	for id in session.agency.candidates:
		var c := session.world.get_character(str(id))
		for a in Agency.DIRECTOR_ATTRIBUTES:
			assert_true(c.has_attribute(a), "candidate has %s" % a)
			assert_true(c.get_attribute(a) >= 5 and c.get_attribute(a) <= 95)
		assert_true(agency_system.director_numbers(c).contains("Standing"))


func test_director_attributes_shape_the_agency() -> void:
	var g := _game(18)
	var session: GameSession = g[0]
	var chief := session.world.get_character(session.world.player_character_id)
	var budget := session.mod("budget_mult", 1.0)
	var risk := session.mod("op_risk_mult", 1.0)
	chief.attributes["ingenuity"] = 90
	chief.attributes["flair"] = 90
	session.agency.recompute(registry, chief)
	assert_true(session.mod("budget_mult", 1.0) > budget)
	assert_true(session.mod("op_risk_mult", 1.0) < risk)
	assert_true(session.mod("programme_mult", 1.0) < 1.0, "programmes run faster")


func test_standing_and_staying_power_scale_trust() -> void:
	var g := _game(19)
	var session: GameSession = g[0]
	var chief := session.world.get_character(session.world.player_character_id)
	session.change_trust(-10)
	assert_eq(session.service.trust, 40, "an ordinary Director takes the full blow")
	chief.attributes["staying_power"] = 100
	chief.attributes["standing"] = 100
	session.agency.recompute(registry, chief)
	session.service.trust = 50
	session.change_trust(-10)
	assert_true(session.service.trust > 40, "a survivor loses less")
	session.service.trust = 50
	session.change_trust(8)
	assert_true(session.service.trust > 58, "a respected Director gains more")


func test_officers_and_director_grow_by_doing() -> void:
	var g := _game(20)
	var session: GameSession = g[0]
	var craft := float(session.agency.branches[0]["tradecraft"])
	CommunitySystem.learn_by_doing(session, registry, "home", true)
	assert_eq(float(session.agency.branches[0]["tradecraft"]), craft + CommunitySystem.CRAFT_FROM_SUCCESS)
	var chief := session.world.get_character(session.world.player_character_id)
	CommunitySystem.learn_by_doing(session, registry, "home", false)
	assert_eq(chief.get_attribute("standing"), 49, "a blown operation dents standing")


func test_a_year_in_office_teaches_the_director() -> void:
	var g := _game(21)
	var session: GameSession = g[0]
	var community: CommunitySystem = g[2]
	var chief := session.world.get_character(session.world.player_character_id)
	var before := 0
	for id in Agency.DIRECTOR_ATTRIBUTES:
		before += chief.get_attribute(id)
	community._director_year()
	var after := 0
	for id in Agency.DIRECTOR_ATTRIBUTES:
		after += chief.get_attribute(id)
	assert_true(after >= before + 2 and after <= before + 6)


func test_influence_follows_position() -> void:
	var g := _game(22)
	var session: GameSession = g[0]
	var leader: Character = null
	var journalist: Character = null
	for c in session.world.characters_in(session.world.home_country_id):
		if c.role == "head_of_state" and leader == null:
			leader = c
		if c.role == "journalist" and journalist == null:
			journalist = c
	assert_true(leader != null)
	var value := Influence.of(leader, registry, session)
	assert_true(value >= 0 and value <= 100)
	if journalist != null:
		assert_true(value > Influence.of(journalist, registry, session))
