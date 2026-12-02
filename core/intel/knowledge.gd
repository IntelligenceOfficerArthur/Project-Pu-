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
## Reports received, newest last:
## {id, tick, character_id, title, body, kind, discovered: [trait ids], observed: [attribute ids]}
## kind: "intel" (a report on a person) or "review" (the government's review).
var reports: Array[Dictionary] = []
var _next_report_id: int = 1
## What the service suspects people of (data/suspicions.json):
## character id -> { suspicion id -> [ {weight, report_id, detail} ] }
## Each piece of evidence has a weight 0..1; confidence combines them as
## independent evidence: 1 - product(1 - weight). Evidence can be false.
var suspicions: Dictionary = {}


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


## Takes back an observation (it came from a source now known to be false).
## Inverse-variance combination is reversible: remove its weight and its pull.
func unobserve(character_id: String, attribute: Dictionary, value: float, sd: float) -> void:
	var table: Dictionary = _estimates.get(character_id, {})
	if not table.has(attribute["id"]):
		return
	var e: Array = table[attribute["id"]]
	var obs_var := maxf(sd * sd, 0.0001)
	var precision := 1.0 / float(e[1]) - 1.0 / obs_var
	var p := prior(attribute)
	precision = maxf(precision, 1.0 / float(p[1]))
	var new_var := 1.0 / precision
	var new_mean := new_var * (float(e[0]) / float(e[1]) - value / obs_var)
	table[attribute["id"]] = [clampf(new_mean, float(attribute["min"]), float(attribute["max"])), new_var]


## For things the service knows for certain (e.g. the Director about themselves).
func set_exact(character_id: String, attribute: Dictionary, value: float) -> void:
	if not _estimates.has(character_id):
		_estimates[character_id] = {}
	_estimates[character_id][attribute["id"]] = [value, 0.01]


## How sure the service is: the probability of the most likely band (0..1).
## 0.63 or more reads as "probably", 0.87 or more as "almost certainly".
func confidence(character_id: String, attribute: Dictionary) -> float:
	var e := get_estimate(character_id, attribute)
	var probs := Likelihood.band_probabilities(e["mean"], e["sd"], float(attribute["min"]), float(attribute["max"]))
	var best := 0.0
	for p in probs:
		best = maxf(best, p)
	return best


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


func add_report(tick: int, character_id: String, title: String, body: String, extra: Dictionary = {}) -> Dictionary:
	var report := {
		"id": _next_report_id, "tick": tick, "character_id": character_id, "title": title, "body": body,
		"kind": "intel", "discovered": [], "observed": [],
	}
	report.merge(extra, true)
	_next_report_id += 1
	reports.append(report)
	return report


func add_suspicion(character_id: String, kind: String, weight: float, report_id: int, detail: String = "") -> void:
	if not suspicions.has(character_id):
		suspicions[character_id] = {}
	if not suspicions[character_id].has(kind):
		suspicions[character_id][kind] = []
	suspicions[character_id][kind].append({"weight": clampf(weight, 0.0, 0.99), "report_id": report_id, "detail": detail})


## Removes all evidence against a person (e.g. cleared by interrogation).
func clear_suspicions(character_id: String) -> void:
	suspicions.erase(character_id)


## Strikes a report from the files: its evidence is withdrawn everywhere.
## Returns the people whose suspicions changed.
func discredit(report_id: int) -> Array[String]:
	var affected: Array[String] = []
	for char_id in suspicions.keys():
		for kind in suspicions[char_id].keys():
			var kept: Array = suspicions[char_id][kind].filter(func(e: Dictionary) -> bool: return int(e["report_id"]) != report_id)
			if kept.size() != suspicions[char_id][kind].size():
				if not affected.has(char_id):
					affected.append(char_id)
				suspicions[char_id][kind] = kept
	for r in reports:
		if int(r["id"]) == report_id:
			r["discredited"] = true
	return affected


## The reports that provided evidence against a person.
func evidence_reports(character_id: String) -> Array[int]:
	var ids: Array[int] = []
	for kind in suspicions.get(character_id, {}):
		for e in suspicions[character_id][kind]:
			if not ids.has(int(e["report_id"])):
				ids.append(int(e["report_id"]))
	return ids


## 0..1: how strongly the service suspects this person of this.
func suspicion(character_id: String, kind: String) -> float:
	var doubt := 1.0
	for e in suspicions.get(character_id, {}).get(kind, []):
		doubt *= 1.0 - float(e["weight"])
	return 1.0 - doubt


## The latest non-empty detail recorded for a suspicion (e.g. the employer).
func suspicion_detail(character_id: String, kind: String) -> String:
	var detail := ""
	for e in suspicions.get(character_id, {}).get(kind, []):
		if str(e.get("detail", "")) != "":
			detail = str(e["detail"])
	return detail


## Suspicion in words: "almost certainly", "probably", "possibly", "faintly".
static func suspicion_words(confidence: float) -> String:
	var word := Likelihood.confidence_word(confidence)
	return word if word != "" else "faintly"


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
		"suspicions": suspicions.duplicate(true),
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
			"title": str(r["title"]), "body": str(r["body"]), "kind": str(r.get("kind", "intel")),
			"discovered": Array(r.get("discovered", [])), "observed": Array(r.get("observed", [])),
			"trace": str(r.get("trace", "")), "planted": bool(r.get("planted", false)),
			"sign": str(r.get("sign", "")), "confirmed": bool(r.get("confirmed", false)),
			"discredited": bool(r.get("discredited", false)),
			"planted_by": str(r.get("planted_by", "")), "stamp": str(r.get("stamp", "")),
			"source_id": int(r.get("source_id", 0)), "grade": str(r.get("grade", "")),
			"case_id": int(r.get("case_id", 0)), "falsehoods": Array(r.get("falsehoods", [])),
			"assessment": str(r.get("assessment", "")), "false_name": str(r.get("false_name", "")),
		})
	_next_report_id = int(data.get("next_report_id", reports.size() + 1))
	suspicions.clear()
	var sus: Dictionary = data.get("suspicions", {})
	for char_id in sus:
		var kinds := {}
		for kind in sus[char_id]:
			var list: Array = []
			for e in sus[char_id][kind]:
				list.append({"weight": float(e["weight"]), "report_id": int(e["report_id"]), "detail": str(e.get("detail", ""))})
			kinds[str(kind)] = list
		suspicions[str(char_id)] = kinds
