class_name PoliticsSystem
extends RefCounted
## THE DIRECTOR AND HOME POLITICS (GDD section 21).
##
## NEED: trust alone does not set the budget. The government pays for a service
## it feels it NEEDS. Threats that hit the country (bombings, assassination
## attempts, leaks, plots others uncovered, foreign services turning on us)
## raise the need; quiet months lower it. A service too good at its job makes
## itself look unnecessary. Budget at review x (0.7 + 0.6 x need/100).
##
## THE DEPUTY: the head of the service's officer corps. When the Director falls,
## the deputy is offered as a successor: a known quantity, but tainted by the
## predecessor's disgrace (starts with less confidence). After a coup the new
## rulers want a clean break and do not offer him.
##
## ONE PERSONAL CONTACT: the Director cultivates one person at a time (two
## months). A minister, general or police chief at home becomes a friend in
## government: speaks for the service at reviews, warns of intrigue, and is
## reported on. A foreign service's chief becomes a back channel: our signals to
## that service are understood. If the friend falls, the Director is tarred.
##
## LEGALITY: intrusive work at home is legal with a warrant. Without one it can
## still be done (leads, arrests) but it is ILLEGAL; very aggressive cases are
## GREY. Each such act is a skeleton in the service's cupboard. Skeletons come
## out over time (more in a democracy, where the press digs) and especially
## when a new government opens the files: a scandal, trust lost.
##
## SIGNALS BETWEEN SERVICES: during a tradecraft fight we can send a message
## without words: CALM (a quiet gesture: call off the watchers on their embassy)
## or WARNING (show them we know their people). They send signals too: a warning
## when a fight starts, sometimes an olive branch later; answering an olive
## branch with calm always ends the fight. Calm without leverage may be read as
## weakness; a warning without leverage escalates.

signal politics_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const START_NEED := 40.0
const NEED_BASELINE := 35.0
const NEED_DRIFT := 2.0              ## a month toward the baseline
const QUIET_FALL := 2.0              ## a month without any threat at all
const NEED_FROM_EVENT := {"bombing": 10.0, "assassination": 8.0, "leak": 5.0, "officer_defects": 6.0,
		"border": 3.0, "unrest": 3.0, "great_power_crisis": 5.0, "expulsion": 2.0, "walk_in": 2.0}
const NEED_FROM_NEWS := {"Conspiracy uncovered": 8.0, "Secrets leaked abroad": 5.0, "Coup d'état": 10.0}
const NEED_FROM_FIGHT := 3.0
const NEED_FROM_SUCCESS := -1.0      ## each threat we quietly removed
const BUDGET_NEED_BASE := 0.7
const BUDGET_NEED_RANGE := 0.6

const CONTACT_DAYS := 60
const CONTACT_HOME_ROLES := ["minister", "general", "police_chief", "military_intelligence_chief"]
const CONTACT_FOREIGN_ROLES := ["foreign_intelligence_chief"]
const REVIEW_CUSHION := 3            ## trust saved per missed objective by a friend in government (max 2 objectives)
const INTRIGUE_WARNING_CHANCE := 0.3
const INTRIGUE_WARNING_WEIGHT := 0.5
const TRUST_FRIEND_FELL := -3

const SKELETON_MONTHLY := 0.012      ## per skeleton, x the regime's press factor
const SKELETON_NEW_GOVERNMENT := 0.25
const TRUST_SKELETON := {"illegal": -4, "grey": -1}
## Who knows: the deputy and an officer who took part. A resentful knower talks.
const SILENCE_COST := 20
const NO_KNOWERS_FACTOR := 0.3

const SIGNAL_COOLDOWN_DAYS := 60
const CALM_CHANCE := 0.45
const WARN_CHANCE := 0.7
const BACKCHANNEL_BONUS := 0.3
const OLIVE_CHANCE := 0.15           ## a month, during a fight
const THEIR_WARNING_CHANCE := 0.35

var sim: Simulation
var data: DataRegistry
var opportunities: OpportunitySystem = null
var _threat_this_month := false


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func _service() -> ServiceState:
	return sim.session.service


# --- Need ---------------------------------------------------------------------

func change_need(amount: float) -> void:
	_service().need = clampf(_service().need + amount, 0.0, 100.0)
	politics_changed.emit()


## A news report: threats raise the government's sense of need.
func on_report(report: Dictionary) -> void:
	if report.get("kind") != "news":
		return
	var event := str(report.get("event", ""))
	var amount := float(NEED_FROM_EVENT.get(event, NEED_FROM_NEWS.get(str(report.get("title", "")), 0.0)))
	if amount > 0.0:
		_threat_this_month = true
		change_need(amount)


func on_fight_started(_country_id: String) -> void:
	_threat_this_month = true
	change_need(NEED_FROM_FIGHT)


## Budget factor from need: 0.7 (nobody sees the point) to 1.3 (indispensable).
func budget_factor() -> float:
	return BUDGET_NEED_BASE + BUDGET_NEED_RANGE * _service().need / 100.0


static func need_words(need: float) -> String:
	if need >= 75.0:
		return "the government feels it cannot do without the service"
	if need >= 55.0:
		return "the government feels it needs the service a good deal"
	if need >= 35.0:
		return "the government sees the use of the service"
	if need >= 15.0:
		return "the government wonders what the service is for"
	return "the government sees no threat, and no point in the service"


# --- Monthly -------------------------------------------------------------------

func on_month(_sim: Simulation) -> void:
	var service := _service()
	var drift := signf(NEED_BASELINE - service.need) * minf(NEED_DRIFT, absf(NEED_BASELINE - service.need))
	service.need = clampf(service.need + drift - (0.0 if _threat_this_month else QUIET_FALL), 0.0, 100.0)
	_threat_this_month = false
	_skeletons_surface(SKELETON_MONTHLY * _press_factor() * maxf(sim.session.mod("skeleton_mult", 1.0), 0.2))
	_contact_month()
	_their_signals()
	politics_changed.emit()


func on_day(_sim: Simulation) -> void:
	var pc := _service().personal_contact
	if pc.is_empty() or pc.get("established", false):
		return
	var director := sim.session.world.player_character()
	var management: float = director.get_attribute("management") if director != null and director.has_attribute("management") else 50.0
	pc["progress"] = float(pc["progress"]) + 100.0 / CONTACT_DAYS * (0.6 + management / 125.0)
	if float(pc["progress"]) >= 100.0:
		pc["established"] = true
		var c := sim.session.world.get_character(str(pc["character_id"]))
		var report := sim.session.knowledge.add_report(sim.session.tick, c.id, "A personal contact: " + c.display_name(),
				"The Director and %s now speak privately and trust each other. %s" % [c.display_name(),
				"A friend in government." if c.country_id == sim.session.world.home_country_id else "A back channel to the %s service." % sim.session.world.get_country(c.country_id).adjective],
				{"kind": "order", "stamp": "ESTABLISHED"})
		report_received.emit(report)
		politics_changed.emit()


# --- The deputy ------------------------------------------------------------------

## The deputy: commander of the service's officer corps at home.
func deputy() -> Character:
	var world := sim.session.world
	for g: Group in world.groups_in(world.home_country_id):
		if g.type_id == "intelligence_officers":
			return world.get_character(g.commander_id)
	return null


# --- Personal contact -----------------------------------------------------------

func contact_blocker(c: Character) -> String:
	var world := sim.session.world
	if c == null or c.status != "active":
		return "Out of reach."
	var pc := _service().personal_contact
	if not pc.is_empty() and str(pc["character_id"]) == c.id:
		return "Already the Director's personal contact."
	if c.country_id == world.home_country_id:
		if not CONTACT_HOME_ROLES.has(c.role):
			return "Only ministers, generals and chiefs of police or military intelligence."
	elif not CONTACT_FOREIGN_ROLES.has(c.role):
		return "Abroad, only the chief of a foreign service."
	if _service().money < contact_cost():
		return "Not enough money."
	return ""


func contact_cost() -> int:
	return 3 * ServiceState.MONEY_SCALE


## Starts cultivating a personal contact; replaces the current one (only one at a time).
func cultivate_contact(c: Character) -> bool:
	if contact_blocker(c) != "":
		return false
	_service().money -= contact_cost()
	_service().personal_contact = {"character_id": c.id, "progress": 0.0, "established": false, "since": sim.session.tick}
	resources_changed.emit()
	politics_changed.emit()
	return true


func contact() -> Character:
	var pc := _service().personal_contact
	if pc.is_empty() or not pc.get("established", false):
		return null
	return sim.session.world.get_character(str(pc["character_id"]))


func friend_in_government() -> Character:
	var c := contact()
	return c if c != null and c.country_id == sim.session.world.home_country_id else null


func back_channel_to(country_id: String) -> bool:
	var c := contact()
	return c != null and c.country_id == country_id and c.status == "active"


## Trust a friend in government saves the service at a review.
func review_cushion(missed: int) -> int:
	var f := friend_in_government()
	if f == null or f.status != "active":
		return 0
	return REVIEW_CUSHION * mini(missed, 2)


func _contact_month() -> void:
	var pc := _service().personal_contact
	if pc.is_empty():
		return
	var c := sim.session.world.get_character(str(pc["character_id"]))
	if c == null or c.status != "active":
		if pc.get("established", false):
			sim.session.service.trust = clampi(sim.session.service.trust + TRUST_FRIEND_FELL, 0, 100)
			var report := sim.session.knowledge.add_report(sim.session.tick, c.id if c != null else "", "The Director's friend has fallen",
					"%s, known to be close to the Director, is gone (%s). Some of it sticks to the service." % [c.display_name() if c != null else "The Director's contact", c.status if c != null else "gone"],
					{"kind": "order", "stamp": "TARRED"})
			report_received.emit(report)
		_service().personal_contact = {}
		return
	if not pc.get("established", false):
		return
	# A friend in government hears what is said about the service.
	if c.country_id == sim.session.world.home_country_id:
		for p in sim.session.actors.active_plans("undermine_director"):
			if p["owner_id"] != c.id and sim.session.rng.chance(INTRIGUE_WARNING_CHANCE):
				var rival := sim.session.world.get_character(p["owner_id"])
				if rival == null:
					continue
				var report := sim.session.knowledge.add_report(sim.session.tick, rival.id, "A word from %s" % c.display_name(),
						"Over dinner, %s mentioned that %s has been speaking against the service to the leader." % [c.display_name(), rival.display_name()],
						{"kind": "intel", "confirmed": true})
				sim.session.knowledge.add_suspicion(rival.id, "intrigue", INTRIGUE_WARNING_WEIGHT, report["id"])
				report_received.emit(report)
				break


# --- Legality and skeletons --------------------------------------------------------

## The legality of intrusive work at home without a warrant.
static func record(service: ServiceState, tick: int, what: String, severity: String) -> void:
	service.skeletons.append({"tick": tick, "what": what, "severity": severity, "out": false})


func _press_factor() -> float:
	var regime := data.get_entry("regime_types", sim.session.world.home_country().regime_type)
	var m := float(regime.get("red_tape_multiplier", 1.0))
	return clampf(m * 1.3, 0.3, 2.0)


func hidden_skeletons() -> Array:
	return _service().skeletons.filter(func(s: Dictionary) -> bool: return not s["out"])


## Each hidden skeleton may come out (chance each).
func _skeletons_surface(chance: float) -> void:
	for s: Dictionary in hidden_skeletons():
		_assign_knowers(s)
		if sim.session.rng.chance(chance if chance >= 1.0 else chance * knower_factor(s)):
			s["out"] = true
			var change := roundi(int(TRUST_SKELETON.get(str(s["severity"]), -1)) * sim.session.agency.scandal_factor())
			sim.session.service.trust = clampi(sim.session.service.trust + change, 0, 100)
			var when := sim.session.date_at(int(s["tick"])).format_long()
			var report := sim.session.knowledge.add_report(sim.session.tick, "", "Scandal: the service's past",
					"It has come out that on %s the service %s, %s. The government's confidence in the service has weakened." % [when, s["what"],
					"without any legal authority" if s["severity"] == "illegal" else "in a way many call harassment"],
					{"kind": "news", "map_index": sim.session.world.home_country().map_index})
			report_received.emit(report)


## The deputy and one officer know of each skeleton (set when first checked).
func _assign_knowers(s: Dictionary) -> void:
	if s.has("knowers"):
		return
	var knowers: Array = []
	var d := deputy()
	if d != null:
		knowers.append(d.id)
	var world := sim.session.world
	var officers := world.characters_in(world.home_country_id).filter(func(c: Character) -> bool:
		return c.status == "active" and c.role == "intelligence_officer" and c.id != world.player_character_id and (d == null or c.id != d.id))
	if not officers.is_empty():
		knowers.append((sim.session.rng.pick(officers) as Character).id)
	s["knowers"] = knowers


## x0.5 (content knowers) to x1.5 (bitter ones); x0.3 once all are silenced.
func knower_factor(s: Dictionary) -> float:
	var knowers: Array = s.get("knowers", []).filter(func(id: Variant) -> bool:
		var c := sim.session.world.get_character(str(id))
		return c != null and c.status == "active")
	if knowers.is_empty():
		return NO_KNOWERS_FACTOR if s.has("knowers") else 1.0
	var total := 0.0
	for id in knowers:
		total += float(sim.session.actors.grievance.get(str(id), 50.0))
	return 0.5 + total / knowers.size() / 100.0


func silence_cost() -> int:
	return roundi(SILENCE_COST * ServiceState.MONEY_SCALE * maxf(sim.session.mod("silence_cost_mult", 1.0), 0.3))


## Pays the knowers of a skeleton to keep quiet (a promotion, a posting, cash).
func buy_silence(index: int) -> bool:
	var hidden := hidden_skeletons()
	if index < 0 or index >= hidden.size():
		return false
	var s: Dictionary = hidden[index]
	_assign_knowers(s)
	var knowers: Array = s["knowers"]
	if knowers.is_empty() or not _service().can_pay_covert(silence_cost()):
		return false
	_service().pay_covert(silence_cost())
	for id in knowers:
		sim.session.actors.grievance[str(id)] = maxf(float(sim.session.actors.grievance.get(str(id), 50.0)) - 30.0, 0.0)
	s["knowers"] = []
	politics_changed.emit()
	resources_changed.emit()
	return true


## A new government opens the files.
func on_government_changed() -> void:
	_skeletons_surface(SKELETON_NEW_GOVERNMENT)
	politics_changed.emit()


static func skeleton_words(count: int) -> String:
	if count == 0:
		return "The service has nothing to hide."
	if count <= 2:
		return "The service has a thing or two it would rather nobody knew."
	if count <= 5:
		return "The service has done things that would end careers if they came out."
	return "The service's files hold enough to bring down a Director, or a government."


# --- Signals between services --------------------------------------------------------

func fights() -> Array[String]:
	var result: Array[String] = []
	for id in sim.session.actors.retaliation:
		if opportunities != null and opportunities.in_fight(str(id)):
			result.append(str(id))
	return result


func signal_blocker(country_id: String) -> String:
	if opportunities == null or not opportunities.in_fight(country_id):
		return "We are not in a fight with that service."
	if int(_service().signal_cooldowns.get(country_id, -1)) > sim.session.tick:
		return "A message was sent recently; they are still reading it."
	return ""


## Do we hold something over that service: one of its agents turned, suspected
## or watched, or an agent of ours inside its country?
func leverage_over(country_id: String) -> bool:
	var service := _service()
	for id in service.double_agents:
		if str(service.double_agents[id]["employer"]) == country_id:
			return true
	for c in sim.session.world.characters_in(sim.session.world.home_country_id):
		if c.status == "active" and sim.session.knowledge.suspicion(c.id, "foreign_agent") >= 0.6 \
				and sim.session.knowledge.suspicion_detail(c.id, "foreign_agent") == country_id:
			return true
	for s in service.active_sources():
		if s["country_id"] == country_id and s["rank"] == "agent":
			return true
	return false


## Sends CALM or WARNING to a service we are fighting. Returns the outcome text.
func send_signal(country_id: String, kind: String) -> String:
	if signal_blocker(country_id) != "":
		return ""
	var rng := sim.session.rng
	var country := sim.session.world.get_country(country_id)
	_service().signal_cooldowns[country_id] = sim.session.tick + SIGNAL_COOLDOWN_DAYS * GameSession.HOURS_PER_DAY
	var olive := str(_service().signals_in.get(country_id, {}).get("kind", "")) == "olive"
	var bonus := BACKCHANNEL_BONUS if back_channel_to(country_id) else 0.0
	var outcome := ""
	var ended := false
	if kind == "calm":
		if olive or rng.chance(CALM_CHANCE + bonus + (0.15 if leverage_over(country_id) else 0.0)):
			ended = true
			outcome = "The %s service understood. The watchers on both sides have eased off." % country.adjective
		else:
			_extend_fight(country_id, 60)
			outcome = "The %s service read our gesture as weakness, and is pressing harder." % country.adjective
	else:
		if leverage_over(country_id) and rng.chance(WARN_CHANCE + bonus):
			ended = true
			outcome = "The %s service saw that we know its people. It has pulled back." % country.adjective
		elif rng.chance(0.6 - bonus):
			_extend_fight(country_id, 90)
			outcome = "The %s service did not believe us, and has answered in kind." % country.adjective
		else:
			outcome = "The %s service has gone quiet. Whether it understood, nobody can say." % country.adjective
	if ended:
		sim.session.actors.retaliation[country_id] = sim.session.tick
		_service().signals_in.erase(country_id)
	var report := sim.session.knowledge.add_report(sim.session.tick, "", "A message to the %s service" % country.adjective,
			outcome, {"kind": "order", "stamp": "UNDERSTOOD" if ended else ""})
	report_received.emit(report)
	politics_changed.emit()
	return outcome


func _extend_fight(country_id: String, days: int) -> void:
	var r := sim.session.actors.retaliation
	r[country_id] = maxi(int(r.get(country_id, 0)), sim.session.tick) + days * GameSession.HOURS_PER_DAY


## Messages they send us without words.
func on_fight_signal(country_id: String) -> void:
	var country := sim.session.world.get_country(country_id)
	if country == null or not sim.session.rng.chance(THEIR_WARNING_CHANCE):
		return
	_service().signals_in[country_id] = {"kind": "warning", "tick": sim.session.tick}
	var report := sim.session.knowledge.add_report(sim.session.tick, "", "A message without words",
			"The %s embassy's people have started following our officers openly, making sure they are seen. It is a warning: they know who we are." % country.adjective,
			{"kind": "order", "stamp": "SIGNAL"})
	report_received.emit(report)


func _their_signals() -> void:
	for id in fights():
		var current := str(_service().signals_in.get(id, {}).get("kind", ""))
		if current != "olive" and sim.session.rng.chance(OLIVE_CHANCE + (0.15 if back_channel_to(id) else 0.0)):
			var country := sim.session.world.get_country(id)
			_service().signals_in[id] = {"kind": "olive", "tick": sim.session.tick}
			var report := sim.session.knowledge.add_report(sim.session.tick, "", "A message without words",
					"The %s service has quietly returned the papers of a driver of ours it detained in the spring. It is an olive branch: a calm answer now would end this." % country.adjective,
					{"kind": "order", "stamp": "SIGNAL"})
			report_received.emit(report)
	for id in _service().signals_in.keys():
		if opportunities != null and not opportunities.in_fight(str(id)):
			_service().signals_in.erase(id)


static func signal_words(s: Dictionary) -> String:
	match str(s.get("kind", "")):
		"olive":
			return "they have offered an olive branch"
		"warning":
			return "they have warned us off"
	return "no message from them"
