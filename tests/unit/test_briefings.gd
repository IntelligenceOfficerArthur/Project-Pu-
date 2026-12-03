extends "res://tests/test_case.gd"
## Briefings: the week, the situation report, the deputy's advice.

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


func _game(seed_value: int) -> Array:
	var session := GameSession.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	var sim := Simulation.new(session)
	var briefings := BriefingSystem.new(sim, registry)
	var aims := AimsSystem.new(sim, registry)
	briefings.aims = aims
	return [session, sim, briefings]


func test_a_quiet_week_sends_nothing() -> void:
	var g := _game(1)
	assert_true((g[2] as BriefingSystem).week().is_empty())


func test_the_week_lists_the_news() -> void:
	var g := _game(2)
	var session: GameSession = g[0]
	session.knowledge.add_report(session.tick, "", "A bridge collapses", "", {"kind": "news"})
	var r := (g[2] as BriefingSystem).week()
	assert_eq(str(r["kind"]), "briefing")
	assert_true(str(r["body"]).contains("A bridge collapses"))


func test_the_situation_report_comes_every_five_years() -> void:
	var g := _game(3)
	var session: GameSession = g[0]
	var briefings: BriefingSystem = g[2]
	briefings.on_day(g[1])
	var count := func() -> int: return session.knowledge.reports.filter(func(r: Dictionary) -> bool: return str(r.get("stamp", "")) == "SITUATION").size()
	assert_eq(count.call(), 1)
	briefings.on_day(g[1])
	assert_eq(count.call(), 1, "not again the next day")


func test_the_deputy_speaks_up_when_money_is_short() -> void:
	var g := _game(4)
	var session: GameSession = g[0]
	session.service.money = 10
	var items := (g[2] as BriefingSystem).advice()
	assert_true(items.any(func(s: String) -> bool: return s.begins_with("Money is short")))
