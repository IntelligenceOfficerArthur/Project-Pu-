class_name StoryState
extends RefCounted
## Saved state of world events and case files (threads). See EventSystem and
## ThreadSystem.
##
## A case file (thread):
##   {id, type, title, opened (tick), status: "open"/"closed",
##    roles: {name: character or country id, or a text such as a province name},
##    facts: {name: bool or text}   (hidden truth, never shown to the player),
##    stage: stage id ("" = none: a file that only collects leads and reports),
##    decide_by: tick (the default choice is taken then), busy_until: tick (a choice is under way),
##    choice: id of the choice under way, notes: [{tick, text}], last_activity: tick}

var threads: Dictionary = {}          ## id -> thread
var next_thread_id: int = 1
## Event id -> tick before which it cannot happen again.
var cooldowns: Dictionary = {}
## Events scheduled to happen again: [{id, tick, chance}]
var repeats: Array[Dictionary] = []
## Until this tick the great powers are in a crisis (hostile services busier).
var tension_until: int = 0


func open_threads() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for t: Dictionary in threads.values():
		if t["status"] == "open":
			result.append(t)
	return result


func get_thread(id: int) -> Dictionary:
	return threads.get(id, {})


func to_dict() -> Dictionary:
	return {
		"threads": threads.values().duplicate(true), "next_thread_id": next_thread_id,
		"cooldowns": cooldowns.duplicate(), "repeats": repeats.duplicate(true), "tension_until": tension_until,
	}


func load_dict(d: Dictionary) -> void:
	threads.clear()
	for t in d.get("threads", []):
		var thread: Dictionary = t.duplicate(true)
		for key in ["id", "opened", "decide_by", "busy_until", "last_activity"]:
			thread[key] = int(thread.get(key, 0))
		for note in thread.get("notes", []):
			note["tick"] = int(note["tick"])
		threads[int(thread["id"])] = thread
	next_thread_id = int(d.get("next_thread_id", 1))
	cooldowns.clear()
	var cd: Dictionary = d.get("cooldowns", {})
	for key in cd:
		cooldowns[str(key)] = int(cd[key])
	repeats.clear()
	for r in d.get("repeats", []):
		repeats.append({"id": str(r["id"]), "tick": int(r["tick"]), "chance": float(r.get("chance", 1.0))})
	tension_until = int(d.get("tension_until", 0))
