class_name ActorState
extends RefCounted
## The hidden state of the world's actors. The player never sees it directly
## (only its traces); the debug views can reveal it. Saved with the session.

## character id -> grievance 0..100
var grievance: Dictionary = {}
## plan id -> plan:
## {id, type, owner_id, target_id, sponsor_id, members: [ids], step, step_due,
##  status: "active" | "succeeded" | "failed" | "exposed" | "aborted" | "ended",
##  started, log: [strings]}
var plans: Dictionary = {}
## Traces actors leave (turned into leads in milestone C):
## {tick, plan_id, character_id, kind}
var traces: Array[Dictionary] = []
var _next_plan_id: int = 1
## character id -> tick until which they know they are watched and lie low.
var alerted: Dictionary = {}
## country id -> tick until which that country's service retaliates (plants more).
var retaliation: Dictionary = {}


func is_alerted(character_id: String, now: int) -> bool:
	return int(alerted.get(character_id, -1)) > now


func new_plan_id() -> int:
	_next_plan_id += 1
	return _next_plan_id - 1


func active_plans(type: String = "") -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for p: Dictionary in plans.values():
		if p["status"] == "active" and (type == "" or p["type"] == type):
			result.append(p)
	return result


## The active plan a character owns, joins or is targeted by, or {}.
func plan_involving(character_id: String) -> Dictionary:
	for p in active_plans():
		if p["owner_id"] == character_id or p["target_id"] == character_id or p["members"].has(character_id):
			return p
	return {}


func to_dict() -> Dictionary:
	return {
		"grievance": grievance.duplicate(), "plans": plans.values().duplicate(true),
		"traces": traces.duplicate(true), "next_plan_id": _next_plan_id, "alerted": alerted.duplicate(), "retaliation": retaliation.duplicate(),
	}


func load_dict(data: Dictionary) -> void:
	grievance.clear()
	var g: Dictionary = data.get("grievance", {})
	for key in g:
		grievance[str(key)] = float(g[key])
	plans.clear()
	for p in data.get("plans", []):
		var plan: Dictionary = p.duplicate(true)
		for key in ["id", "step", "step_due", "started"]:
			plan[key] = int(plan.get(key, 0))
		var members: Array = []
		for m in plan.get("members", []):
			members.append(str(m))
		plan["members"] = members
		plans[plan["id"]] = plan
	traces.clear()
	for t in data.get("traces", []):
		traces.append({"tick": int(t["tick"]), "plan_id": int(t["plan_id"]),
				"character_id": str(t["character_id"]), "kind": str(t["kind"])})
	_next_plan_id = int(data.get("next_plan_id", 1))
	alerted.clear()
	var a: Dictionary = data.get("alerted", {})
	for key in a:
		alerted[str(key)] = int(a[key])
	retaliation.clear()
	var rt: Dictionary = data.get("retaliation", {})
	for key in rt:
		retaliation[str(key)] = int(rt[key])
