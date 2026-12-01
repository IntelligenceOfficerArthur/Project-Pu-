class_name GameDate
extends RefCounted
## A simple calendar date (Gregorian) used for the in-game clock.

const MONTH_NAMES: Array[String] = [
	"January", "February", "March", "April", "May", "June",
	"July", "August", "September", "October", "November", "December",
]

var year: int
var month: int
var day: int


func _init(p_year: int = 1978, p_month: int = 1, p_day: int = 1) -> void:
	year = p_year
	month = p_month
	day = p_day


static func is_leap_year(y: int) -> bool:
	return (y % 4 == 0 and y % 100 != 0) or y % 400 == 0


static func days_in_month(y: int, m: int) -> int:
	match m:
		2:
			return 29 if is_leap_year(y) else 28
		4, 6, 9, 11:
			return 30
		_:
			return 31


## Moves the date forward by n days (n must be >= 0).
func add_days(n: int) -> void:
	assert(n >= 0, "add_days only moves forward")
	day += n
	while day > days_in_month(year, month):
		day -= days_in_month(year, month)
		month += 1
		if month > 12:
			month = 1
			year += 1


## -1 if this date is earlier than other, 0 if equal, 1 if later.
func compare(other: GameDate) -> int:
	var a := year * 10000 + month * 100 + day
	var b := other.year * 10000 + other.month * 100 + other.day
	return signi(a - b)


func duplicate_date() -> GameDate:
	return GameDate.new(year, month, day)


## "2 January 1978"
func format_long() -> String:
	return "%d %s %d" % [day, MONTH_NAMES[month - 1], year]


## "1978-01-02"
func format_iso() -> String:
	return "%04d-%02d-%02d" % [year, month, day]


func to_dict() -> Dictionary:
	return {"year": year, "month": month, "day": day}


static func from_dict(data: Dictionary) -> GameDate:
	return GameDate.new(int(data.get("year", 1978)), int(data.get("month", 1)), int(data.get("day", 1)))
