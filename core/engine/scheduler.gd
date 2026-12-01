class_name Scheduler
extends RefCounted
## A saveable queue of future events, ordered by tick.
##
## Events are plain data ({id, tick, type, data}) so they can be saved. Systems
## react to them through handlers registered on the Simulation. Events due on
## the same tick fire in the order they were scheduled.
## Note: after loading a save, numbers inside "data" come back as floats (JSON);
## handlers should convert with int() where they need integers.

var _entries: Array[Dictionary] = []
var _next_id: int = 1


## Schedules an event at an absolute tick. Returns its id (for cancel()).
func schedule(tick: int, type: String, data: Dictionary = {}) -> int:
	var entry := {"id": _next_id, "tick": tick, "type": type, "data": data}
	_next_id += 1
	_entries.insert(_entries.bsearch_custom(entry, _is_before), entry)
	return entry["id"]


## Removes and returns every event due at or before the given tick, in order.
func pop_due(current_tick: int) -> Array[Dictionary]:
	var due: Array[Dictionary] = []
	while not _entries.is_empty() and int(_entries[0]["tick"]) <= current_tick:
		due.append(_entries.pop_front())
	return due


func cancel(id: int) -> bool:
	for i in _entries.size():
		if int(_entries[i]["id"]) == id:
			_entries.remove_at(i)
			return true
	return false


func size() -> int:
	return _entries.size()


## Tick of the next event, or -1 if the queue is empty.
func next_tick() -> int:
	return -1 if _entries.is_empty() else int(_entries[0]["tick"])


func to_dict() -> Dictionary:
	return {"next_id": _next_id, "entries": _entries.duplicate(true)}


func load_dict(data: Dictionary) -> void:
	_next_id = int(data.get("next_id", 1))
	_entries.clear()
	for e in data.get("entries", []):
		_entries.append({
			"id": int(e["id"]),
			"tick": int(e["tick"]),
			"type": str(e["type"]),
			"data": e.get("data", {}),
		})


func _is_before(a: Dictionary, b: Dictionary) -> bool:
	if int(a["tick"]) != int(b["tick"]):
		return int(a["tick"]) < int(b["tick"])
	return int(a["id"]) < int(b["id"])
