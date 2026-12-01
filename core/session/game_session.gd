class_name GameSession
extends RefCounted
## All the state of one run. Pure data and logic, no nodes, so it can be
## tested, saved and (later) simulated headless.

const SAVE_VERSION := 1
const START_YEAR := 1978
const START_MONTH := 1
const START_DAY := 2        ## Monday, 2 January 1978
const DAYS_PER_TURN := 7    ## one turn = one week
## The run ends on this date (proposed, see GDD section 12 and open questions).
const END_YEAR := 1991
const END_MONTH := 12
const END_DAY := 31

var seed_value: int = 0
var rng: GameRandom
var date: GameDate
var turn: int = 0
var phase: int = GamePhase.Id.CAMPAIGN
## Placeholder for the generated world, countries, characters... (milestone M1).
var world: Dictionary = {}


func _init(p_seed: int = 0) -> void:
	seed_value = p_seed
	rng = GameRandom.new(p_seed)
	date = GameDate.new(START_YEAR, START_MONTH, START_DAY)


func advance_turn() -> void:
	turn += 1
	date.add_days(DAYS_PER_TURN)
	if has_reached_end_date():
		phase = GamePhase.Id.GAME_OVER


func end_date() -> GameDate:
	return GameDate.new(END_YEAR, END_MONTH, END_DAY)


func has_reached_end_date() -> bool:
	return date.compare(end_date()) >= 0


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"seed": str(seed_value),
		"rng": rng.to_dict(),
		"date": date.to_dict(),
		"turn": turn,
		"phase": GamePhase.to_key(phase),
		"world": world,
	}


## Returns null if the data is from an incompatible save version.
static func from_dict(data: Dictionary) -> GameSession:
	if int(data.get("version", 0)) != SAVE_VERSION:
		return null
	var session := GameSession.new(str(data.get("seed", "0")).to_int())
	session.rng.load_dict(data.get("rng", {}))
	session.date = GameDate.from_dict(data.get("date", {}))
	session.turn = int(data.get("turn", 0))
	session.phase = GamePhase.from_key(str(data.get("phase", "CAMPAIGN")))
	session.world = data.get("world", {})
	return session
