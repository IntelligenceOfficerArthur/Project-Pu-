class_name Knowledge
extends RefCounted
## What the player's service believes about characters' hidden attributes.
##
## Each estimate is a mean and a variance. Before anything is known, the
## estimate is a wide "prior" based on the attribute's range. Every observation
## (an investigation report, a file, a source) is noisy; observations are
## combined by inverse-variance weighting, so more and better observations
## narrow the estimate. Wrong observations can mislead it.

## character id -> { attribute id -> [mean, variance] }
var _estimates: Dictionary = {}
## character id -> tick when the running investigation reports
var pending: Dictionary = {}


## The prior for an attribute definition (from data/character_attributes.json).
static func prior(attribute: Dictionary) -> Array[float]:
	var lo := float(attribute["min"])
	var hi := float(attribute["max"])
	var sd := (hi - lo) / 4.0
	return [(lo + hi) / 2.0, sd * sd]


## Returns {"mean": float, "sd": float}.
func get_estimate(character_id: String, attribute: Dictionary) -> Dictionary:
	var e: Array = _estimates.get(character_id, {}).get(attribute["id"], prior(attribute))
	return {"mean": float(e[0]), "sd": sqrt(float(e[1]))}


## Adds one observation with the given standard deviation (its noise).
func observe(character_id: String, attribute: Dictionary, value: float, sd: float) -> void:
	if not _estimates.has(character_id):
		_estimates[character_id] = {}
	var table: Dictionary = _estimates[character_id]
	var e: Array = table.get(attribute["id"], prior(attribute))
	var old_var := float(e[1])
	var obs_var := maxf(sd * sd, 0.0001)
	var new_var := 1.0 / (1.0 / old_var + 1.0 / obs_var)
	var new_mean := new_var * (float(e[0]) / old_var + value / obs_var)
	table[attribute["id"]] = [new_mean, new_var]


## For things the service knows for certain (e.g. the Director about themselves).
func set_exact(character_id: String, attribute: Dictionary, value: float) -> void:
	if not _estimates.has(character_id):
		_estimates[character_id] = {}
	_estimates[character_id][attribute["id"]] = [value, 0.01]


## Words for the player, e.g. "probably high, perhaps moderate".
func describe(character_id: String, attribute: Dictionary) -> String:
	var e := get_estimate(character_id, attribute)
	return Likelihood.describe(e["mean"], e["sd"], float(attribute["min"]), float(attribute["max"]))


func is_pending(character_id: String) -> bool:
	return pending.has(character_id)


func to_dict() -> Dictionary:
	return {"estimates": _estimates.duplicate(true), "pending": pending.duplicate()}


func load_dict(data: Dictionary) -> void:
	_estimates.clear()
	pending.clear()
	var estimates: Dictionary = data.get("estimates", {})
	for char_id in estimates:
		var table := {}
		for attr_id in estimates[char_id]:
			var e: Array = estimates[char_id][attr_id]
			table[str(attr_id)] = [float(e[0]), float(e[1])]
		_estimates[str(char_id)] = table
	var p: Dictionary = data.get("pending", {})
	for char_id in p:
		pending[str(char_id)] = int(p[char_id])
