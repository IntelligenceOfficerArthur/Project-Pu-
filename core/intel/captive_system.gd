class_name CaptiveSystem
extends RefCounted
## CAPTURED SPIES (GDD section 23).
##
## OURS TO DECIDE: a foreign agent we arrest (or snatch) is held. What happens
## next is a choice, bounded by the law of the land:
##   interrogate   names, handlers, plants. Harsh interrogation yields more, is
##                 a grey act (illegal in a democracy), and a broken prisoner
##                 sometimes names an innocent just to make it stop
##   trial         public: the government's confidence grows; their service
##                 stays angry longer
##   execute       not possible in a democracy; a long, bitter fight follows, and
##                 they may answer in kind with one of ours they hold
##   exchange      for one of ours they hold
##   release       quietly let go: a calm gesture that may end a fight
##   turn          broken and offered a way out: back in place as our double agent
## THEIRS TO DECIDE: our people caught abroad (sources, section chiefs under false
## papers, operation teams) are held there. We can exchange for them. Held by a
## harsh regime, they may be executed.

signal captives_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const INTERROGATE_DAYS := 14
const INTERROGATE_COST := {"money": 1, "man_hours": 8, "red_tape": 0}
const NAME_CHANCE := 0.55
const HARSH_FACTOR := 1.6
const BROKEN_LIE_CHANCE := 0.3       ## harsh: a false name
const NAME_WEIGHT := 0.6
const LIE_WEIGHT := 0.45
const MAX_ROUNDS := 3
const TRUST_TRIAL := 4
const TRUST_EXECUTE_DICTATORSHIP := 3
const TRUST_EXECUTE_OTHER := -4
const TRUST_EXCHANGE := 2
const RELEASE_CALM_CHANCE := 0.6
const RELEASE_LEAK_CHANCE := 0.2
const TURN_BONUS := 0.15
const THEIR_EXECUTION_CHANCE := 0.03 ## a month, held by a dictatorship
const TRUST_OURS_EXECUTED := -2
const INTERROGATE_EVENT := "captive_interrogated"
const HARSH_REGIMES := ["personalist_dictatorship", "military_junta", "one_party_state"]

var sim: Simulation
var data: DataRegistry
var actions: ActionSystem = null
var opportunities: OpportunitySystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data
	sim.register_handler(INTERROGATE_EVENT, _on_interrogated)


func _service() -> ServiceState:
	return sim.session.service


# --- Recording captures (called by other systems) -----------------------------

## We hold someone working for a foreign service.
static func hold(service: ServiceState, character_id: String, employer: String, tick: int) -> void:
	for c in service.captives:
		if c["character_id"] == character_id and c["status"] == "held":
			return
	service.captives.append({"character_id": character_id, "employer": employer, "since": tick,
			"rounds": 0, "status": "held", "busy": false})


## One of ours is held abroad.
static func lost_abroad(service: ServiceState, character_id: String, country_id: String, tick: int, what: String) -> void:
	service.held_abroad.append({"character_id": character_id, "country_id": country_id, "since": tick,
			"what": what, "status": "held"})


func held() -> Array:
	return _service().captives.filter(func(c: Dictionary) -> bool: return c["status"] == "held")


func ours_held() -> Array:
	return _service().held_abroad.filter(func(c: Dictionary) -> bool: return c["status"] == "held")


func captive_of(character_id: String) -> Dictionary:
	for c in held():
		if c["character_id"] == character_id:
			return c
	return {}


# --- What the law allows ----------------------------------------------------------

func is_democracy() -> bool:
	return democratic(sim.session.world.home_country().regime_type)


static func democratic(regime_id: String) -> bool:
	return regime_id.contains("democracy")


func blocker(captive: Dictionary, how: String) -> String:
	if captive.is_empty() or captive["status"] != "held":
		return "Not in our hands."
	if captive.get("busy", false):
		return "Being questioned."
	match how:
		"interrogate", "harsh":
			if int(captive["rounds"]) >= MAX_ROUNDS:
				return "There is nothing more to get out of them."
			var cost := interrogate_cost()
			if opportunities != null and opportunities.shortfall({"cost": cost}) != "":
				return opportunities.shortfall({"cost": cost})
		"execute":
			if is_democracy():
				return "The law does not allow it."
		"exchange":
			if _ours_in(str(captive["employer"])).is_empty():
				return "They hold none of ours to exchange."
		"turn":
			if actions == null:
				return "Not possible."
	return ""


func interrogate_cost() -> Dictionary:
	var cost := INTERROGATE_COST.duplicate()
	cost["money"] = int(cost["money"]) * ServiceState.MONEY_SCALE
	return cost


func _ours_in(country_id: String) -> Dictionary:
	for c in ours_held():
		if c["country_id"] == country_id:
			return c
	return {}


# --- Dispositions ------------------------------------------------------------------

## Questions the prisoner for two weeks. Harsh: more yield, a grey act (illegal
## in a democracy), and a broken prisoner may lie.
func interrogate(character_id: String, harsh: bool = false) -> bool:
	var captive := captive_of(character_id)
	if blocker(captive, "harsh" if harsh else "interrogate") != "":
		return false
	var cost := interrogate_cost()
	_service().money -= int(cost["money"])
	captive["busy"] = true
	captive["harsh"] = harsh
	# The questioning ties up officers: held as a short case.
	var holder := {"id": _service().new_case_id(), "character_id": character_id, "goal": "interrogation", "aggression": 1,
			"progress": 0.0, "opened": sim.session.tick, "status": "open", "man_hours": int(cost["man_hours"]),
			"alerts": 0, "log": []}
	_service().cases.append(holder)
	if harsh:
		var c := sim.session.world.get_character(character_id)
		PoliticsSystem.record(_service(), sim.session.tick, "questioned %s by harsh methods" % (c.display_name() if c != null else "a prisoner"),
				"illegal" if is_democracy() else "grey")
	sim.schedule_in(INTERROGATE_DAYS * GameSession.HOURS_PER_DAY, INTERROGATE_EVENT, {"character_id": character_id, "case_id": holder["id"]})
	resources_changed.emit()
	captives_changed.emit()
	return true


func _on_interrogated(event: Dictionary) -> void:
	var character_id := str(event["data"]["character_id"])
	for case in _service().cases:
		if int(case["id"]) == int(event["data"]["case_id"]):
			case["status"] = "closed"
	var captive := captive_of(character_id)
	if captive.is_empty():
		return
	captive["busy"] = false
	captive["rounds"] = int(captive["rounds"]) + 1
	var harsh: bool = captive.get("harsh", false)
	var c := sim.session.world.get_character(character_id)
	var employer := str(captive["employer"])
	var country := sim.session.world.get_country(employer)
	var knowledge := sim.session.knowledge
	var report := knowledge.add_report(sim.session.tick, character_id, "Interrogation: " + c.display_name(), "", {"kind": "order", "stamp": ""})
	var lines: Array[String] = []
	var rng := sim.session.rng
	if harsh and rng.chance(BROKEN_LIE_CHANCE):
		# A broken prisoner says whatever makes it stop.
		var innocents := sim.session.world.characters_in(sim.session.world.home_country_id).filter(func(x: Character) -> bool:
			return x.status == "active" and x.secret_employer == "" and x.id != sim.session.world.player_character_id \
					and x.role in ["minister", "general", "police_chief", "intelligence_officer"])
		if not innocents.is_empty():
			var victim: Character = rng.pick(innocents)
			knowledge.add_suspicion(victim.id, "foreign_agent", LIE_WEIGHT, report["id"], employer)
			lines.append("Under pressure, %s named %s as another of the %s service's people." % [c.display_name(), victim.display_name(), country.adjective])
			report["false_name"] = victim.id
	elif rng.chance(minf(NAME_CHANCE * (HARSH_FACTOR if harsh else 1.0), 0.95)):
		var named := false
		for other in sim.session.world.characters_in(sim.session.world.home_country_id):
			if other.status == "active" and other.secret_employer == employer and other.id != character_id \
					and knowledge.suspicion(other.id, "foreign_agent") < 0.8:
				knowledge.add_suspicion(other.id, "foreign_agent", NAME_WEIGHT, report["id"], employer)
				lines.append("%s named %s as another of the %s service's people." % [c.display_name(), other.display_name(), country.adjective])
				named = true
				break
		if not named:
			for r in knowledge.reports:
				if r.get("planted", false) and not r.get("discredited", false) and str(r.get("planted_by", "")) == employer:
					knowledge.discredit(int(r["id"]))
					lines.append("%s admitted that report IR-%04d was planted by their handlers. It is struck from the files." % [c.display_name(), int(r["id"])])
					named = true
					break
		if not named:
			lines.append("%s described their handlers and their methods. Useful, but no names." % c.display_name())
	else:
		lines.append("%s gave nothing of value." % c.display_name())
	report["body"] = "\n".join(lines)
	report_received.emit(report)
	captives_changed.emit()
	resources_changed.emit()


func trial(character_id: String) -> bool:
	var captive := captive_of(character_id)
	if blocker(captive, "trial") != "":
		return false
	var c := sim.session.world.get_character(character_id)
	captive["status"] = "tried"
	c.status = "imprisoned"
	_trust(TRUST_TRIAL + roundi(sim.session.mod("trial_bonus", 0.0) * 25.0))
	_extend_fight(str(captive["employer"]), 90)
	_report(c, "Trial: " + c.display_name(), "CONVICTED",
			"%s has been tried in public and convicted of espionage for the %s service. The government's confidence in the service grows; the %s service will not forget." % [
			c.display_name(), _adj(captive), _adj(captive)])
	return true


func execute(character_id: String) -> bool:
	var captive := captive_of(character_id)
	if blocker(captive, "execute") != "":
		return false
	var c := sim.session.world.get_character(character_id)
	captive["status"] = "executed"
	c.status = "dead"
	_trust(TRUST_EXECUTE_DICTATORSHIP if sim.session.world.home_country().regime_type in HARSH_REGIMES else TRUST_EXECUTE_OTHER)
	if opportunities != null:
		opportunities.start_fight(str(captive["employer"]), 365, "the execution of %s" % c.display_name())
	_extend_fight(str(captive["employer"]), 365)
	var body := "%s has been executed as a spy for the %s service." % [c.display_name(), _adj(captive)]
	var ours := _ours_in(str(captive["employer"]))
	if not ours.is_empty() and sim.session.rng.chance(0.5):
		_their_execution(ours)
		body += " The %s service has answered in kind." % _adj(captive)
	_report(c, "Executed: " + c.display_name(), "EXECUTED", body)
	return true


func exchange(character_id: String) -> bool:
	var captive := captive_of(character_id)
	if blocker(captive, "exchange") != "":
		return false
	var ours := _ours_in(str(captive["employer"]))
	var c := sim.session.world.get_character(character_id)
	var mine := sim.session.world.get_character(str(ours["character_id"]))
	captive["status"] = "exchanged"
	c.status = "exchanged"
	ours["status"] = "freed"
	if mine != null:
		mine.status = "resettled" if ours["what"] == "source" else "active"
		if ours["what"] != "source":
			mine.country_id = sim.session.world.home_country_id
	_trust(TRUST_EXCHANGE)
	if opportunities != null:
		sim.session.actors.retaliation[str(captive["employer"])] = sim.session.tick
	_report(c, "Exchange: " + c.display_name(), "EXCHANGED",
			"At dawn on a border bridge, %s walked one way and %s the other. Our person is home; the quarrel with the %s service is set aside." % [
			c.display_name(), mine.display_name() if mine != null else "our person", _adj(captive)])
	return true


func release(character_id: String) -> bool:
	var captive := captive_of(character_id)
	if blocker(captive, "release") != "":
		return false
	var c := sim.session.world.get_character(character_id)
	captive["status"] = "released"
	c.status = "expelled"
	var body := "%s has been quietly put on a plane home. The %s service will read it as a gesture." % [c.display_name(), _adj(captive)]
	if opportunities != null and opportunities.in_fight(str(captive["employer"])) and sim.session.rng.chance(RELEASE_CALM_CHANCE):
		sim.session.actors.retaliation[str(captive["employer"])] = sim.session.tick
		body += " It has: the quarrel is over."
	if sim.session.rng.chance(RELEASE_LEAK_CHANCE):
		_trust(-1)
		body += " Word of the release has reached the government, which is not pleased."
	_report(c, "Released: " + c.display_name(), "RELEASED", body)
	return true


func turn(character_id: String) -> bool:
	var captive := captive_of(character_id)
	if blocker(captive, "turn") != "":
		return false
	var c := sim.session.world.get_character(character_id)
	var p := clampf(actions.turn_chance(c) + TURN_BONUS, 0.0, 0.95)
	if sim.session.rng.chance(p):
		captive["status"] = "turned"
		c.status = "active"
		sim.session.service.double_agents[c.id] = {"employer": str(captive["employer"]), "since": sim.session.tick}
		_report(c, "Turned in custody: " + c.display_name(), "TURNED",
				"%s has agreed to work for us and goes back as if released for lack of evidence. The %s handlers will hear only what we let through." % [c.display_name(), _adj(captive)])
	else:
		_report(c, "Refused: " + c.display_name(), "REFUSED", "%s refused to work for us. They remain in custody." % c.display_name())
		captive["rounds"] = MAX_ROUNDS
	captives_changed.emit()
	return true


# --- Ours held abroad ----------------------------------------------------------------

func on_month(_sim: Simulation) -> void:
	for ours in ours_held():
		var country := sim.session.world.get_country(str(ours["country_id"]))
		if country == null:
			continue
		if country.regime_type in HARSH_REGIMES and sim.session.rng.chance(THEIR_EXECUTION_CHANCE):
			_their_execution(ours)


func _their_execution(ours: Dictionary) -> void:
	ours["status"] = "executed"
	var c := sim.session.world.get_character(str(ours["character_id"]))
	if c != null:
		c.status = "dead"
	_trust(TRUST_OURS_EXECUTED)
	var country := sim.session.world.get_country(str(ours["country_id"]))
	var report := sim.session.knowledge.add_report(sim.session.tick, c.id if c != null else "", "Executed abroad: " + (c.display_name() if c != null else "one of ours"),
			"%s, held in %s, has been executed. The government asks why nothing was done." % [c.display_name() if c != null else "Our person", country.name if country != null else "captivity"],
			{"kind": "news", "map_index": country.map_index if country != null else -1})
	report_received.emit(report)
	captives_changed.emit()


# --- Helpers -------------------------------------------------------------------------

func _adj(captive: Dictionary) -> String:
	var country := sim.session.world.get_country(str(captive["employer"]))
	return country.adjective if country != null else "foreign"


func _extend_fight(country_id: String, days: int) -> void:
	var r := sim.session.actors.retaliation
	if int(r.get(country_id, 0)) > sim.session.tick:
		r[country_id] = int(r[country_id]) + days * GameSession.HOURS_PER_DAY


func _trust(amount: int) -> void:
	sim.session.service.trust = clampi(sim.session.service.trust + amount, 0, 100)


func _report(c: Character, title: String, stamp: String, body: String) -> void:
	var report := sim.session.knowledge.add_report(sim.session.tick, c.id if c != null else "", title, body, {"kind": "order", "stamp": stamp})
	report_received.emit(report)
	resources_changed.emit()
	captives_changed.emit()
