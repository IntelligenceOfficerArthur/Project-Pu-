class_name OpportunityBoard
extends RefCounted
## The opportunities currently known to the service. Saved with the session.
##
## An opportunity is a Dictionary:
##   id, template (id in data/opportunities.json), target_id, title, text,
##   source, created (tick), expires (tick), status, completes (tick, once accepted)
## status: "open" -> "in_progress" -> (removed when the report arrives)
##         "open" -> removed when declined or expired

const OPEN := "open"
const IN_PROGRESS := "in_progress"

var entries: Dictionary = {}   ## id -> opportunity
var _next_id: int = 1


func add(opportunity: Dictionary) -> Dictionary:
	opportunity["id"] = _next_id
	_next_id += 1
	entries[opportunity["id"]] = opportunity
	return opportunity


func get_opportunity(id: int) -> Dictionary:
	return entries.get(id, {})


func remove(id: int) -> void:
	entries.erase(id)


func with_status(status: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for o: Dictionary in entries.values():
		if o["status"] == status:
			result.append(o)
	return result


func has_open_on(target_id: String, template_id: String) -> bool:
	for o: Dictionary in entries.values():
		if o["target_id"] == target_id and o["template"] == template_id:
			return true
	return false


func to_dict() -> Dictionary:
	return {"next_id": _next_id, "entries": entries.values().duplicate(true)}


func load_dict(data: Dictionary) -> void:
	entries.clear()
	_next_id = int(data.get("next_id", 1))
	for o in data.get("entries", []):
		var entry: Dictionary = o.duplicate(true)
		for key in ["id", "created", "expires", "completes"]:
			if entry.has(key):
				entry[key] = int(entry[key])
		var cost: Dictionary = entry.get("cost", {})
		for key in cost:
			cost[key] = int(cost[key])
		entries[entry["id"]] = entry
