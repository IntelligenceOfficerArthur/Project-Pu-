class_name OperationSystem
extends RefCounted
## SIMULATED OPERATIONS (GDD section 24).
##
## An operation is not a dice roll: it runs day by day through phases
##   prepare -> approach -> action -> withdraw
## While it runs, our team's READINESS grows (preparation, a good team, a
## section that knows the ground), and so does the defender's DETECTION (their
## security service, our pace). At the end of the approach, the action and the
## withdrawal there is a RISK POINT: failure = detection x weight - readiness.
## When it fails, how much the defender saw decides what they do:
##   little  -> the team breaks off: aborted
##   more    -> they let it run and FOLLOW: it "succeeds", but what we get is
##              theirs to choose (false papers, a microphone fed lies)
##   a lot   -> AMBUSH: one of ours is taken, a fight with their service
## The Director sets the pace (fast is seen more, lying low is slow), can bribe a
## guard before a risk point, and can call it off.
## Types (data/operations.json): a black-bag job (papers, secrets, leverage);
## bugging a foreign embassy at home (a listening post naming their agents); a
## snatch abroad (a captive).

signal operations_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const PHASES := ["prepare", "approach", "action", "withdraw"]
const RISK_WEIGHT := {"approach": 0.5, "action": 0.8, "withdraw": 0.4}
const HOME_WITHDRAW_WEIGHT := 0.15
const PACES := ["fast", "normal", "low"]
const PACE_SPEED := {"fast": 1.5, "normal": 1.0, "low": 0.6}
const PACE_DETECTION := {"fast": 1.6, "normal": 1.0, "low": 0.5}
const READINESS_PER_DAY := 5.0       ## x team skill, while preparing
const DETECTION_PER_DAY := 3.0       ## x host security / 100
const HOME_SECURITY := 25.0          ## the police and the target's own guards
const ABORT_BELOW := 35.0
const AMBUSH_ABOVE := 65.0
const BRIBE_COST := 15
const BRIBE_EFFECT := 0.12
const BRIBE_BETRAYAL := 0.15
const BRIBE_BETRAYAL_DETECTION := 20.0
const BREADCRUMBS_ABOVE := 40.0
const TRUST_AMBUSH := -3
const TRUST_AMBUSH_HOME := -4
const TRUST_SNATCH := 3
const POST_DAYS := 180
const POST_NAME_CHANCE := 0.5
const DOC_WEIGHT := 0.6
const FORGED_WEIGHT := 0.5

var sim: Simulation
var data: DataRegistry
var stations: StationSystem = null
var sections: SectionSystem = null
var opportunities: OpportunitySystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func _service() -> ServiceState:
	return sim.session.service


func type_of(op: Dictionary) -> Dictionary:
	return data.get_entry("operations", str(op["type"]))


func type_name(type_id: String) -> String:
	return str(data.get_entry("operations", type_id).get("name", type_id))


func get_operation(id: int) -> Dictionary:
	for o in _service().operations:
		if int(o["id"]) == id:
			return o
	return {}


func operation_on(target_id: String) -> Dictionary:
	for o in _service().active_operations():
		if o["target_id"] == target_id:
			return o
	return {}


# --- Where it happens, who does it ------------------------------------------------

## Where an operation of this type against this target would take place, or "".
func where(type_id: String, target_id: String) -> String:
	var world := sim.session.world
	match type_id:
		"bugging":
			return world.home_country_id
		"snatch":
			var c := world.get_character(target_id)
			if c == null:
				return ""
			if c.status == "fled" and c.secret_employer != "":
				return c.secret_employer
			return c.country_id
		_:
			var c := world.get_character(target_id)
			return c.country_id if c != null else ""


## How good our team is there, 0..~1.2; 0 when nobody of ours is there.
func team_skill(country_id: String) -> float:
	if country_id == sim.session.world.home_country_id:
		return 0.6
	var best := 0.0
	if sections != null:
		for s in sections.sections_in(country_id):
			if not sections.travelling(s):
				best = maxf(best, sections.effectiveness(s, "tradecraft"))
	if stations != null:
		var st := stations.station_in(country_id)
		if not st.is_empty():
			best = maxf(best, 0.35 + float(st["network"]) / 250.0)
	return best


func _security(country_id: String) -> float:
	if country_id == sim.session.world.home_country_id:
		return HOME_SECURITY
	var country := sim.session.world.get_country(country_id)
	return float(country.counterintel_strength) if country != null else 50.0


func cost_for(type_id: String) -> Dictionary:
	var cost: Dictionary = data.get_entry("operations", type_id).get("cost", {}).duplicate()
	cost["money"] = int(cost.get("money", 0)) * ServiceState.MONEY_SCALE
	return cost


## Does this one need a warrant (and is illegal without)?
func needs_warrant(type_id: String, country_id: String) -> bool:
	return country_id == sim.session.world.home_country_id and data.get_entry("operations", type_id).get("warrant_at_home", false)


func blocker(type_id: String, target_id: String, without_warrant: bool = false) -> String:
	var world := sim.session.world
	if data.get_entry("operations", type_id).is_empty():
		return "Unknown operation."
	if not operation_on(target_id).is_empty():
		return "An operation is already under way."
	match type_id:
		"bugging":
			if target_id == world.home_country_id or world.get_country(target_id) == null:
				return "Only a foreign embassy."
			if int(_service().listening_posts.get(target_id, 0)) > sim.session.tick:
				return "Already listening."
		"snatch":
			var c := world.get_character(target_id)
			if c == null:
				return "Nobody to take."
			var traitor := c.status == "fled" and c.secret_employer != ""
			var officer := c.status == "active" and c.country_id != world.home_country_id \
					and c.role in ["intelligence_officer", "intelligence_chief", "foreign_intelligence_chief"]
			if not traitor and not officer:
				return "Only a traitor who fled, or an officer of a foreign service."
		_:
			var c := world.get_character(target_id)
			if c == null or c.status != "active" or c.id == world.player_character_id:
				return "Not possible."
	var country_id := where(type_id, target_id)
	if team_skill(country_id) <= 0.0:
		return "We have nobody there: a section or a station is needed."
	var cost := cost_for(type_id)
	if needs_warrant(type_id, country_id) and not without_warrant:
		cost["red_tape"] = 1
	if opportunities != null:
		return opportunities.shortfall({"cost": cost})
	return ""


# --- Launching and steering ---------------------------------------------------------

func launch(type_id: String, target_id: String, without_warrant: bool = false) -> Dictionary:
	if blocker(type_id, target_id, without_warrant) != "":
		return {}
	var service := _service()
	var country_id := where(type_id, target_id)
	var cost := cost_for(type_id)
	service.money -= int(cost["money"])
	var illegal := false
	if needs_warrant(type_id, country_id):
		if without_warrant:
			illegal = true
			PoliticsSystem.record(service, sim.session.tick, "%s against %s without a warrant" % [type_name(type_id).to_lower(), _target_name(target_id)], "illegal")
		else:
			service.red_tape -= 1
	var op := {"id": service.new_operation_id(), "type": type_id, "target_id": target_id, "country_id": country_id,
			"phase": "prepare", "progress": 0.0, "readiness": 0.0, "detection": 0.0, "pace": "normal",
			"bribes": 0, "bribe": 0.0, "status": "active", "outcome": "", "man_hours": int(cost["man_hours"]),
			"illegal": illegal, "started": sim.session.tick, "log": []}
	service.operations.append(op)
	_log(op, "Launched: %s against %s." % [type_name(type_id).to_lower(), _target_name(target_id)])
	resources_changed.emit()
	operations_changed.emit()
	return op


func set_pace(id: int, pace: String) -> bool:
	var op := get_operation(id)
	if op.is_empty() or op["status"] != "active" or not pace in PACES:
		return false
	op["pace"] = pace
	_log(op, "Pace: %s." % pace_words(pace))
	operations_changed.emit()
	return true


func bribe_blocker(op: Dictionary) -> String:
	if op.is_empty() or op["status"] != "active":
		return "Not under way."
	if float(op["bribe"]) > 0.0:
		return "A guard is already paid."
	if not _service().can_pay_covert(BRIBE_COST * ServiceState.MONEY_SCALE):
		return "Not enough money."
	return ""


## Pays a guard to look away at the next risk point. He may sell us out.
func bribe(id: int) -> bool:
	var op := get_operation(id)
	if bribe_blocker(op) != "":
		return false
	_service().pay_covert(BRIBE_COST * ServiceState.MONEY_SCALE)
	op["bribes"] = int(op["bribes"]) + 1
	op["bribe"] = BRIBE_EFFECT
	if sim.session.rng.chance(BRIBE_BETRAYAL):
		op["detection"] = float(op["detection"]) + BRIBE_BETRAYAL_DETECTION
		op["betrayed"] = true   # hidden: the player does not learn this
	_log(op, "A guard has been paid to look away.")
	resources_changed.emit()
	operations_changed.emit()
	return true


func abort(id: int) -> bool:
	var op := get_operation(id)
	if op.is_empty() or op["status"] != "active":
		return false
	if op["phase"] in ["action", "withdraw"]:
		# Too late to simply stop: the team must still get out.
		op["phase"] = "withdraw"
		op["progress"] = 0.0
		op["aborting"] = true
		_log(op, "Called off: the team is getting out.")
	else:
		_finish(op, "aborted", "Called off by the Director.")
	operations_changed.emit()
	return true


# --- Day by day ----------------------------------------------------------------------

func on_day(_sim: Simulation) -> void:
	for op in _service().active_operations():
		_day(op)
	_listen()


func _day(op: Dictionary) -> void:
	var pace := str(op["pace"])
	var speed: float = PACE_SPEED[pace] * Attention.factor(sim.session)
	var country_id := str(op["country_id"])
	op["detection"] = minf(float(op["detection"]) + _security(country_id) / 100.0 * DETECTION_PER_DAY * float(PACE_DETECTION[pace]), 100.0)
	if op["phase"] == "prepare":
		op["readiness"] = minf(float(op["readiness"]) + READINESS_PER_DAY * team_skill(country_id) * speed * sim.session.mod("op_readiness_mult", 1.0), 100.0)
	op["progress"] = float(op["progress"]) + speed
	var days := int(type_of(op)["phases"][op["phase"]])
	if float(op["progress"]) < days:
		return
	var phase := str(op["phase"])
	if phase != "prepare" and not _risk_point(op, phase):
		return
	if phase == "action" and not op.get("aborting", false):
		op["result"] = "clean"
	var next := PHASES.find(phase) + 1
	if next >= PHASES.size():
		_complete(op)
		return
	op["phase"] = PHASES[next]
	op["progress"] = 0.0
	_log(op, "Phase: %s." % phase_words(str(op["phase"])))
	operations_changed.emit()


## The failure chance at the end of this phase (hidden from the player; the
## file shows it in words).
func failure_chance(op: Dictionary, phase: String) -> float:
	var weight: float = RISK_WEIGHT.get(phase, 0.5)
	if phase == "withdraw" and op["country_id"] == sim.session.world.home_country_id:
		weight = HOME_WITHDRAW_WEIGHT
	var chance := float(op["detection"]) / 100.0 * weight - float(op["readiness"]) / 200.0 - float(op["bribe"])
	return clampf(chance * sim.session.mod("op_risk_mult", 1.0), 0.02, 0.9)


## True when the operation goes on; false when it has ended here.
func _risk_point(op: Dictionary, phase: String) -> bool:
	var failed := sim.session.rng.chance(failure_chance(op, phase))
	op["bribe"] = 0.0
	if not failed:
		return true
	var detection := float(op["detection"])
	if detection < ABORT_BELOW:
		_finish(op, "aborted", "Something was not right at the %s: the team broke off and came home." % phase_words(phase).to_lower())
		return false
	if detection < AMBUSH_ABOVE and phase != "withdraw" and str(op["type"]) != "snatch":
		# They saw us and let us run: whatever we bring back is theirs.
		op["result"] = "followed"
		return true
	_ambush(op)
	return false


func _complete(op: Dictionary) -> void:
	if op.get("aborting", false):
		_finish(op, "aborted", "The team is home. Nothing was done.")
		return
	var result := str(op.get("result", "clean"))
	match str(op["type"]):
		"burglary":
			_burglary(op, result == "followed")
		"bugging":
			_bugging(op, result == "followed")
		"snatch":
			_snatch(op)
	if float(op["detection"]) > BREADCRUMBS_ABOVE and op["country_id"] != sim.session.world.home_country_id and opportunities != null:
		opportunities.start_fight(str(op["country_id"]), 90, "an operation of ours in %s" % sim.session.world.get_country(op["country_id"]).name)


# --- Outcomes ------------------------------------------------------------------------

func _burglary(op: Dictionary, forged: bool) -> void:
	var c := sim.session.world.get_character(op["target_id"])
	var knowledge := sim.session.knowledge
	var report := knowledge.add_report(sim.session.tick, c.id, "Black-bag job: " + c.display_name(), "", {"kind": "order", "stamp": "PHOTOGRAPHED"})
	var lines: Array[String] = ["Our officers entered and photographed what %s keeps under lock." % c.display_name()]
	if forged:
		# They knew, and left papers for us to find.
		report["planted"] = true
		report["planted_by"] = op["country_id"] if op["country_id"] != sim.session.world.home_country_id else ""
		knowledge.add_suspicion(c.id, "foreign_agent", FORGED_WEIGHT, report["id"], _some_foreign_power())
		lines.append("Among the papers: letters from a foreign handler.")
		add_evidence(_service(), c.id, "treason", "document", sim.session.tick, false, "letters from a foreign handler")
	else:
		var found := 0
		for t in c.trait_ids:
			var entry := data.get_entry("traits", t)
			if str(entry.get("visibility", "public")) != "public" and not knowledge.knows_trait(c.id, entry):
				knowledge.learn_trait(c.id, t)
				lines.append("It shows that they are %s." % str(entry.get("name", t)).to_lower())
				add_evidence(_service(), c.id, t, "document", sim.session.tick, true, str(entry.get("name", t)).to_lower())
				found += 1
		for a in data.get_all("character_attributes").slice(0, 3):
			knowledge.observe(c.id, a, c.get_attribute(a["id"]), 6.0)
		if c.secret_employer != "":
			var country := sim.session.world.get_country(c.secret_employer)
			knowledge.add_suspicion(c.id, "foreign_agent", DOC_WEIGHT, report["id"], c.secret_employer)
			lines.append("Among the papers: letters from a %s handler." % country.adjective)
			add_evidence(_service(), c.id, "treason", "document", sim.session.tick, true, "letters from a %s handler" % country.adjective)
			found += 1
		var plan: Dictionary = sim.session.actors.plan_involving(c.id)
		if not plan.is_empty() and str(plan.get("type", "")) == "coup_plot":
			knowledge.add_suspicion(c.id, "conspiracy", DOC_WEIGHT, report["id"])
			lines.append("Among the papers: lists of officers and a timetable. A conspiracy.")
			add_evidence(_service(), c.id, "conspiracy", "document", sim.session.tick, true, "a conspiracy against the government")
			found += 1
		if found == 0:
			lines.append("Nothing compromising: their papers are in order.")
	report["body"] = "\n".join(lines)
	_finish(op, "done", "Done.")
	report_received.emit(report)


func _bugging(op: Dictionary, fed: bool) -> void:
	var country := sim.session.world.get_country(op["target_id"])
	_service().listening_posts[country.id] = sim.session.tick + POST_DAYS * GameSession.HOURS_PER_DAY
	if fed:
		_service().listening_posts[country.id + ":fed"] = 1
	var report := sim.session.knowledge.add_report(sim.session.tick, "", "Microphones in the %s embassy" % country.adjective,
			"The %s embassy is wired. For about six months we will hear its officers talk." % country.adjective, {"kind": "order", "stamp": "LISTENING"})
	_finish(op, "done", "The microphones are in.")
	report_received.emit(report)


func _snatch(op: Dictionary) -> void:
	var c := sim.session.world.get_character(op["target_id"])
	var employer := c.secret_employer if c.secret_employer != "" else c.country_id
	var country := sim.session.world.get_country(op["country_id"])
	c.status = "arrested"
	c.country_id = sim.session.world.home_country_id
	CaptiveSystem.hold(_service(), c.id, employer, sim.session.tick)
	_service().trust = clampi(_service().trust + TRUST_SNATCH, 0, 100)
	if opportunities != null:
		opportunities.start_fight(country.id, 180, "the abduction of %s" % c.display_name())
	var report := sim.session.knowledge.add_report(sim.session.tick, c.id, "Brought home: " + c.display_name(),
			"Our team took %s in %s and brought them across the border. They are in our custody; the %s service is furious." % [c.display_name(), country.name, country.adjective],
			{"kind": "order", "stamp": "IN CUSTODY"})
	_finish(op, "done", "The target is home.")
	report_received.emit(report)


func _ambush(op: Dictionary) -> void:
	var world := sim.session.world
	var home: bool = op["country_id"] == world.home_country_id
	var country := world.get_country(op["country_id"])
	var lost := ""
	if home:
		_service().trust = clampi(_service().trust + TRUST_AMBUSH_HOME, 0, 100)
		PoliticsSystem.record(_service(), sim.session.tick, "a %s that was caught in the act" % type_name(str(op["type"])).to_lower(),
				"illegal" if op.get("illegal", false) else "grey")
		var target := world.get_character(op["target_id"])
		if target != null:
			sim.session.actors.alerted[target.id] = sim.session.tick + 60 * GameSession.HOURS_PER_DAY
	else:
		_service().trust = clampi(_service().trust + TRUST_AMBUSH, 0, 100)
		var officer := _team_member(str(op["country_id"]))
		if officer != null:
			officer.status = "arrested"
			CaptiveSystem.lost_abroad(_service(), officer.id, country.id, sim.session.tick, "officer")
			lost = officer.display_name()
		if opportunities != null:
			opportunities.start_fight(country.id, 270, "catching our team in %s" % country.name)
	var text := "They were waiting for us. "
	if home:
		text += "Our team was caught in the act; the government has had to be told, and is not pleased."
	else:
		text += "%s's security service ambushed our team. %s" % [country.name, ("%s has been taken." % lost) if lost != "" else "The others got away."]
	var report := sim.session.knowledge.add_report(sim.session.tick, "", "%s: ambushed" % type_name(str(op["type"])),
			text, {"kind": "news" if not home else "order", "stamp": "AMBUSHED", "map_index": country.map_index if country != null else -1})
	_finish(op, "failed", "Ambushed.")
	report_received.emit(report)


## One of ours in the team: the chief of a section there, else an officer from home.
func _team_member(country_id: String) -> Character:
	var world := sim.session.world
	if sections != null:
		for s in sections.sections_in(country_id):
			var chief := world.get_character(str(s["chief_id"]))
			if chief != null and chief.status == "active":
				s["chief_id"] = ""
				return chief
	for c in world.characters_in(world.home_country_id):
		if c.role == "intelligence_officer" and c.status == "active" and c.id != world.player_character_id:
			return c
	return null


func _finish(op: Dictionary, status: String, text: String) -> void:
	op["status"] = status
	op["outcome"] = text
	if status in ["done", "failed"]:
		var duty := "home" if op["country_id"] == sim.session.world.home_country_id else "foreign"
		CommunitySystem.learn_by_doing(sim.session, data, duty, status == "done")
	_log(op, text)
	resources_changed.emit()
	operations_changed.emit()


# --- The listening posts -------------------------------------------------------------

## Once a week each live post may name one of their agents at home.
func _listen() -> void:
	if sim.session.weekday() != 0:
		return
	var service := _service()
	var world := sim.session.world
	for country_id in service.listening_posts.keys():
		if str(country_id).ends_with(":fed"):
			continue
		if int(service.listening_posts[country_id]) <= sim.session.tick:
			service.listening_posts.erase(country_id)
			service.listening_posts.erase(str(country_id) + ":fed")
			continue
		if not sim.session.rng.chance(POST_NAME_CHANCE / 4.0):
			continue
		var country := world.get_country(country_id)
		var fed := service.listening_posts.has(str(country_id) + ":fed")
		var candidates := world.characters_in(world.home_country_id).filter(func(c: Character) -> bool:
			return c.status == "active" and c.id != world.player_character_id \
					and (c.secret_employer != country_id if fed else c.secret_employer == country_id) \
					and sim.session.knowledge.suspicion(c.id, "foreign_agent") < 0.6)
		if candidates.is_empty():
			continue
		var named: Character = sim.session.rng.pick(candidates)
		var report := sim.session.knowledge.add_report(sim.session.tick, named.id, "Overheard in the %s embassy" % country.adjective,
				"Officers of the %s service spoke of %s as one of theirs." % [country.adjective, named.display_name()], {"kind": "intel"})
		if fed:
			report["planted"] = true
			report["planted_by"] = country_id
		sim.session.knowledge.add_suspicion(named.id, "foreign_agent", 0.35, report["id"], country_id)
		report_received.emit(report)


# --- Evidence (shared with SecretSystem) ----------------------------------------------

static func add_evidence(service: ServiceState, character_id: String, kind: String, level: String, tick: int, is_true: bool, what: String) -> void:
	var items: Array = service.evidence.get(character_id, [])
	for item in items:
		if item["kind"] == kind:
			if level == "document":
				item["level"] = "document"
			return
	items.append({"kind": kind, "level": level, "tick": tick, "true": is_true, "what": what})
	service.evidence[character_id] = items


# --- Words ---------------------------------------------------------------------------

static func phase_words(phase: String) -> String:
	return {"prepare": "Preparing", "approach": "Approach", "action": "Action", "withdraw": "Withdrawal"}.get(phase, phase)


static func pace_words(pace: String) -> String:
	return {"fast": "fast", "normal": "steady", "low": "lying low"}.get(pace, pace)


## How it looks from our side, in words.
func status_words(op: Dictionary) -> String:
	if op["status"] != "active":
		return str(op["outcome"])
	var risk := failure_chance(op, "action" if op["phase"] in ["prepare", "approach"] else str(op["phase"]))
	var risk_words := "low risk"
	if risk > 0.35:
		risk_words = "very risky"
	elif risk > 0.2:
		risk_words = "risky"
	elif risk > 0.1:
		risk_words = "some risk"
	var ready := float(op["readiness"])
	var ready_words := "well prepared" if ready > 60 else ("prepared" if ready > 30 else "barely prepared")
	return "%s, %s; %s, %s." % [phase_words(str(op["phase"])), pace_words(str(op["pace"])), ready_words, risk_words]


func _target_name(target_id: String) -> String:
	var c := sim.session.world.get_character(target_id)
	if c != null:
		return c.display_name()
	var country := sim.session.world.get_country(target_id)
	return ("the %s embassy" % country.adjective) if country != null else target_id


func _some_foreign_power() -> String:
	for c: Country in sim.session.world.countries.values():
		if c.is_superpower and c.id != sim.session.world.home_country_id:
			return c.id
	return ""


func _log(op: Dictionary, text: String) -> void:
	op["log"].append({"tick": sim.session.tick, "text": text})
