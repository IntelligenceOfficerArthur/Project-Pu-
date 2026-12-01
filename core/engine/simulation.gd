class_name Simulation
extends RefCounted
## The engine loop. Advances a GameSession hour by hour.
##
## Real time only decides HOW MANY hours to advance (see the GameState autoload);
## the simulation itself is step-based and deterministic: the same seed and the
## same commands always give the same result.
##
## Systems are objects added with add_system(). They may implement any of:
##   on_hour(sim: Simulation), on_day(sim), on_month(sim), on_year(sim)
## Scheduled events are dispatched to handlers registered with register_handler().

signal day_started(date: GameDate)
signal month_started(date: GameDate)
signal year_started(date: GameDate)
signal game_ended()

var session: GameSession
var _systems: Array[Object] = []
var _handlers: Dictionary = {}   # event type -> Array[Callable]


func _init(p_session: GameSession) -> void:
	session = p_session


func add_system(system: Object) -> void:
	_systems.append(system)


## handler receives the event dictionary: {id, tick, type, data}.
func register_handler(event_type: String, handler: Callable) -> void:
	if not _handlers.has(event_type):
		_handlers[event_type] = []
	_handlers[event_type].append(handler)


## Schedules an event a number of hours from now. Returns its id.
func schedule_in(hours: int, event_type: String, data: Dictionary = {}) -> int:
	return session.scheduler.schedule(session.tick + maxi(hours, 1), event_type, data)


func is_running() -> bool:
	return session.phase != GamePhase.Id.GAME_OVER


## Advances the game by the given number of hours (stops early if the game ends).
func advance(hours: int) -> void:
	for i in hours:
		if not is_running():
			return
		_step()


func _step() -> void:
	session.tick += 1
	var new_day := session.tick % GameSession.HOURS_PER_DAY == 0
	var new_month := false
	var new_year := false
	if new_day:
		var old_month := session.date.month
		var old_year := session.date.year
		session.date.add_days(1)
		new_month = session.date.month != old_month
		new_year = session.date.year != old_year

	for event in session.scheduler.pop_due(session.tick):
		_dispatch(event)

	_run_systems("on_hour")
	if new_day:
		_run_systems("on_day")
		day_started.emit(session.date)
	if new_month:
		_run_systems("on_month")
		month_started.emit(session.date)
	if new_year:
		_run_systems("on_year")
		year_started.emit(session.date)

	if session.has_reached_end_date():
		session.phase = GamePhase.Id.GAME_OVER
		game_ended.emit()


func _dispatch(event: Dictionary) -> void:
	var handlers: Array = _handlers.get(event["type"], [])
	if handlers.is_empty():
		push_warning("Simulation: no handler for event type '%s'" % event["type"])
	for handler: Callable in handlers:
		handler.call(event)


func _run_systems(method: String) -> void:
	for system in _systems:
		if system.has_method(method):
			system.call(method, self)
