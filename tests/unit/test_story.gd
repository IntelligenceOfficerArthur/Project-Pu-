extends "res://tests/test_case.gd"
## World events and case files (StorySystem).

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


## A session with all systems wired as in GameState, without autoloads.
func _systems(seed_value: int) -> Dictionary:
	var session := GameSession.new(seed_value)
	var map := MapData.load_from()
	var history := HistoryGenerator.new(session.rng, registry, map).generate()
	session.world = WorldGenerator.new(session.rng, registry).generate(1978, 0, map, history)
	CountryProfile.apply(session, registry)
	var sim := Simulation.new(session)
	var opportunities := OpportunitySystem.new(sim, registry)
	sim.add_system(opportunities)
	var actors := ActorSystem.new(sim, registry)
	sim.add_system(actors)
	actors.initialize()
	var story := StorySystem.new(sim, registry)
	sim.add_system(story)
	story.opportunities = opportunities
	story.actors = actors
	opportunities.story = story
	return {"session": session, "sim": sim, "story": story, "opportunities": opportunities}


func test_events_happen_on_their_own() -> void:
	var s := _systems(3)
	var session: GameSession = s["session"]
	var sim: Simulation = s["sim"]
	sim.advance(24 * 180)
	var events := session.knowledge.reports.filter(func(r: Dictionary) -> bool: return r.has("event"))
	assert_true(events.size() >= 6, "several events in six months (got %d)" % events.size())
	for r in events:
		assert_false(str(r["title"]).contains("{") or str(r["body"]).contains("{"), "no unfilled text: %s" % r["title"])


func test_every_event_can_fire_and_fills_its_text() -> void:
	var s := _systems(5)
	var story: StorySystem = s["story"]
	var session: GameSession = s["session"]
	for e in registry.get_all("world_events"):
		session.story.cooldowns.clear()
		var report := story.fire_event(str(e["id"]), {"enemy": session.world.countries.keys()[1]})
		if report.is_empty():
			continue   # its conditions do not hold in this world
		assert_false(str(report["title"]).contains("{") or str(report["body"]).contains("{"),
				"%s: %s / %s" % [e["id"], report["title"], report["body"]])


func test_a_case_file_runs_to_its_end() -> void:
	var s := _systems(7)
	var story: StorySystem = s["story"]
	var session: GameSession = s["session"]
	var sim: Simulation = s["sim"]
	session.service.money = 500
	session.service.red_tape = 20
	var t := story.open_thread("bombing")
	assert_eq(t["status"], "open")
	assert_false(story.choices(t).is_empty(), "a decision is needed")
	var reports_before := session.knowledge.reports.size()
	assert_true(story.choose(int(t["id"]), "investigate"), "the investigation can be paid for")
	assert_true(story.choices(t).is_empty(), "no new decision while it runs")
	sim.advance(24 * 31)
	assert_eq(t["status"], "closed", "the investigation reported and the file closed")
	assert_true(session.knowledge.reports.size() > reports_before, "a report came back")
	assert_true(t["notes"].size() >= 3, "the file keeps its notes")


func test_the_default_is_taken_at_the_deadline() -> void:
	var s := _systems(8)
	var story: StorySystem = s["story"]
	var sim: Simulation = s["sim"]
	var t := story.open_thread("leak")
	sim.advance(24 * 12)
	assert_eq(t["status"], "closed", "the default (let it go) was taken and resolved")
	var text := " ".join(t["notes"].map(func(n: Dictionary) -> String: return n["text"]))
	assert_true(text.contains("No decision was taken in time"), "the file says so")


func test_outcomes_follow_the_hidden_truth() -> void:
	# A genuine walk-in never names an innocent; a planted one never names the real agent.
	for seed_value in range(20, 32):
		var s := _systems(seed_value)
		var story: StorySystem = s["story"]
		var session: GameSession = s["session"]
		var sim: Simulation = s["sim"]
		session.service.money = 500
		var t := story.open_thread("walk_in")
		story.choose(int(t["id"]), "debrief")
		sim.advance(24 * 15)
		var named := ""
		for r in session.knowledge.reports:
			if int(r.get("thread_id", -1)) == int(t["id"]) and str(r.get("sign", "")) == "foreign_agent":
				named = str(r["character_id"])
		if named == "":
			continue
		var person := session.world.get_character(named)
		if bool(t["facts"]["genuine"]):
			assert_true(person.secret_employer != "", "a genuine defector names a real agent")
		else:
			assert_eq(person.secret_employer, "", "a planted defector names an innocent")


func test_signs_about_a_person_go_into_one_file() -> void:
	var s := _systems(9)
	var opportunities: OpportunitySystem = s["opportunities"]
	var session: GameSession = s["session"]
	var world := session.world
	var target: Character = null
	for c in world.characters_in(world.home_country_id):
		if c.role == "general":
			target = c
	var a := opportunities.create("night_drives", target.id)
	var b := opportunities.create("unexplained_money", target.id)
	assert_true(a.has("thread_id"), "the lead is filed")
	assert_eq(a["thread_id"], b["thread_id"], "both leads in the same file")
	var file: Dictionary = session.story.get_thread(int(a["thread_id"]))
	assert_eq(file["type"], "suspect")
	assert_true(str(file["title"]).contains(target.display_name()))


func test_story_survives_save_and_load() -> void:
	var s := _systems(10)
	var story: StorySystem = s["story"]
	var session: GameSession = s["session"]
	story.open_thread("border", {"enemy": session.world.countries.keys()[2]})
	var loaded := GameSession.from_dict(JSON.parse_string(JSON.stringify(session.to_dict())))
	assert_eq(loaded.story.threads.size(), session.story.threads.size())
	assert_eq(JSON.stringify(loaded.story.to_dict()), JSON.stringify(session.story.to_dict()))
