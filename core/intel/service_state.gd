class_name ServiceState
extends RefCounted
## The player's service: its currencies, the government's trust, the current
## agenda and past reviews. Saved with the session. See GDD section 2.4.
##
## Currencies:
## - money: funds for sources, bribes and equipment (in thousands);
## - man-hours: officers' time per week. Not stored: the capacity comes from the
##   size of the Intelligence Officers group, and running leads tie it up;
## - red tape (WARRANTS): the government's signatures for intrusive work at home,
##   granted each month (OpportunitySystem.warrant_quota); unused ones lapse.
## Trust is not spent: it decides the next budget and whether you keep the job.

## Money is counted in thousands and shown in millions (0.50M = 500).
## Costs and incomes in data/ are written on the old small scale and multiplied
## by MONEY_SCALE when used.
const MONEY_SCALE := 6
const START_MONEY := 500
const START_RED_TAPE := 3
const START_TRUST := 50
## Weekly man-hours each officer can give to field work.
const HOURS_PER_OFFICER := 6

var money: int = START_MONEY
var red_tape: int = START_RED_TAPE
var trust: int = START_TRUST
## Dark money (thousands): from extortion, front companies, a patron's
## envelopes. It pays bribes and silence, never salaries; laundering moves it
## into the official funds at a loss and a risk.
var illicit: int = 0
## The current agenda (see AgendaSystem):
## {"started": tick, "review": tick, "priorities": [ids], "objectives": [ ... ]}
var agenda: Dictionary = {}
## Past reviews, oldest first.
var reviews: Array[Dictionary] = []
## Why the run ended early ("" while the Director is in office).
var end_reason: String = ""
## Orders the Director has given that are under way (see ActionSystem):
## {id, action, target_id (character or report id as string), started, completes, cost}
var orders: Array[Dictionary] = []
var _next_order_id: int = 1
## Turned foreign agents now working for us: character id -> {employer, since}
var double_agents: Dictionary = {}
## Counter-intelligence cases (InvestigationSystem):
## {id, character_id, goal, aggression 1-5, progress, opened, status: "open"/"closed",
##  man_hours, alerts, log: [{tick, text}]}
var cases: Array[Dictionary] = []
var _next_case_id: int = 1
## Threat files on hidden plans, as far as the service has uncovered them:
## plan id (string) -> {level: 1 what / 2 who / 3 how, opened, updated, status, named: [ids]}
var threat_files: Dictionary = {}
## Character id -> tick until which the service ignores new leads on them (a buried case).
var buried: Dictionary = {}
## Human sources abroad (SourceSystem):
## {id, character_id, country_id, rank: contact/source/agent, motive, since, progress,
##  loyalty, exposure, status: active/exfiltrated/dropped/burned/lost/quit,
##  dangle (hidden), dangle_by (hidden), dangle_known, confirmed, refuted, man_hours, months, log}
var sources: Array[Dictionary] = []
var _next_source_id: int = 1
## How much the government feels it needs the service, 0-100 (PoliticsSystem).
var need: float = 40.0
## The Director's one personal contact: {character_id, progress, established, since} or {}.
var personal_contact: Dictionary = {}
## Things done without legal authority: [{tick, what, severity: illegal/grey, out}]
var skeletons: Array[Dictionary] = []
## Country id -> tick before which we cannot send that service another signal.
var signal_cooldowns: Dictionary = {}
## Country id -> {kind: warning/olive, tick}: their last message to us.
var signals_in: Dictionary = {}
## Ids of the deputy's introductory memos already sent (OnboardingSystem).
var memos_sent: Array = []
## Foreign agents we hold (CaptiveSystem): {character_id, employer, since, rounds, status, busy}.
var captives: Array[Dictionary] = []
## Our people held abroad: {character_id, country_id, since, what, status}.
var held_abroad: Array[Dictionary] = []
## Operations (OperationSystem): {id, type, target_id, country_id, phase, ...}.
var operations: Array[Dictionary] = []
var _next_operation_id: int = 1
## Bugged embassies at home: country id -> tick the listening post goes quiet.
var listening_posts: Dictionary = {}
## Evidence of people's secrets: character id -> [{kind, level, tick, true, what}].
## level: "allegation" (word of mouth) or "document" (photographs, recordings).
var evidence: Dictionary = {}
## The great powers on the escalation ladder (EscalationSystem): country id ->
## {real, shown, estimate, taboo, found, asked}.
var escalation: Dictionary = {}
## The government's pending request for an assessment, or {}.
var assessment: Dictionary = {}
## Hold over people (HoldSystem): character id -> {retainer, pressure, nudged, burned_until}
var holds: Dictionary = {}
## National aims (AimsSystem): country id -> [aim ids]; and the last checks.
var aims: Dictionary = {}
var aim_results: Dictionary = {}


func new_case_id() -> int:
	_next_case_id += 1
	return _next_case_id - 1


func open_cases() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for c in cases:
		if c["status"] == "open":
			result.append(c)
	return result


## Man-hours a week tied up by open counter-intelligence cases and by
## handling sources.
func field_man_hours() -> int:
	var total := 0
	for c in open_cases():
		total += int(c.get("man_hours", 0))
	for s in active_sources():
		total += int(s.get("man_hours", 0))
	for o in active_operations():
		total += int(o.get("man_hours", 0))
	return total


func new_operation_id() -> int:
	_next_operation_id += 1
	return _next_operation_id - 1


func active_operations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for o in operations:
		if o["status"] == "active":
			result.append(o)
	return result


func new_source_id() -> int:
	_next_source_id += 1
	return _next_source_id - 1


func active_sources() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for s in sources:
		if s["status"] == "active":
			result.append(s)
	return result


func new_order_id() -> int:
	_next_order_id += 1
	return _next_order_id - 1


## Weekly man-hours: the home Intelligence Officers group, commander included,
## plus any bonus (Internal Security, the chief's background).
static func man_hours_capacity(world: World, bonus: int = 0) -> int:
	for g: Group in world.groups_in(world.home_country_id):
		if g.type_id == "intelligence_officers":
			return maxi(g.size() * HOURS_PER_OFFICER + bonus, 6)
	return 0


## Covert spending (bribes, silence): dark money first, then official funds.
func can_pay_covert(amount: int) -> bool:
	return illicit + money >= amount


func pay_covert(amount: int) -> bool:
	if not can_pay_covert(amount):
		return false
	var from_dark := mini(illicit, amount)
	illicit -= from_dark
	money -= amount - from_dark
	return true


func to_dict() -> Dictionary:
	return {
		"money": money, "red_tape": red_tape, "trust": trust, "illicit": illicit,
		"agenda": agenda.duplicate(true), "reviews": reviews.duplicate(true),
		"end_reason": end_reason,
		"orders": orders.duplicate(true), "next_order_id": _next_order_id,
		"double_agents": double_agents.duplicate(true),
		"cases": cases.duplicate(true), "next_case_id": _next_case_id,
		"threat_files": threat_files.duplicate(true), "buried": buried.duplicate(),
		"sources": sources.duplicate(true), "next_source_id": _next_source_id,
		"need": need, "personal_contact": personal_contact.duplicate(true), "skeletons": skeletons.duplicate(true),
		"signal_cooldowns": signal_cooldowns.duplicate(), "signals_in": signals_in.duplicate(true),
		"memos_sent": memos_sent.duplicate(),
		"captives": captives.duplicate(true), "held_abroad": held_abroad.duplicate(true),
		"operations": operations.duplicate(true), "next_operation_id": _next_operation_id,
		"listening_posts": listening_posts.duplicate(), "evidence": evidence.duplicate(true),
		"escalation": escalation.duplicate(true), "assessment": assessment.duplicate(true),
		"holds": holds.duplicate(true), "aims": aims.duplicate(true), "aim_results": aim_results.duplicate(true),
	}


func load_dict(data: Dictionary) -> void:
	money = int(data.get("money", START_MONEY))
	red_tape = int(data.get("red_tape", START_RED_TAPE))
	trust = int(data.get("trust", START_TRUST))
	illicit = int(data.get("illicit", 0))
	agenda = _ints(data.get("agenda", {}), ["started", "review", "review_event"])
	var objectives: Array = []
	for o in agenda.get("objectives", []):
		objectives.append(_ints(o, ["id", "count"]))
	if agenda.has("objectives"):
		agenda["objectives"] = objectives
	reviews.clear()
	for r in data.get("reviews", []):
		reviews.append(_ints(r, ["tick", "met", "missed", "trust_change", "trust", "money", "red_tape"]))
	end_reason = str(data.get("end_reason", ""))
	orders.clear()
	for o in data.get("orders", []):
		var order := _ints(o, ["id", "started", "completes"])
		var cost: Dictionary = order.get("cost", {})
		for key in cost:
			cost[key] = int(cost[key])
		orders.append(order)
	_next_order_id = int(data.get("next_order_id", 1))
	double_agents.clear()
	var d: Dictionary = data.get("double_agents", {})
	for key in d:
		double_agents[str(key)] = {"employer": str(d[key]["employer"]), "since": int(d[key]["since"])}
	cases.clear()
	for c in data.get("cases", []):
		var entry := _ints(c, ["id", "aggression", "opened", "man_hours", "alerts"])
		var log: Array = []
		for line in entry.get("log", []):
			log.append(_ints(line, ["tick"]))
		entry["log"] = log
		cases.append(entry)
	_next_case_id = int(data.get("next_case_id", 1))
	threat_files.clear()
	var tf: Dictionary = data.get("threat_files", {})
	for key in tf:
		threat_files[str(key)] = _ints(tf[key], ["level", "opened", "updated", "plan_id"])
	sources.clear()
	for src in data.get("sources", []):
		var entry := _ints(src, ["id", "since", "confirmed", "refuted", "man_hours", "months"])
		var log: Array = []
		for line in entry.get("log", []):
			log.append(_ints(line, ["tick"]))
		entry["log"] = log
		sources.append(entry)
	_next_source_id = int(data.get("next_source_id", 1))
	need = float(data.get("need", 40.0))
	personal_contact = data.get("personal_contact", {}).duplicate(true)
	skeletons.clear()
	for sk in data.get("skeletons", []):
		skeletons.append(_ints(sk, ["tick"]))
	signal_cooldowns.clear()
	var sc: Dictionary = data.get("signal_cooldowns", {})
	for key in sc:
		signal_cooldowns[str(key)] = int(sc[key])
	signals_in.clear()
	var si: Dictionary = data.get("signals_in", {})
	for key in si:
		signals_in[str(key)] = _ints(si[key], ["tick"])
	memos_sent = Array(data.get("memos_sent", [])).map(func(x: Variant) -> String: return str(x))
	captives.clear()
	for c in data.get("captives", []):
		captives.append(_ints(c, ["since", "rounds"]))
	held_abroad.clear()
	for c in data.get("held_abroad", []):
		held_abroad.append(_ints(c, ["since"]))
	operations.clear()
	for o in data.get("operations", []):
		var op := _ints(o, ["id", "started", "bribes"])
		var log: Array = []
		for line in op.get("log", []):
			log.append(_ints(line, ["tick"]))
		op["log"] = log
		operations.append(op)
	_next_operation_id = int(data.get("next_operation_id", 1))
	listening_posts.clear()
	var lp: Dictionary = data.get("listening_posts", {})
	for key in lp:
		listening_posts[str(key)] = int(lp[key])
	evidence.clear()
	var ev: Dictionary = data.get("evidence", {})
	for key in ev:
		var items: Array = []
		for item in ev[key]:
			items.append(_ints(item, ["tick"]))
		evidence[str(key)] = items
	escalation.clear()
	var es: Dictionary = data.get("escalation", {})
	for key in es:
		escalation[str(key)] = _ints(es[key], ["real", "shown", "taboo", "found", "asked", "bluff"])
	assessment = _ints(data.get("assessment", {}), ["shown", "real", "report_id", "deadline"])
	holds.clear()
	var h: Dictionary = data.get("holds", {})
	for key in h:
		holds[str(key)] = _ints(h[key], ["nudged", "burned_until"])
	aims = (data.get("aims", {}) as Dictionary).duplicate(true)
	aim_results = (data.get("aim_results", {}) as Dictionary).duplicate(true)
	buried.clear()
	var b: Dictionary = data.get("buried", {})
	for key in b:
		buried[str(key)] = int(b[key])


## JSON turns integers into floats; convert the given keys back.
static func _ints(d: Dictionary, keys: Array) -> Dictionary:
	var result := d.duplicate(true)
	for key in keys:
		if result.has(key):
			result[key] = int(result[key])
	return result
