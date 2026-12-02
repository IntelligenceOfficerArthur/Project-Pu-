class_name InvestigationSystem
extends RefCounted
## COUNTER-INTELLIGENCE CASES and THREAT FILES (GDD section 2.8).
##
## A case is opened on a suspect at home with a GOAL (data/ci_goals.json):
##   learn   map the network; an innocent person is quietly cleared
##   turn    prepare the pitch; then the approach, with better odds than a cold one
##   stop    take them as soon as possible (an arrest)
##   trial   build a case for court: slow, but a guilty verdict wins confidence and
##           a case that falls apart arrests nobody
##   bury    close the file quietly
## and an AGGRESSIVENESS from 1 to 5: faster work, but the suspect is more
## likely to notice. A guilty suspect who notices lies low, and a foreign agent
## pressed hard may flee. The goal and aggressiveness can be changed while the
## case runs; progress carries over.
##
## THREAT FILES track the service's picture of each hidden plan in three steps:
##   1 WHAT  something is going on (an indication, nobody named)
##   2 WHO   someone involved is suspected
##   3 HOW   the plan's people and how far it has gone are known
## Indications come from traces the service half-catches; a file at WHAT can
## be looked into to name someone.

signal cases_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const OPEN_COST := 2            ## money (small scale, x MONEY_SCALE)
const BASE_MAN_HOURS := 4
const MAN_HOURS_PER_AGGRESSION := 2
const WARRANT_FROM_AGGRESSION := 3   ## from this aggressiveness, opening needs a warrant (taps, searches)
const WEEKLY_PROGRESS := 8.0
const PROGRESS_PER_AGGRESSION := 6.0
const ALERT_BASE := 0.015
const FLEE_CHANCE := 0.35            ## an alerted foreign agent, pressed at 4+
const EVIDENCE_CHANCE := 0.25        ## a week's watching turns up something (guilty)
const EVIDENCE_WEIGHT := 0.25
const PREPARED_TURN_BONUS := 0.2
const TRIAL_TRUST_BONUS := 6
const TRIAL_COLLAPSE_TRUST := -1
const BURY_DAYS := 180
const LEARN_EMPLOYER_WEIGHT := 0.7
const LEARN_NETWORK_WEIGHT := 0.5
const LEARN_MEMBER_WEIGHT := 0.55
const ALERT_DAYS := 60

## Threat files.
const INDICATION_FACTOR := 0.5       ## of a trace's visibility
const WHO_THRESHOLD := 0.35
const HOW_THRESHOLD := 0.8
const LOOK_INTO_COST := {"money": 2, "man_hours": 10, "red_tape": 0}
const LOOK_INTO_DAYS := 21
const LOOK_INTO_CHANCE := 0.5
const LOOK_INTO_WEIGHT := 0.35
const LOOK_INTO_EVENT := "threat_look_into"

const PLAN_KIND := {"coup_plot": "conspiracy", "recruit_official": "foreign_agent", "undermine_director": "intrigue"}

var sim: Simulation
var data: DataRegistry
var actions: ActionSystem
## Optional (GameState): sections give cover that speeds the work.
var sections: SectionSystem = null
var opportunities: OpportunitySystem = null


func _init(p_sim: Simulation, p_data: DataRegistry, p_actions: ActionSystem) -> void:
	sim = p_sim
	data = p_data
	actions = p_actions
	sim.register_handler(LOOK_INTO_EVENT, _on_looked_into)


func _service() -> ServiceState:
	return sim.session.service


# --- Opening and steering cases ----------------------------------------------

func case_on(character_id: String) -> Dictionary:
	for c in _service().open_cases():
		if c["character_id"] == character_id and not is_holder(c):
			return c
	return {}


## Cases that only hold officers' time for another job (looking into an
## indication, questioning a prisoner); they are not worked weekly.
const HOLDER_GOALS := ["look_into", "interrogation"]


static func is_holder(case: Dictionary) -> bool:
	return str(case["goal"]) in HOLDER_GOALS


func get_case(case_id: int) -> Dictionary:
	for c in _service().cases:
		if int(c["id"]) == case_id:
			return c
	return {}


## Why a case cannot be opened on this person with this goal, or "".
func open_blocker(c: Character, goal: String) -> String:
	var world := sim.session.world
	if c == null or c.status != "active":
		return "They are out of reach."
	if c.country_id != world.home_country_id:
		return "Counter-intelligence cases are run at home."
	if c.id == world.player_character_id or c.id == world.home_country().leader_id:
		return "Not possible against them."
	if not case_on(c.id).is_empty():
		return "A case on them is already open."
	if actions != null and actions.has_order_on(c.id):
		return "An order concerning them is under way."
	if _service().double_agents.has(c.id):
		return "They are our double agent."
	if goal == "bury":
		return "There is nothing to bury."
	if not _has_grounds(c, goal):
		return "The service has no grounds for this."
	return ""


func _has_grounds(c: Character, goal: String) -> bool:
	var needed: Array = data.get_entry("ci_goals", goal).get("requires_suspicion", [])
	if needed.is_empty():
		return true
	for kind in needed:
		if sim.session.knowledge.suspicion(c.id, str(kind)) > 0.0:
			return true
	return false


func open_cost(aggression: int) -> Dictionary:
	return {
		"money": OPEN_COST * ServiceState.MONEY_SCALE,
		"man_hours": BASE_MAN_HOURS + MAN_HOURS_PER_AGGRESSION * clampi(aggression, 1, 5),
		"red_tape": 1 if aggression >= WARRANT_FROM_AGGRESSION else 0,
	}


func shortfall(cost: Dictionary) -> String:
	return actions.shortfall(cost) if actions != null else ""


## Opens a case. Returns it, or {} if not possible.
func open_case(c: Character, goal: String, aggression: int = 3) -> Dictionary:
	aggression = clampi(aggression, 1, 5)
	if open_blocker(c, goal) != "":
		return {}
	var cost := open_cost(aggression)
	if shortfall(cost) != "":
		return {}
	var service := _service()
	service.money -= int(cost["money"])
	service.red_tape -= int(cost["red_tape"])
	var case := {
		"id": service.new_case_id(), "character_id": c.id, "goal": goal, "aggression": aggression,
		"progress": 0.0, "opened": sim.session.tick, "status": "open",
		"man_hours": int(cost["man_hours"]), "alerts": 0, "log": [],
	}
	service.cases.append(case)
	_log(case, "Case opened: %s, %s." % [goal_name(goal), aggression_words(aggression)])
	_grey_check(case)
	resources_changed.emit()
	cases_changed.emit()
	return case


## Changes what the case is for. Progress carries over (the officers keep what
## they learned). Burying closes it.
func set_goal(case_id: int, goal: String) -> bool:
	var case := get_case(case_id)
	if case.is_empty() or case["status"] != "open":
		return false
	var c := sim.session.world.get_character(case["character_id"])
	if goal == "bury":
		bury(case_id)
		return true
	if not _has_grounds(c, goal):
		return false
	case["goal"] = goal
	_log(case, "New goal: %s." % goal_name(goal))
	cases_changed.emit()
	return true


func set_aggression(case_id: int, aggression: int) -> bool:
	var case := get_case(case_id)
	if case.is_empty() or case["status"] != "open":
		return false
	aggression = clampi(aggression, 1, 5)
	var extra := (aggression - int(case["aggression"])) * MAN_HOURS_PER_AGGRESSION
	if extra > 0 and opportunities != null and extra > opportunities.man_hours_free():
		return false
	case["aggression"] = aggression
	case["man_hours"] = BASE_MAN_HOURS + MAN_HOURS_PER_AGGRESSION * aggression
	_grey_check(case)
	_log(case, "Now %s." % aggression_words(aggression))
	resources_changed.emit()
	cases_changed.emit()
	return true


## Closes the case quietly. The service will not chase new leads on the person
## for half a year; what it already suspects stays in the archive.
func bury(case_id: int) -> void:
	var case := get_case(case_id)
	if case.is_empty() or case["status"] != "open":
		return
	_service().buried[case["character_id"]] = sim.session.tick + BURY_DAYS * GameSession.HOURS_PER_DAY
	_close(case, "Buried. The file is sealed.")


## Working with no regard for discretion is harassment: a grey act, once per case.
func _grey_check(case: Dictionary) -> void:
	if int(case["aggression"]) >= 5 and not case.get("grey", false):
		case["grey"] = true
		var c := sim.session.world.get_character(case["character_id"])
		PoliticsSystem.record(_service(), sim.session.tick, "hounded %s openly in case %d" % [c.display_name() if c != null else "a citizen", int(case["id"])], "grey")


func goal_name(goal: String) -> String:
	return str(data.get_entry("ci_goals", goal).get("name", goal))


static func aggression_words(a: int) -> String:
	return ["", "with great discretion", "discreetly", "firmly", "aggressively", "with no regard for discretion"][clampi(a, 1, 5)]


## How far along the case is, in words.
func progress_words(case: Dictionary) -> String:
	var needed := float(data.get_entry("ci_goals", case["goal"]).get("progress", 100))
	var f := float(case["progress"]) / maxf(needed, 1.0)
	if f < 0.25:
		return "just begun"
	if f < 0.5:
		return "under way"
	if f < 0.8:
		return "well advanced"
	return "nearly ready"


# --- Weekly work ------------------------------------------------------------

func on_day(_sim: Simulation) -> void:
	if sim.session.weekday() == 0:
		for case in _service().open_cases():
			if not is_holder(case):
				_work(case)
	_update_threat_files()


func _work(case: Dictionary) -> void:
	var c := sim.session.world.get_character(case["character_id"])
	if c == null or c.status != "active":
		_close(case, "Closed: the subject is out of reach.")
		return
	var rng := sim.session.rng
	var aggression := int(case["aggression"])
	var guilty := _involvement(c)
	var speed := 1.0
	if sections != null:
		speed += sections.ci_cover(sim.session.world.home_country_id)
	speed *= sim.session.mod("ci_speed_mult", 1.0) * Attention.factor(sim.session)
	case["progress"] = float(case["progress"]) + (WEEKLY_PROGRESS + PROGRESS_PER_AGGRESSION * aggression) * speed
	# Being watched can be noticed.
	var alert := ALERT_BASE * pow(aggression, 1.5)
	if c.has_trait("paranoid") or c.has_trait("cunning"):
		alert *= 1.5
	if rng.chance(alert):
		case["alerts"] = int(case["alerts"]) + 1
		if not guilty.is_empty():
			sim.session.actors.alerted[c.id] = sim.session.tick + ALERT_DAYS * GameSession.HOURS_PER_DAY
			case["progress"] = float(case["progress"]) * 0.5
			_log(case, "The subject has noticed the watchers and gone quiet.")
			if c.secret_employer != "" and aggression >= 4 and rng.chance(FLEE_CHANCE):
				_subject_fled(case, c)
				return
		else:
			var g := sim.session.actors.grievance
			g[c.id] = minf(float(g.get(c.id, 50.0)) + 10.0, 100.0)
			_log(case, "The subject has noticed being followed, and resents it.")
	# What a week of watching turns up.
	if not guilty.is_empty() and rng.chance(EVIDENCE_CHANCE * (0.6 + 0.2 * aggression)):
		var report := _case_report(case, c, "Surveillance notes: " + c.display_name(), "")
		report["body"] = "The watchers on %s recorded meetings and movements that fit the suspicion." % c.display_name()
		sim.session.knowledge.add_suspicion(c.id, str(guilty["kind"]), EVIDENCE_WEIGHT, report["id"], c.secret_employer)
		report_received.emit(report)
	var needed := float(data.get_entry("ci_goals", case["goal"]).get("progress", 100))
	if float(case["progress"]) >= needed:
		_conclude(case, c, guilty)
	cases_changed.emit()


func _subject_fled(case: Dictionary, c: Character) -> void:
	var country := sim.session.world.get_country(c.secret_employer)
	var report := _case_report(case, c, "Case %d: the subject has fled" % int(case["id"]), "FLED")
	report["body"] = "%s realised the service was closing in and slipped across the border to %s. The network is broken, but the government asks how a traitor got away." % [c.display_name(), country.name if country != null else "abroad"]
	c.status = "fled"
	sim.session.actors.alerted.erase(c.id)
	if actions != null:
		actions.actors._replace_commander(c)
	_change_trust(-3)
	_close(case, "The subject fled abroad.")
	report_received.emit(report)


## The case has reached its goal. Outcomes follow the truth.
func _conclude(case: Dictionary, c: Character, guilty: Dictionary) -> void:
	match str(case["goal"]):
		"learn":
			_conclude_learn(case, c, guilty)
		"turn":
			_close(case, "Pitch prepared; approach made.")
			actions.resolve_turn(c, PREPARED_TURN_BONUS)
		"stop":
			_close(case, "Arrest made.")
			actions.resolve_arrest(c)
		"trial":
			_conclude_trial(case, c, guilty)


func _conclude_learn(case: Dictionary, c: Character, guilty: Dictionary) -> void:
	var knowledge := sim.session.knowledge
	var report := _case_report(case, c, "Case %d: what the watchers learned" % int(case["id"]), "")
	if guilty.is_empty():
		knowledge.clear_suspicions(c.id)
		report["stamp"] = "CLEARED"
		report["body"] = "Weeks of quiet watching found nothing against %s. The suspicions have been set aside." % c.display_name()
		_close(case, "Concluded: nothing found; the subject is cleared.")
		report_received.emit(report)
		return
	var lines: Array[String] = []
	var plan: Dictionary = guilty.get("plan", {})
	if c.secret_employer != "":
		var country := sim.session.world.get_country(c.secret_employer)
		knowledge.add_suspicion(c.id, "foreign_agent", LEARN_EMPLOYER_WEIGHT, report["id"], c.secret_employer)
		lines.append("%s meets officers of the %s service, who pay for what they bring." % [c.display_name(), country.adjective])
		for other in sim.session.world.characters_in(sim.session.world.home_country_id):
			if other.id != c.id and other.status == "active" and other.secret_employer == c.secret_employer \
					and knowledge.suspicion(other.id, "foreign_agent") < 0.5:
				knowledge.add_suspicion(other.id, "foreign_agent", LEARN_NETWORK_WEIGHT, report["id"], c.secret_employer)
				lines.append("The same handlers also meet %s." % other.display_name())
				break
		for r in knowledge.reports:
			if r.get("planted", false) and not r.get("discredited", false) and str(r.get("planted_by", "")) == c.secret_employer:
				knowledge.discredit(int(r["id"]))
				lines.append("Report IR-%04d came from the same handlers: it was planted, and is struck from the files." % int(r["id"]))
				break
	if not plan.is_empty() and plan["type"] in ["coup_plot", "undermine_director"]:
		var kind: String = PLAN_KIND[plan["type"]]
		var named: Array[String] = []
		for id in [plan["owner_id"]] + Array(plan["members"]):
			var person := sim.session.world.get_character(str(id))
			if person != null and person.status == "active":
				knowledge.add_suspicion(person.id, kind, LEARN_MEMBER_WEIGHT if person.id != c.id else LEARN_EMPLOYER_WEIGHT, report["id"])
				named.append(person.display_name())
		var step: Dictionary = data.get_entry("actor_plans", plan["type"]).get("steps", [])[int(plan["step"])]
		lines.append("Those involved: %s." % ", ".join(named))
		lines.append("How far it has gone: %s." % str(step.get("name", "")).to_lower())
		_raise_file(plan, 3)
	report["stamp"] = "CONFIRMED"
	report["body"] = "\n".join(lines)
	_close(case, "Concluded: the network is mapped.")
	report_received.emit(report)


func _conclude_trial(case: Dictionary, c: Character, guilty: Dictionary) -> void:
	if guilty.is_empty() or str(guilty["kind"]) == "intrigue":
		var report := _case_report(case, c, "Case %d: no case to answer" % int(case["id"]), "CASE COLLAPSED")
		sim.session.knowledge.clear_suspicions(c.id)
		_change_trust(TRIAL_COLLAPSE_TRUST)
		report["body"] = "The prosecutor read the file on %s and found no case that would stand up in court. Nobody was arrested; the suspicions are set aside." % c.display_name()
		_close(case, "Concluded: the case fell apart before it reached a court.")
		report_received.emit(report)
		return
	_close(case, "Concluded: the case went to trial.")
	var report := actions.resolve_arrest(c)
	_change_trust(TRIAL_TRUST_BONUS)
	report["body"] = str(report.get("body", "")) + "\nThe trial was public and the evidence overwhelming. Nobody calls it persecution."


## What the person is really part of: {"kind": suspicion id, "plan": plan} or {}.
func _involvement(c: Character) -> Dictionary:
	var plan := sim.session.actors.plan_involving(c.id)
	if c.secret_employer != "":
		return {"kind": "foreign_agent", "plan": plan}
	if plan.is_empty() or not PLAN_KIND.has(plan["type"]):
		return {}
	if plan["type"] == "recruit_official":
		return {}   # targeted, but not (yet) recruited
	return {"kind": PLAN_KIND[plan["type"]], "plan": plan}


# --- Threat files: what / who / how ------------------------------------------

## A trace the service half-catches becomes an indication: it knows WHAT, not WHO.
func on_trace(trace: Dictionary) -> void:
	var plan: Dictionary = sim.session.actors.plans.get(int(trace["plan_id"]), {})
	if plan.is_empty() or not PLAN_KIND.has(plan["type"]) or plan["type"] == "undermine_director":
		return
	if _service().threat_files.has(str(plan["id"])):
		return
	var visibility := float(data.get_entry("traces", str(trace["kind"])).get("visibility", 0.0))
	var chance := visibility * INDICATION_FACTOR * sim.session.mod("notice_mult", 1.0)
	if sections != null:
		chance *= 1.0 + sections.ci_cover(sim.session.world.home_country_id)
	if sim.session.rng.chance(chance):
		_raise_file(plan, 1)


func _raise_file(plan: Dictionary, level: int) -> void:
	var key := str(plan["id"])
	var files := _service().threat_files
	var f: Dictionary = files.get(key, {})
	if not f.is_empty() and int(f["level"]) >= level:
		return
	var new_file := f.is_empty()
	if new_file:
		f = {"plan_id": int(plan["id"]), "type": plan["type"], "level": 0, "opened": sim.session.tick,
				"updated": sim.session.tick, "status": "open", "circle": _circle(plan)}
		files[key] = f
	f["level"] = level
	f["updated"] = sim.session.tick
	var report := sim.session.knowledge.add_report(sim.session.tick, "", threat_title(f), threat_text(f),
			{"kind": "order", "stamp": ["", "INDICATION", "IDENTIFIED", "MAPPED"][level]})
	report_received.emit(report)
	cases_changed.emit()


## Where the plan lives, in words: "in the army", "in the ministries"...
func _circle(plan: Dictionary) -> String:
	var who := sim.session.world.get_character(plan["target_id"] if plan["type"] == "recruit_official" else plan["owner_id"])
	if who == null:
		return "in the capital"
	if who.role in ["general", "military_intelligence_chief"] or who.in_faction("army_officers"):
		return "in the army"
	if who.role == "minister":
		return "in the ministries"
	if who.role == "police_chief":
		return "in the police"
	if who.role in ["intelligence_officer", "section_chief"]:
		return "in our own service"
	return "in the capital"


## Keeps the files in step with what the service knows and what has happened.
func _update_threat_files() -> void:
	var knowledge := sim.session.knowledge
	for key in _service().threat_files:
		var f: Dictionary = _service().threat_files[key]
		if f["status"] != "open":
			continue
		var plan: Dictionary = sim.session.actors.plans.get(int(f["plan_id"]), {})
		if plan.is_empty() or plan["status"] != "active":
			f["status"] = "closed"
			f["outcome"] = str(plan.get("status", "ended"))
			f["updated"] = sim.session.tick
			cases_changed.emit()
			continue
		var kind: String = PLAN_KIND[plan["type"]]
		var best := 0.0
		for id in _involved(plan):
			best = maxf(best, knowledge.suspicion(id, kind))
		if best >= HOW_THRESHOLD:
			_raise_file(plan, 3)
		elif best >= WHO_THRESHOLD:
			_raise_file(plan, 2)


func _involved(plan: Dictionary) -> Array:
	if plan["type"] == "recruit_official":
		return [plan["target_id"]]
	return [plan["owner_id"]] + Array(plan["members"])


func threat_title(f: Dictionary) -> String:
	var what := "A conspiracy" if f["type"] == "coup_plot" else "A foreign source"
	return "%s %s" % [what, f.get("circle", "")]


## The file in words, as far as the service knows.
func threat_text(f: Dictionary) -> String:
	var plan: Dictionary = sim.session.actors.plans.get(int(f["plan_id"]), {})
	var lines: Array[String] = []
	if f["type"] == "coup_plot":
		lines.append("Indications that some %s are conspiring against the government." % _circle_people(str(f.get("circle", ""))))
	else:
		lines.append("Indications that a foreign service is running, or cultivating, a source %s." % f.get("circle", ""))
	if f["status"] != "open":
		lines.append("The file is closed (%s)." % _outcome_words(str(f.get("outcome", ""))))
		return "\n".join(lines)
	match int(f["level"]):
		1:
			lines.append("WHAT: something is going on. WHO: not known. HOW: not known.")
		2:
			var names := _suspects(plan)
			lines.append("WHO: the service suspects %s. HOW: not yet known." % (", ".join(names) if not names.is_empty() else "someone"))
		3:
			var names := _suspects(plan)
			var step: Dictionary = data.get_entry("actor_plans", plan["type"]).get("steps", [])[int(plan["step"])]
			lines.append("WHO: %s." % ", ".join(names))
			lines.append("HOW: %s." % str(step.get("name", "")).to_lower())
	return "\n".join(lines)


func _circle_people(circle: String) -> String:
	match circle:
		"in the army":
			return "officers"
		"in the ministries":
			return "officials"
		"in the police":
			return "police officers"
		"in our own service":
			return "of our own officers"
	return "people of standing"


func _outcome_words(outcome: String) -> String:
	match outcome:
		"stopped":
			return "stopped"
		"exposed":
			return "exposed by others"
		"succeeded":
			return "it succeeded"
		"failed":
			return "it failed"
	return "it came to nothing"


func _suspects(plan: Dictionary) -> Array[String]:
	var names: Array[String] = []
	if plan.is_empty():
		return names
	var kind: String = PLAN_KIND[plan["type"]]
	for id in _involved(plan):
		var c := sim.session.world.get_character(str(id))
		if c != null and sim.session.knowledge.suspicion(c.id, kind) >= WHO_THRESHOLD:
			names.append(c.display_name())
	return names


func open_threat_files() -> Array:
	return _service().threat_files.values().filter(func(f: Dictionary) -> bool: return f["status"] == "open")


func look_into_cost() -> Dictionary:
	var cost := LOOK_INTO_COST.duplicate()
	cost["money"] = int(cost["money"]) * ServiceState.MONEY_SCALE
	return cost


func look_into_blocker(f: Dictionary) -> String:
	if f.is_empty() or f["status"] != "open":
		return "The file is closed."
	if int(f["level"]) >= 2:
		return "Someone is already identified: open a case on them."
	if f.get("busy", false):
		return "Already being looked into."
	return shortfall(look_into_cost())


## Officers go over everything behind an indication, hoping to name someone.
func look_into(plan_id: int) -> bool:
	var f: Dictionary = _service().threat_files.get(str(plan_id), {})
	if look_into_blocker(f) != "":
		return false
	var cost := look_into_cost()
	_service().money -= int(cost["money"])
	f["busy"] = true
	# The man-hours are held as a short case without a subject.
	var holder := {"id": _service().new_case_id(), "character_id": "", "goal": "look_into", "aggression": 1,
			"progress": 0.0, "opened": sim.session.tick, "status": "open", "man_hours": int(cost["man_hours"]),
			"alerts": 0, "log": [], "plan_id": plan_id}
	_service().cases.append(holder)
	sim.schedule_in(LOOK_INTO_DAYS * GameSession.HOURS_PER_DAY, LOOK_INTO_EVENT, {"plan_id": plan_id, "case_id": holder["id"]})
	resources_changed.emit()
	cases_changed.emit()
	return true


func _on_looked_into(event: Dictionary) -> void:
	var plan_id := int(event["data"]["plan_id"])
	var holder := get_case(int(event["data"]["case_id"]))
	if not holder.is_empty():
		holder["status"] = "closed"
	var f: Dictionary = _service().threat_files.get(str(plan_id), {})
	if f.is_empty():
		return
	f.erase("busy")
	var plan: Dictionary = sim.session.actors.plans.get(plan_id, {})
	var report := sim.session.knowledge.add_report(sim.session.tick, "", "Indication looked into: " + threat_title(f), "", {"kind": "order", "stamp": ""})
	var chance := LOOK_INTO_CHANCE * (1.0 + (sections.ci_cover(sim.session.world.home_country_id) if sections != null else 0.0))
	if not plan.is_empty() and plan["status"] == "active" and sim.session.rng.chance(chance):
		var people := _involved(plan).filter(func(id: Variant) -> bool:
			var c := sim.session.world.get_character(str(id))
			return c != null and c.status == "active")
		var who := sim.session.world.get_character(str(sim.session.rng.pick(people)))
		sim.session.knowledge.add_suspicion(who.id, PLAN_KIND[plan["type"]], LOOK_INTO_WEIGHT, report["id"], str(plan.get("sponsor_id", "")))
		report["character_id"] = who.id
		report["body"] = "Going back over the indication, the officers keep coming back to one name: %s." % who.display_name()
		_raise_file(plan, 2)
	else:
		report["body"] = "The officers went over everything behind the indication. Nobody can be named yet."
	report_received.emit(report)
	resources_changed.emit()
	cases_changed.emit()


# --- Helpers -----------------------------------------------------------------

func _close(case: Dictionary, text: String) -> void:
	case["status"] = "closed"
	_log(case, text)
	resources_changed.emit()
	cases_changed.emit()


func _log(case: Dictionary, text: String) -> void:
	case["log"].append({"tick": sim.session.tick, "text": text})


func _case_report(case: Dictionary, c: Character, title: String, stamp: String) -> Dictionary:
	return sim.session.knowledge.add_report(sim.session.tick, c.id, title, "", {"kind": "order", "stamp": stamp, "case_id": int(case["id"])})


func _change_trust(amount: int) -> void:
	sim.session.service.trust = clampi(sim.session.service.trust + amount, 0, 100)
