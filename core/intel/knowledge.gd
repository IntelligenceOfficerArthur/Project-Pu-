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
## character id -> [trait ids] the service has discovered (secret traits).
## Public traits (data/traits.json "visibility": "public") are always known.
var known_traits: Dictionary = {}
## Intelligence reports received, newest last:
## {id, tick, character_id, title, body}
var reports: Array[Dictionary] = []
var _next_report_id: int = 1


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


## Is this trait of the character known to the player's service?
func knows_trait(character_id: String, trait_entry: Dictionary) -> bool:
	if trait_entry.get("visibility", "public") == "public":
		return true
	return known_traits.get(character_id, []).has(trait_entry["id"])


func learn_trait(character_id: String, trait_id: String) -> void:
	if not known_traits.has(character_id):
		known_traits[character_id] = []
	if not known_traits[character_id].has(trait_id):
		known_traits[character_id].append(trait_id)


func add_report(tick: int, character_id: String, title: String, body: String) -> Dictionary:
	var report := {"id": _next_report_id, "tick": tick, "character_id": character_id, "title": title, "body": body}
	_next_report_id += 1
	reports.append(report)
	return report


func reports_on(character_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for r in reports:
		if r["character_id"] == character_id:
			result.append(r)
	return result


func to_dict() -> Dictionary:
	return {
		"estimates": _estimates.duplicate(true),
		"known_traits": known_traits.duplicate(true),
		"reports": reports.duplicate(true),
		"next_report_id": _next_report_id,
	}


func load_dict(data: Dictionary) -> void:
	_estimates.clear()
	var estimates: Dictionary = data.get("estimates", {})
	for char_id in estimates:
		var table := {}
		for attr_id in estimates[char_id]:
			var e: Array = estimates[char_id][attr_id]
			table[str(attr_id)] = [float(e[0]), float(e[1])]
		_estimates[str(char_id)] = table
	known_traits.clear()
	var kt: Dictionary = data.get("known_traits", {})
	for char_id in kt:
		var ids: Array = []
		for trait_id in kt[char_id]:
			ids.append(str(trait_id))
		known_traits[str(char_id)] = ids
	reports.clear()
	for r in data.get("reports", []):
		reports.append({
			"id": int(r["id"]), "tick": int(r["tick"]), "character_id": str(r["character_id"]),
			"title": str(r["title"]), "body": str(r["body"]),
		})
	_next_report_id = int(data.get("next_report_id", reports.size() + 1))
