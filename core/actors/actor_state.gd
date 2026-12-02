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
## NEEDS AND ACTIONS (Needs, ActorSystem._act):
## character id -> fear 0..1 (people close to them were arrested; fades)
var fear: Dictionary = {}
## character id -> influence 0..100 (followers, patrons, money in the right places)
var influence: Dictionary = {}
## character id -> tick until which they lie low (their plans wait)
var lying_low: Dictionary = {}
## character id -> {action id: tick it can be used again}
var cooldowns: Dictionary = {}
## character id -> {action id: what it did for them last times (learned, -30..30)}
var experience: Dictionary = {}
## character id -> {"action": id, "score": weighted needs before acting} (to learn from next month)
var pending: Dictionary = {}
## character id -> {"needs": {...}, "motivation": float, "seen": {...}} (last month; debug view)
var last_needs: Dictionary = {}
## character id -> [strings]: what they did (debug view)
var conduct: Dictionary = {}


func is_alerted(character_id: String, now: int) -> bool:
	return int(alerted.get(character_id, -1)) > now


func is_lying_low(character_id: String, now: int) -> bool:
	return int(lying_low.get(character_id, -1)) > now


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
		"fear": fear.duplicate(), "influence": influence.duplicate(), "lying_low": lying_low.duplicate(),
		"cooldowns": cooldowns.duplicate(true), "experience": experience.duplicate(true), "pending": pending.duplicate(true),
		"last_needs": last_needs.duplicate(true), "conduct": conduct.duplicate(true),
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
	for key in ["fear", "influence"]:
		var target: Dictionary = get(key)
		target.clear()
		var src: Dictionary = data.get(key, {})
		for id in src:
			target[str(id)] = float(src[id])
	lying_low.clear()
	var ll: Dictionary = data.get("lying_low", {})
	for id in ll:
		lying_low[str(id)] = int(ll[id])
	for key in ["cooldowns", "experience", "pending", "last_needs", "conduct"]:
		var target: Dictionary = get(key)
		target.clear()
		var src: Dictionary = data.get(key, {})
		for id in src:
			target[str(id)] = src[id]
	for id in cooldowns:
		for action_id in cooldowns[id]:
			cooldowns[id][action_id] = int(cooldowns[id][action_id])
