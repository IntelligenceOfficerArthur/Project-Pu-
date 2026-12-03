extends Node
## Holds the current GameSession and its Simulation, drives the real-time clock,
## and handles saving/loading.
##
## Real time works like this: each frame, the elapsed real seconds are turned
## into in-game hours according to the speed, and the Simulation advances by
## whole hours. Pausing simply stops this.

const DEFAULT_SAVE_PATH := "user://savegame.json"
## In-game hours per real second for each speed (index 0 is unused: paused).
const HOURS_PER_SECOND: Array[float] = [0.0, 1.0, 4.0, 12.0, 48.0]
const MAX_SPEED := 4
## Safety cap so a long frame (e.g. after a breakpoint) can't run away.
const MAX_HOURS_PER_FRAME := 96

var session: GameSession = null
var simulation: Simulation = null
var opportunities: OpportunitySystem = null
var agenda: AgendaSystem = null
var actors: ActorSystem = null
var actions: ActionSystem = null
var story: StorySystem = null
var agency: AgencySystem = null
var stations: StationSystem = null
var sections: SectionSystem = null
var investigations: InvestigationSystem = null
var sources: SourceSystem = null
var politics: PoliticsSystem = null
var captives: CaptiveSystem = null
var operations: OperationSystem = null
var secrets: SecretSystem = null
var escalation: EscalationSystem = null
var community: CommunitySystem = null
var holds: HoldSystem = null
var aims: AimsSystem = null
var briefings: BriefingSystem = null
## The world map (provinces, distances), loaded once.
var map: MapData = null
## Developer view: shows the hidden truth (true values, plans, plants).
## Toggled with F12 in debug builds only; never shown to players otherwise.
var debug_reveal: bool = false
var speed: int = 1
var paused: bool = true
var _hour_accumulator: float = 0.0


func has_session() -> bool:
	return session != null


## Starts a new run without the setup screens (tests, quick start): the first
## offered country, a default agency and the first candidate as chief.
## origin_index >= 0 picks that one of the origins open to the country (cycling).
func new_game(seed_value: int = -1, home_history_id: String = "", origin_index: int = -1) -> void:
	if seed_value < 0:
		seed_value = randi()  # the only use of the global RNG: choosing a seed
	_prepared = _build(seed_value, home_history_id)
	var candidates := prepare_agency()
	var extra := {}
	if origin_index >= 0:
		var origins := CommunitySystem.new(Simulation.new(_prepared), Data.registry).available_origins()
		extra["origin"] = str(origins[origin_index % origins.size()]["id"])
	found_agency("", extra, candidates[0])


## A world being prepared: generated, but the game has not started yet.
var _prepared: GameSession = null
var _prepared_agency: AgencySystem = null


## Generates a new world and returns the countries the player may serve:
## [{history_id, country (Country), dossier (document)}]. Then choose_country.
func prepare_new_game(seed_value: int = -1) -> Array[Dictionary]:
	if seed_value < 0:
		seed_value = randi()
	_prepared = _build(seed_value, "")
	var world := _prepared.world
	var result: Array[Dictionary] = []
	for id in world.home_candidates:
		var c := world.get_country(id)
		result.append({"history_id": c.history_id, "country": c,
				"dossier": CountryProfile.dossier(c, world, Data.registry)})
	return result


## The player chose a country. Same seed, so the same world; only the home differs.
func choose_country(home_history_id: String) -> void:
	if _prepared == null:
		_prepared = _build(randi(), home_history_id)
	elif _prepared.world.home_country().history_id != home_history_id:
		_prepared = _build(_prepared.seed_value, home_history_id)


## Candidates for the first chief of the agency (character ids).
func prepare_agency() -> Array[String]:
	_prepared_agency = AgencySystem.new(Simulation.new(_prepared), Data.registry)
	return _prepared_agency.offer_candidates().duplicate()


func prepared_session() -> GameSession:
	return _prepared


func prepared_agency() -> AgencySystem:
	return _prepared_agency


## Founds the agency (name, extra directorate points) with its first chief,
## and starts the game.
## points may also carry "origin", "layout" and "forms" (see AgencySystem.found).
func found_agency(agency_name: String, points: Dictionary, chief_id: String) -> void:
	_prepared_agency.found(agency_name, points)
	_prepared_agency.appoint(chief_id, true)
	var chosen := _prepared
	_prepared = null
	_prepared_agency = null
	_start(chosen)


## Kept for older callers: choose a country and found a default agency.
func start_prepared(home_history_id: String) -> void:
	choose_country(home_history_id)
	var candidates := prepare_agency()
	found_agency("", {}, candidates[0])


## Appoints a new chief after a dismissal.
func appoint_chief(character_id: String) -> bool:
	if not agency.appoint(character_id):
		return false
	agenda.start_new_agenda()
	EventBus.resources_changed.emit()
	return true


func _build(seed_value: int, home_history_id: String) -> GameSession:
	var new_session := GameSession.new(seed_value)
	# 500 years of history first; the world of 1978 is what survives of it.
	if map == null:
		map = MapData.load_from()
	var history := HistoryGenerator.new(new_session.rng, Data.registry, map).generate()
	var generator := WorldGenerator.new(new_session.rng, Data.registry)
	new_session.world = generator.generate(new_session.date.year, 0, map, history, home_history_id)
	return new_session


func _start(new_session: GameSession) -> void:
	_set_session(new_session)
	CountryProfile.apply(session, Data.registry)
	opportunities.refill_warrants()
	StartingKnowledge.apply(session, Data.registry)
	sections.found_starting_section()
	actors.initialize()
	agenda.start_new_agenda()
	EventBus.game_started.emit(session.seed_value)


func _set_session(new_session: GameSession) -> void:
	session = new_session
	simulation = Simulation.new(session)
	simulation.day_started.connect(EventBus.day_started.emit)
	simulation.month_started.connect(EventBus.month_started.emit)
	simulation.year_started.connect(EventBus.year_started.emit)
	simulation.game_ended.connect(EventBus.game_ended.emit)
	# Systems and event handlers are registered here.
	opportunities = OpportunitySystem.new(simulation, Data.registry)
	simulation.add_system(opportunities)
	opportunities.opportunity_added.connect(func(_o: Dictionary) -> void: EventBus.opportunities_changed.emit())
	opportunities.opportunity_expired.connect(func(_o: Dictionary) -> void: EventBus.opportunities_changed.emit())
	opportunities.resources_changed.connect(EventBus.resources_changed.emit)
	agenda = AgendaSystem.new(simulation, Data.registry)
	opportunities.agenda = agenda
	agenda.brief_requested.connect(func(target_id: String, attribute_id: String) -> void:
		opportunities.create("government_brief", target_id, {"observe": [attribute_id]}))
	# A new agenda or a review pauses the game so the player can read it.
	agenda.agenda_set.connect(func(a: Dictionary) -> void:
		EventBus.agenda_set.emit(a)
		set_paused(true))
	agenda.review_completed.connect(func(r: Dictionary) -> void:
		EventBus.review_completed.emit(r)
		EventBus.resources_changed.emit()
		set_paused(true))
	stations = StationSystem.new(simulation, Data.registry)
	simulation.add_system(stations)
	stations.opportunities = opportunities
	opportunities.stations = stations
	stations.stations_changed.connect(EventBus.threads_changed.emit)
	stations.resources_changed.connect(EventBus.resources_changed.emit)
	stations.report_received.connect(func(r: Dictionary) -> void:
		if r.get("kind") == "news":
			EventBus.news.emit(r)
		EventBus.report_received.emit(r))
	if map == null:
		map = MapData.load_from()
	sections = SectionSystem.new(simulation, Data.registry, map)
	simulation.add_system(sections)
	sections.opportunities = opportunities
	sections.stations = stations
	stations.sections = sections
	opportunities.sections = sections
	sections.sections_changed.connect(EventBus.threads_changed.emit)
	sections.resources_changed.connect(EventBus.resources_changed.emit)
	sections.report_received.connect(func(r: Dictionary) -> void:
		if r.get("kind") == "news":
			EventBus.news.emit(r)
		EventBus.report_received.emit(r))
	agency = AgencySystem.new(simulation, Data.registry)
	agency.chief_needed.connect(func(reason: String) -> void:
		set_paused(true)
		EventBus.chief_needed.emit(reason))
	agency.agency_changed.connect(EventBus.resources_changed.emit)
	# A dismissed chief does not end the game: the agency gets a new one.
	agenda.dismissed.connect(_chief_out)
	actors = ActorSystem.new(simulation, Data.registry)
	simulation.add_system(actors)
	actors.service_changed.connect(EventBus.resources_changed.emit)
	actors.trace_left.connect(opportunities.on_trace)
	actions = ActionSystem.new(simulation, Data.registry, actors)
	actions.opportunities = opportunities
	simulation.add_system(actions)
	actions.resources_changed.connect(EventBus.resources_changed.emit)
	actions.orders_changed.connect(EventBus.opportunities_changed.emit)
	actions.report_received.connect(EventBus.report_received.emit)
	investigations = InvestigationSystem.new(simulation, Data.registry, actions)
	investigations.sections = sections
	investigations.opportunities = opportunities
	simulation.add_system(investigations)
	actors.trace_left.connect(investigations.on_trace)
	investigations.resources_changed.connect(EventBus.resources_changed.emit)
	investigations.cases_changed.connect(EventBus.threads_changed.emit)
	investigations.report_received.connect(EventBus.report_received.emit)
	politics = PoliticsSystem.new(simulation, Data.registry)
	politics.opportunities = opportunities
	agenda.politics = politics
	simulation.add_system(politics)
	opportunities.fight_started.connect(politics.on_fight_started)
	opportunities.fight_started.connect(politics.on_fight_signal)
	actors.news.connect(politics.on_report)
	actors.government_changed.connect(func(_o: String, _n: String) -> void: politics.on_government_changed())
	politics.resources_changed.connect(EventBus.resources_changed.emit)
	politics.politics_changed.connect(EventBus.threads_changed.emit)
	politics.report_received.connect(func(r: Dictionary) -> void:
		if r.get("kind") == "news":
			EventBus.news.emit(r)
		EventBus.report_received.emit(r))
	var onboarding := OnboardingSystem.new(simulation, Data.registry)
	simulation.add_system(onboarding)
	onboarding.report_received.connect(EventBus.report_received.emit)
	sources = SourceSystem.new(simulation, Data.registry)
	sources.stations = stations
	sources.sections = sections
	sources.opportunities = opportunities
	actions.sources = sources
	simulation.add_system(sources)
	sources.resources_changed.connect(EventBus.resources_changed.emit)
	sources.sources_changed.connect(EventBus.threads_changed.emit)
	sources.report_received.connect(func(r: Dictionary) -> void:
		if r.get("kind") == "news":
			EventBus.news.emit(r)
		EventBus.report_received.emit(r))
	captives = CaptiveSystem.new(simulation, Data.registry)
	captives.actions = actions
	captives.opportunities = opportunities
	simulation.add_system(captives)
	captives.resources_changed.connect(EventBus.resources_changed.emit)
	captives.captives_changed.connect(EventBus.threads_changed.emit)
	captives.report_received.connect(func(r: Dictionary) -> void:
		if r.get("kind") == "news":
			EventBus.news.emit(r)
		EventBus.report_received.emit(r))
	operations = OperationSystem.new(simulation, Data.registry)
	operations.stations = stations
	operations.sections = sections
	operations.opportunities = opportunities
	simulation.add_system(operations)
	operations.resources_changed.connect(EventBus.resources_changed.emit)
	operations.operations_changed.connect(EventBus.threads_changed.emit)
	operations.report_received.connect(func(r: Dictionary) -> void:
		if r.get("kind") == "news":
			EventBus.news.emit(r)
		EventBus.report_received.emit(r))
	secrets = SecretSystem.new(simulation, Data.registry)
	secrets.actors = actors
	simulation.add_system(secrets)
	secrets.resources_changed.connect(EventBus.resources_changed.emit)
	secrets.report_received.connect(func(r: Dictionary) -> void:
		if r.get("kind") == "news":
			EventBus.news.emit(r)
		EventBus.report_received.emit(r))
	escalation = EscalationSystem.new(simulation, Data.registry)
	escalation.stations = stations
	escalation.sections = sections
	simulation.add_system(escalation)
	escalation.resources_changed.connect(EventBus.resources_changed.emit)
	escalation.report_received.connect(EventBus.report_received.emit)
	community = CommunitySystem.new(simulation, Data.registry)
	community.politics = politics
	simulation.add_system(community)
	community.resources_changed.connect(EventBus.resources_changed.emit)
	community.report_received.connect(EventBus.report_received.emit)
	holds = HoldSystem.new(simulation, Data.registry)
	holds.actors = actors
	simulation.add_system(holds)
	holds.resources_changed.connect(EventBus.resources_changed.emit)
	holds.holds_changed.connect(EventBus.threads_changed.emit)
	holds.report_received.connect(EventBus.report_received.emit)
	aims = AimsSystem.new(simulation, Data.registry)
	aims.holds = holds
	agenda.aims = aims
	simulation.add_system(aims)
	aims.report_received.connect(EventBus.report_received.emit)
	actors.government_changed.connect(func(_o: String, _n: String) -> void: aims.set_home_aims())
	briefings = BriefingSystem.new(simulation, Data.registry)
	briefings.holds = holds
	briefings.aims = aims
	briefings.community = community
	briefings.escalation = escalation
	simulation.add_system(briefings)
	briefings.report_received.connect(EventBus.report_received.emit)
	actors.news.connect(func(r: Dictionary) -> void:
		EventBus.news.emit(r)
		EventBus.report_received.emit(r))
	# A coup: either the new government sets an agenda, or the Director is out.
	actors.government_changed.connect(func(_old: String, _new: String) -> void:
		if actors.director_replaced != "":
			var why := actors.director_replaced
			actors.director_replaced = ""
			_chief_out(why)
		else:
			agenda.start_new_agenda()
		set_paused(true))
	story = StorySystem.new(simulation, Data.registry)
	simulation.add_system(story)
	story.opportunities = opportunities
	story.actors = actors
	actors.story = story
	opportunities.story = story
	story.report_received.connect(func(r: Dictionary) -> void:
		if r.get("kind") == "news":
			EventBus.news.emit(r)
		EventBus.report_received.emit(r))
	story.threads_changed.connect(EventBus.threads_changed.emit)
	story.report_received.connect(politics.on_report)
	story.resources_changed.connect(EventBus.resources_changed.emit)
	# A case file that needs a decision pauses the game.
	story.thread_opened.connect(func(_t: Dictionary) -> void: set_paused(true))
	opportunities.report_received.connect(func(r: Dictionary) -> void:
		EventBus.report_received.emit(r)
		EventBus.opportunities_changed.emit())
	_hour_accumulator = 0.0
	set_paused(true)


func _chief_out(reason: String) -> void:
	agency.dismiss_chief(reason)
	if session.service.end_reason != "":
		EventBus.dismissed.emit(session.service.end_reason)
	set_paused(true)


# --- Real-time clock ---------------------------------------------------------

func _process(delta: float) -> void:
	if simulation == null or paused or not simulation.is_running():
		return
	_hour_accumulator += delta * HOURS_PER_SECOND[speed]
	var hours := mini(int(_hour_accumulator), MAX_HOURS_PER_FRAME)
	if hours <= 0:
		return
	_hour_accumulator -= hours
	simulation.advance(hours)
	EventBus.time_advanced.emit(session.tick)


func toggle_debug_reveal() -> void:
	if OS.is_debug_build():
		debug_reveal = not debug_reveal
		EventBus.debug_reveal_changed.emit(debug_reveal)


func set_paused(value: bool) -> void:
	paused = value
	EventBus.speed_changed.emit(speed, paused)


func toggle_pause() -> void:
	set_paused(not paused)


func set_speed(value: int) -> void:
	speed = clampi(value, 1, MAX_SPEED)
	EventBus.speed_changed.emit(speed, paused)


## Advances by whole hours immediately (debug tool).
func advance_hours(hours: int) -> void:
	if simulation != null:
		simulation.advance(hours)
		EventBus.time_advanced.emit(session.tick)


# --- Save / load -------------------------------------------------------------

func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)


func save_game(path: String = DEFAULT_SAVE_PATH) -> Error:
	if session == null:
		return ERR_UNCONFIGURED
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(session.to_dict(), "\t"))
	return OK


func load_game(path: String = DEFAULT_SAVE_PATH) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return ERR_PARSE_ERROR
	var loaded := GameSession.from_dict(data)
	if loaded == null:
		return ERR_FILE_UNRECOGNIZED
	_set_session(loaded)
	EventBus.game_loaded.emit()
	return OK
