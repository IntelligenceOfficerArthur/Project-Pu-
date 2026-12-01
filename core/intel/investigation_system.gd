class_name InvestigationSystem
extends RefCounted
## Investigating a character: after DURATION_HOURS a report arrives with noisy
## observations of a few of their hidden attributes. Attributes that are easy to
## observe (public reputation, piety) come back more accurately than hidden ones
## (loyalty, leak risk). Also sets up what the service knows at the start.

signal investigation_completed(character_id: String)

const EVENT_TYPE := "investigation_complete"
const DURATION_HOURS := 24 * 7
const ATTRIBUTES_PER_REPORT := 5
## Noise of one observation, from hard-to-observe to easy-to-observe attributes.
const WORST_SD := 30.0
const BEST_SD := 6.0
## Starting files: a personnel or public file is vaguer than an investigation.
const FILE_SD_MULTIPLIER := 1.5
const PUBLIC_OBSERVABILITY := 0.6

var sim: Simulation
var data: DataRegistry


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data
	sim.register_handler(EVENT_TYPE, _on_complete)


## Starts an investigation. Returns false if one is already running.
func start(character_id: String) -> bool:
	var knowledge := sim.session.knowledge
	if knowledge.is_pending(character_id) or sim.session.world.get_character(character_id) == null:
		return false
	sim.schedule_in(DURATION_HOURS, EVENT_TYPE, {"character_id": character_id})
	knowledge.pending[character_id] = sim.session.tick + DURATION_HOURS
	return true


static func noise_sd(attribute: Dictionary) -> float:
	return lerpf(WORST_SD, BEST_SD, float(attribute.get("observability", 0.5)))


func _on_complete(event: Dictionary) -> void:
	var character_id := str(event["data"]["character_id"])
	var session := sim.session
	session.knowledge.pending.erase(character_id)
	var c := session.world.get_character(character_id)
	if c == null:
		return
	var pool: Array = data.get_all("character_attributes")
	session.rng.shuffle(pool)
	for a in pool.slice(0, ATTRIBUTES_PER_REPORT):
		_observe(c, a, noise_sd(a))
	investigation_completed.emit(character_id)


func _observe(c: Character, attribute: Dictionary, sd: float) -> void:
	var true_value := float(c.get_attribute(str(attribute["id"])))
	sim.session.knowledge.observe(c.id, attribute, true_value + sim.session.rng.rand_normal(0.0, sd), sd)


## What the service knows on day one:
## - the Director knows themselves exactly;
## - home-country leaders and group commanders have a vague file on everything;
## - foreign leaders and commanders: only easily observed (public) attributes.
func seed_initial_knowledge() -> void:
	var world := sim.session.world
	var attributes := data.get_all("character_attributes")
	for c: Character in world.characters.values():
		for a in attributes:
			if c.id == world.player_character_id:
				sim.session.knowledge.set_exact(c.id, a, c.get_attribute(str(a["id"])))
			elif c.country_id == world.home_country_id or float(a.get("observability", 0.0)) >= PUBLIC_OBSERVABILITY:
				_observe(c, a, noise_sd(a) * FILE_SD_MULTIPLIER)
