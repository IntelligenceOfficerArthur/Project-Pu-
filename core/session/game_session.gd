class_name GameSession
extends RefCounted
## All the state of one run. Pure data, no nodes, so it can be tested, saved and
## simulated headless. Behaviour lives in Simulation and the systems.

const SAVE_VERSION := 14
const START_YEAR := 1949
const START_MONTH := 1
const START_DAY := 3          ## Monday, 3 January 1949, 00:00
const HOURS_PER_DAY := 24

var seed_value: int = 0
var rng: GameRandom
## Hours since the start of the game. One tick = one in-game hour.
var tick: int = 0
## The current calendar day (kept in step with tick by the Simulation).
var date: GameDate
var phase: int = GamePhase.Id.CAMPAIGN
## The game ends on this date. null = no end date (not decided yet).
var end_date: GameDate = null
var world: World
var scheduler: Scheduler
## What the player's service believes about hidden attributes.
var knowledge: Knowledge
## Leads currently open or being worked on.
var opportunities: OpportunityBoard
## The service: money, red tape, trust, agenda and reviews.
var service: ServiceState
## Hidden: actors' grievances, plans and traces.
var actors: ActorState
## The home country's strengths and weaknesses (CountryProfile):
## {"traits": [ids], "mods": {effect: value}, "enemy_id": country id or ""}
var profile: Dictionary = {}
## World events and case files.
var story: StoryState
## The player's agency: name, directorates, chiefs.
var agency: Agency
## Intelligence stations (see StationSystem).
var stations: Dictionary = {}
## Intelligence sections and Section Chiefs (see SectionSystem).
var sections: Dictionary = {}


func _init(p_seed: int = 0) -> void:
	seed_value = p_seed
	rng = GameRandom.new(p_seed)
	date = GameDate.new(START_YEAR, START_MONTH, START_DAY)
	world = World.new()
	scheduler = Scheduler.new()
	knowledge = Knowledge.new()
	opportunities = OpportunityBoard.new()
	service = ServiceState.new()
	actors = ActorState.new()
	story = StoryState.new()
	agency = Agency.new()


## An effect of the country's profile and of the agency (directorates, chief)
## combined: multipliers ("*_mult", default 1) multiply, others add.
func mod(key: String, default: float = 0.0) -> float:
	var from_profile := float(profile.get("mods", {}).get(key, default))
	if key.ends_with("_mult"):
		return from_profile * maxf(float(agency.mods.get(key, 1.0)), 0.1)
	return from_profile + float(agency.mods.get(key, 0.0))


## Changes the government's confidence. The Director's standing makes gains
## bigger; their staying power makes losses smaller.
func change_trust(amount: int) -> void:
	var scaled := amount
	if amount > 0:
		scaled = maxi(roundi(amount * mod("praise_mult", 1.0)), 1)
	elif amount < 0:
		scaled = mini(roundi(amount * mod("blame_mult", 1.0)), -1)
	service.trust = clampi(service.trust + scaled, 0, 100)


func hour() -> int:
	return tick % HOURS_PER_DAY


## 0 = Monday ... 6 = Sunday (the game starts on a Monday).
func weekday() -> int:
	return (tick / HOURS_PER_DAY) % 7


## The calendar date at a given tick.
func date_at(at_tick: int) -> GameDate:
	var d := GameDate.new(START_YEAR, START_MONTH, START_DAY)
	d.add_days(at_tick / HOURS_PER_DAY)
	return d


func has_reached_end_date() -> bool:
	return end_date != null and date.compare(end_date) >= 0


## "3 January 1949, 08:00"
func format_datetime() -> String:
	return "%s, %02d:00" % [date.format_long(), hour()]


func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION,
		"seed": str(seed_value),
		"rng": rng.to_dict(),
		"tick": tick,
		"date": date.to_dict(),
		"phase": GamePhase.to_key(phase),
		"end_date": end_date.to_dict() if end_date != null else null,
		"world": world.to_dict(),
		"scheduler": scheduler.to_dict(),
		"knowledge": knowledge.to_dict(),
		"opportunities": opportunities.to_dict(),
		"service": service.to_dict(),
		"actors": actors.to_dict(),
		"profile": profile.duplicate(true),
		"story": story.to_dict(),
		"agency": agency.to_dict(),
		"stations": stations.duplicate(true),
		"sections": sections.duplicate(true),
	}


## Returns null if the data is from an incompatible save version.
static func from_dict(data: Dictionary) -> GameSession:
	if int(data.get("version", 0)) != SAVE_VERSION:
		return null
	var session := GameSession.new(str(data.get("seed", "0")).to_int())
	session.rng.load_dict(data.get("rng", {}))
	session.tick = int(data.get("tick", 0))
	session.date = GameDate.from_dict(data.get("date", {}))
	session.phase = GamePhase.from_key(str(data.get("phase", "CAMPAIGN")))
	if data.get("end_date") is Dictionary:
		session.end_date = GameDate.from_dict(data["end_date"])
	session.world = World.from_dict(data.get("world", {}))
	session.scheduler.load_dict(data.get("scheduler", {}))
	session.knowledge.load_dict(data.get("knowledge", {}))
	session.opportunities.load_dict(data.get("opportunities", {}))
	session.service.load_dict(data.get("service", {}))
	session.actors.load_dict(data.get("actors", {}))
	session.profile = data.get("profile", {})
	session.story.load_dict(data.get("story", {}))
	session.agency.load_dict(data.get("agency", {}))
	session.stations = data.get("stations", {})
	session.sections = data.get("sections", {})
	return session
