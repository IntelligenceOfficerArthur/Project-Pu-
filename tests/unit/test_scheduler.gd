extends "res://tests/test_case.gd"


func test_events_come_out_in_tick_order() -> void:
	var s := Scheduler.new()
	s.schedule(30, "c")
	s.schedule(10, "a")
	s.schedule(20, "b")
	var due := s.pop_due(100)
	assert_eq(due.map(func(e: Dictionary) -> String: return e["type"]), ["a", "b", "c"])


func test_same_tick_keeps_scheduling_order() -> void:
	var s := Scheduler.new()
	s.schedule(5, "first")
	s.schedule(5, "second")
	s.schedule(5, "third")
	var due := s.pop_due(5)
	assert_eq(due.map(func(e: Dictionary) -> String: return e["type"]), ["first", "second", "third"])


func test_only_due_events_are_popped() -> void:
	var s := Scheduler.new()
	s.schedule(5, "now")
	s.schedule(6, "later")
	assert_eq(s.pop_due(5).size(), 1)
	assert_eq(s.size(), 1)
	assert_eq(s.next_tick(), 6)


func test_cancel() -> void:
	var s := Scheduler.new()
	var id := s.schedule(5, "x")
	assert_true(s.cancel(id))
	assert_false(s.cancel(id), "cannot cancel twice")
	assert_eq(s.size(), 0)
	assert_eq(s.next_tick(), -1)


func test_save_round_trip() -> void:
	var s := Scheduler.new()
	s.schedule(9, "b", {"n": 2})
	s.schedule(3, "a", {"n": 1})
	var loaded := Scheduler.new()
	loaded.load_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	var due := loaded.pop_due(10)
	assert_eq(due.size(), 2)
	assert_eq(due[0]["type"], "a")
	assert_eq(int(due[1]["data"]["n"]), 2)
	var new_id := loaded.schedule(20, "c")
	assert_true(new_id > 2, "ids continue after loading")
