extends "res://tests/test_case.gd"


class CountingSystem:
	var hours := 0
	var days := 0
	var months := 0
	var years := 0

	func on_hour(_sim: Simulation) -> void:
		hours += 1

	func on_day(_sim: Simulation) -> void:
		days += 1

	func on_month(_sim: Simulation) -> void:
		months += 1

	func on_year(_sim: Simulation) -> void:
		years += 1


func test_24_hours_is_one_day() -> void:
	var sim := Simulation.new(GameSession.new(1))
	sim.advance(23)
	assert_eq(sim.session.date.format_iso(), "1949-01-03", "still the first day")
	assert_eq(sim.session.hour(), 23)
	sim.advance(1)
	assert_eq(sim.session.date.format_iso(), "1949-01-04")
	assert_eq(sim.session.hour(), 0)


func test_systems_are_called() -> void:
	var sim := Simulation.new(GameSession.new(1))
	var counter := CountingSystem.new()
	sim.add_system(counter)
	sim.advance(24 * 365)   # 3 Jan 1949 + 365 days = 3 Jan 1950
	assert_eq(counter.hours, 24 * 365)
	assert_eq(counter.days, 365)
	assert_eq(counter.months, 12)
	assert_eq(counter.years, 1)
	assert_eq(sim.session.date.format_iso(), "1950-01-03")


func test_scheduled_event_fires_once_at_the_right_hour() -> void:
	var sim := Simulation.new(GameSession.new(1))
	var fired: Array = []
	sim.register_handler("ping", func(e: Dictionary) -> void: fired.append(sim.session.tick))
	sim.schedule_in(10, "ping")
	sim.advance(9)
	assert_eq(fired.size(), 0, "not yet")
	sim.advance(5)
	assert_eq(fired, [10])


func test_handlers_can_schedule_follow_up_events() -> void:
	var sim := Simulation.new(GameSession.new(1))
	var count := [0]
	sim.register_handler("repeat", func(_e: Dictionary) -> void:
		count[0] += 1
		sim.schedule_in(24, "repeat"))
	sim.schedule_in(24, "repeat")
	sim.advance(24 * 7)
	assert_eq(count[0], 7, "once per day for a week")


func test_game_ends_at_end_date() -> void:
	var s := GameSession.new(1)
	s.end_date = GameDate.new(1949, 1, 6)
	var sim := Simulation.new(s)
	var ended := [false]
	sim.game_ended.connect(func() -> void: ended[0] = true)
	sim.advance(24 * 10)
	assert_true(ended[0], "game_ended emitted")
	assert_eq(s.phase, GamePhase.Id.GAME_OVER)
	assert_eq(s.date.format_iso(), "1949-01-06", "time stops at the end date")


func test_no_end_date_means_the_game_continues() -> void:
	var sim := Simulation.new(GameSession.new(1))
	sim.advance(24 * 365 * 3)
	assert_true(sim.is_running())
