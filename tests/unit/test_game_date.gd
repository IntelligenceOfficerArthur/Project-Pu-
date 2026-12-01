extends "res://tests/test_case.gd"


func test_add_days_within_month() -> void:
	var d := GameDate.new(1978, 1, 2)
	d.add_days(7)
	assert_eq(d.format_iso(), "1978-01-09")


func test_add_days_across_month_and_year() -> void:
	var d := GameDate.new(1978, 12, 28)
	d.add_days(7)
	assert_eq(d.format_iso(), "1979-01-04")


func test_leap_years() -> void:
	assert_true(GameDate.is_leap_year(1980))
	assert_false(GameDate.is_leap_year(1978))
	assert_false(GameDate.is_leap_year(1900))
	assert_true(GameDate.is_leap_year(2000))
	var d := GameDate.new(1980, 2, 28)
	d.add_days(1)
	assert_eq(d.format_iso(), "1980-02-29")


func test_a_year_of_weeks() -> void:
	var d := GameDate.new(1978, 1, 2)
	for i in 52:
		d.add_days(7)
	assert_eq(d.format_iso(), "1979-01-01")


func test_compare() -> void:
	var a := GameDate.new(1978, 5, 1)
	assert_eq(a.compare(GameDate.new(1978, 5, 2)), -1)
	assert_eq(a.compare(GameDate.new(1978, 5, 1)), 0)
	assert_eq(a.compare(GameDate.new(1977, 12, 31)), 1)


func test_format_long() -> void:
	assert_eq(GameDate.new(1978, 1, 2).format_long(), "2 January 1978")


func test_dict_round_trip() -> void:
	var d := GameDate.new(1979, 11, 4)
	assert_eq(GameDate.from_dict(d.to_dict()).format_iso(), "1979-11-04")
