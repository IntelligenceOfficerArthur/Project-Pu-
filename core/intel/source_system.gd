class_name SourceSystem
extends RefCounted
## HUMAN SOURCES ABROAD (GDD section 20): the ladder, grading, false sources and
## the ways out.
##
## The LADDER: a person abroad is cultivated as a CONTACT (our station or a
## section in that country meets them), then pitched, using whatever moves them
## most (money, ideology, coercion, ego). If they accept they become a SOURCE;
## after half a year of loyal work, an AGENT with deeper access. Every month a
## source reports and its EXPOSURE grows; at 100 the host service arrests them.
##
## GRADING: each source has a reliability letter A-F (the Admiralty system),
## earned from its track record: reports re-examined and holding up, tests
## passed. "F" = cannot be judged yet. Each report also has a credibility
## digit: 2 if it agrees with what we already know, 4 if it contradicts it,
## 6 if there is nothing to compare it with.
##
## FALSEHOOD IS DELIBERATE: honest sources make honest mistakes (noise). Only a
## DANGLE, a source the other service lets us recruit, lies, and it lies on
## purpose: false observations, and now and then a false accusation against one
## of our own officials. A dangle is found by re-examining its reports, or by a
## BARIUM MEAL: a unique detail fed only to it; if it comes back from the other
## side, the source is theirs. A dangle found out is ATTRIBUTED: all its reports
## are struck off and their false observations taken back.
##
## WAYS OUT: EXFILTRATE (bring them home: a last full debrief), DROP (end the
## contact; a resentful one may report us), BURN (spend them on one last,
## reckless haul; they are lost).

## Proof of a secret (a black-bag job, a leak) makes a pitch easier.
const LEVERAGE_BONUS := 0.25

signal sources_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const CULTIVATE_COST := 4          ## money (small scale, x MONEY_SCALE)
const UPKEEP := {"contact": 0, "source": 2, "agent": 4}
const MAN_HOURS := {"contact": 2, "source": 3, "agent": 3}
const DEVELOP_PER_MONTH := 30.0
const PROMOTE_MONTHS := 6
const PROMOTE_LOYALTY := 55.0
const EXPOSURE_PER_MONTH := {"source": 4.0, "agent": 7.0}
const REFUSAL_REPORT_CHANCE := 0.4
const DANGLE_CHANCE := 0.15        ## a hostile superpower's service, normally
const DANGLE_CHANCE_FIGHT := 0.45  ## in a tradecraft fight with us
const DANGLE_ACCUSE_CHANCE := 0.25 ## a month: a false accusation against one of ours
const DANGLE_ACCUSE_WEIGHT := 0.4
const MOLE_TIP_CHANCE := 0.15      ## an agent learns of one of their service's sources among us
const MOLE_TIP_WEIGHT := 0.5
const TRUST_LOST := -2
const TRUST_EXFILTRATED := 3
const EXFIL_COST := 10
const EXFIL_DAYS := 14
const TEST_COST := 2
const TEST_DAYS := 30
const EXFIL_EVENT := "source_exfiltrate"
const TEST_EVENT := "source_test"

const MOTIVES := ["money", "ideology", "coercion", "ego"]

var sim: Simulation
var data: DataRegistry
var stations: StationSystem = null
var sections: SectionSystem = null
var opportunities: OpportunitySystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data
	sim.register_handler(EXFIL_EVENT, _on_exfiltrated)
	sim.register_handler(TEST_EVENT, _on_tested)


func _service() -> ServiceState:
	return sim.session.service


func get_source(id: int) -> Dictionary:
	for s in _service().sources:
		if int(s["id"]) == id:
			return s
	return {}


func source_of(character_id: String) -> Dictionary:
	for s in _service().active_sources():
		if s["character_id"] == character_id:
			return s
	return {}


# --- Handlers: who meets the source ------------------------------------------

## How well we can handle people in a country, 0..~1.2: our station's informers
## and our best section there. 0 = nobody to meet them.
func handler_strength(country_id: String) -> float:
	var strength := 0.0
	if stations != null:
		var st := stations.station_in(country_id)
		if not st.is_empty():
			strength += 0.25 + 0.4 * float(st["network"]) / 100.0
	if sections != null:
		var best := 0.0
		for sec: Dictionary in sections.sections_in(country_id):
			if not sections.travelling(sec):
				best = maxf(best, sections.effectiveness(sec, "tradecraft"))
		strength += best
	return minf(strength, 1.2)


# --- Cultivating ----------------------------------------------------------------

func cultivate_cost() -> Dictionary:
	return {"money": CULTIVATE_COST * ServiceState.MONEY_SCALE, "man_hours": MAN_HOURS["contact"], "red_tape": 0}


func cultivate_blocker(c: Character) -> String:
	var world := sim.session.world
	if c == null or c.status != "active":
		return "They are out of reach."
	if c.country_id == world.home_country_id:
		return "Sources are cultivated abroad."
	var country := world.get_country(c.country_id)
	if country != null and c.id == country.leader_id:
		return "Not the head of state."
	if not source_of(c.id).is_empty():
		return "Already our contact."
	if handler_strength(c.country_id) <= 0.0:
		return "We need a station or a section in %s to meet them." % (country.name if country != null else "that country")
	if opportunities != null:
		return opportunities.shortfall({"cost": cultivate_cost()})
	return ""


## Starts cultivating a person abroad. Returns the new contact or {}.
func cultivate(c: Character) -> Dictionary:
	if cultivate_blocker(c) != "":
		return {}
	var cost := cultivate_cost()
	_service().money -= int(cost["money"])
	var s := {
		"id": _service().new_source_id(), "character_id": c.id, "country_id": c.country_id,
		"rank": "contact", "motive": best_motive(c), "since": sim.session.tick, "progress": 0.0,
		"loyalty": 50.0, "exposure": 0.0, "status": "active", "dangle": false, "dangle_by": "",
		"dangle_known": false, "confirmed": 0, "refuted": 0, "man_hours": int(MAN_HOURS["contact"]),
		"months": 0, "log": [],
	}
	_service().sources.append(s)
	_log(s, "Cultivation begun.")
	resources_changed.emit()
	sources_changed.emit()
	return s


## MICE: what would move this person most (hidden truth; the pitch uses it).
func motive_scores(c: Character) -> Dictionary:
	var money := c.get_attribute("bribe_susceptibility") / 100.0
	for t in ["greedy", "gambler", "corrupt"]:
		if c.has_trait(t):
			money += 0.2
	var coercion := c.get_attribute("blackmail_vulnerability") / 100.0
	var ego := 0.0
	for t in ["vain", "ambitious", "arrogant"]:
		if c.has_trait(t):
			ego += 0.3
	var ideology := (100.0 - c.get_attribute("loyalty_to_regime")) / 100.0 * 0.8
	if c.has_trait("idealist"):
		ideology += 0.3
	return {"money": money, "ideology": ideology, "coercion": coercion, "ego": ego}


func best_motive(c: Character) -> String:
	var scores := motive_scores(c)
	var best := "money"
	for m in MOTIVES:
		if float(scores[m]) > float(scores[best]):
			best = m
	return best


func pitch_chance(c: Character) -> float:
	var score := float(motive_scores(c)[best_motive(c)])
	var leverage := LEVERAGE_BONUS if _service().evidence.has(c.id) else 0.0
	var base := 0.1 + 0.6 * minf(score, 1.0) + leverage - c.get_attribute("recruit_difficulty") / 250.0
	return clampf(base * sim.session.mod("source_mult", 1.0), 0.05, 0.85)


# --- Monthly life of a source ---------------------------------------------------

func on_month(_sim: Simulation) -> void:
	for s in _service().active_sources():
		_monthly(s)
	sources_changed.emit()


func _monthly(s: Dictionary) -> void:
	var c := sim.session.world.get_character(s["character_id"])
	if c == null or c.status != "active":
		_end(s, "lost", "Gone: they are out of reach.")
		return
	s["months"] = int(s["months"]) + 1
	var handler := handler_strength(s["country_id"])
	if handler <= 0.0:
		s["loyalty"] = float(s["loyalty"]) - 10.0
		_log(s, "Nobody to meet them this month.")
	# Pay.
	var pay := int(UPKEEP[s["rank"]]) * ServiceState.MONEY_SCALE * (2 if s["motive"] == "money" else 1)
	if pay > 0:
		if _service().money >= pay:
			_service().money -= pay
		else:
			s["loyalty"] = float(s["loyalty"]) - 15.0
			_log(s, "Unpaid this month.")
	if s["rank"] == "contact":
		s["progress"] = float(s["progress"]) + DEVELOP_PER_MONTH * maxf(handler, 0.2) * Attention.factor(sim.session)
		if float(s["progress"]) >= 100.0:
			_pitch(s, c)
		return
	# Loyalty drifts with the motive.
	match str(s["motive"]):
		"coercion":
			s["loyalty"] = float(s["loyalty"]) - 3.0
		"ideology":
			s["loyalty"] = float(s["loyalty"]) + 1.5
		"ego":
			s["loyalty"] = float(s["loyalty"]) + (1.0 if s["rank"] == "agent" else -1.0)
	s["loyalty"] = clampf(float(s["loyalty"]), 0.0, 100.0)
	if float(s["loyalty"]) < 15.0 and not s["dangle"]:
		_quits(s, c)
		return
	# Exposure (a dangle is protected by its own service).
	if not s["dangle"]:
		var host := sim.session.world.get_country(s["country_id"])
		var security := float(host.counterintel_strength) if host != null else 50.0
		s["exposure"] = float(s["exposure"]) + float(EXPOSURE_PER_MONTH[s["rank"]]) * (security / 50.0) * (1.4 - minf(handler, 1.0)) * (2.0 - Attention.factor(sim.session))
		if float(s["exposure"]) >= 100.0:
			_arrested(s, c)
			return
	# Promotion.
	if s["rank"] == "source" and int(s["months"]) >= PROMOTE_MONTHS and float(s["loyalty"]) >= PROMOTE_LOYALTY:
		s["rank"] = "agent"
		s["man_hours"] = int(MAN_HOURS["agent"])
		_log(s, "Now an agent in place, with deeper access.")
	_produce(s, c, 1 if s["rank"] == "source" else 2)


func _pitch(s: Dictionary, c: Character) -> void:
	var rng := sim.session.rng
	var country := sim.session.world.get_country(c.country_id)
	# A hostile service may let us recruit one of its own people.
	var dangle_chance := 0.0
	if opportunities != null and opportunities.in_fight(c.country_id):
		dangle_chance = DANGLE_CHANCE_FIGHT
	elif country != null and country.is_superpower and country.bloc != sim.session.world.home_country().bloc:
		dangle_chance = DANGLE_CHANCE
	if rng.chance(dangle_chance):
		s["dangle"] = true
		s["dangle_by"] = c.country_id
		_promote_to_source(s, c)
		return
	if rng.chance(pitch_chance(c)):
		_promote_to_source(s, c)
		return
	_log(s, "The pitch was refused.")
	var report := _source_report(s, c, "Pitch refused: " + c.display_name(), "REFUSED")
	if rng.chance(REFUSAL_REPORT_CHANCE) and opportunities != null:
		opportunities.start_fight(c.country_id, 90, "a failed recruitment pitch in %s" % country.name)
		report["body"] = "%s turned down our officers and, it seems, reported the approach to the %s security service." % [c.display_name(), country.adjective]
	else:
		report["body"] = "%s turned down our officers. They do not seem to have told anyone." % c.display_name()
	_end(s, "dropped", "Refused.")
	report_received.emit(report)


func _promote_to_source(s: Dictionary, c: Character) -> void:
	s["rank"] = "source"
	s["man_hours"] = int(MAN_HOURS["source"])
	s["months"] = 0
	s["loyalty"] = 55.0 if s["motive"] != "coercion" else 40.0
	_log(s, "Accepted the pitch (%s)." % motive_words(str(s["motive"])))
	var report := _source_report(s, c, "New source: " + c.display_name(), "RECRUITED")
	report["body"] = "%s has agreed to work for us. What moved them: %s." % [c.display_name(), motive_words(str(s["motive"]))]
	report_received.emit(report)


## A month's product: observations on people in the source's circle. Honest
## sources err by chance; a dangle lies on purpose.
func _produce(s: Dictionary, c: Character, count: int) -> void:
	var session := sim.session
	var rng := session.rng
	var circle := session.world.characters_in(s["country_id"]).filter(func(x: Character) -> bool:
		return x.status == "active" and x.id != c.id and x.role != "section_chief")
	if circle.is_empty():
		return
	var target: Character = rng.pick(circle)
	var attrs := data.get_all("character_attributes").filter(func(a: Dictionary) -> bool: return target.has_attribute(str(a["id"])))
	if attrs.is_empty():
		return
	var quality := 0.6 + (0.4 if s["rank"] == "agent" else 0.0)
	var observed: Array[String] = []
	var falsehoods: Array = []
	var digits: Array[int] = []
	for i in count + 1:
		var attribute: Dictionary = rng.pick(attrs)
		var truth := float(target.get_attribute(str(attribute["id"])))
		var sd := OpportunitySystem.noise_sd(attribute) / quality * session.mod("noise_mult", 1.0)
		var value := truth + rng.rand_normal(0.0, sd)
		if s["dangle"]:
			value = float(attribute["min"]) + float(attribute["max"]) - truth + rng.rand_normal(0.0, sd * 0.3)
			falsehoods.append([target.id, str(attribute["id"]), value, sd])
		digits.append(_credibility(target.id, attribute, value))
		session.knowledge.observe(target.id, attribute, value, sd)
		observed.append(str(attribute["name"]))
	var report := _source_report(s, c, "Source %s: %s" % [codename(s), target.display_name()], "")
	report["character_id"] = target.id
	report["grade"] = "%s%d" % [reliability_letter(s), digits.max()]
	report["falsehoods"] = falsehoods
	if s["dangle"]:
		report["planted"] = true
		report["planted_by"] = str(s["dangle_by"])
	report["body"] = "Source: %s, %s (graded %s).\nObservations on: %s." % [codename(s), rank_words(str(s["rank"])), report["grade"], ", ".join(observed)]
	report_received.emit(report)
	# An agent may hear of their service's own sources among us; a dangle invents one.
	if s["rank"] == "agent" and not s["dangle"] and rng.chance(MOLE_TIP_CHANCE):
		_mole_tip(s, c)
	elif s["dangle"] and rng.chance(DANGLE_ACCUSE_CHANCE):
		_false_accusation(s, c)


## 2: agrees with what we know; 4: contradicts it; 6: nothing to compare with.
func _credibility(character_id: String, attribute: Dictionary, value: float) -> int:
	var e := sim.session.knowledge.get_estimate(character_id, attribute)
	var p := Knowledge.prior(attribute)
	if float(e["sd"]) > sqrt(float(p[1])) * 0.8:
		return 6
	return 2 if absf(float(e["mean"]) - value) <= 2.0 * float(e["sd"]) + 5.0 else 4


func _mole_tip(s: Dictionary, c: Character) -> void:
	var knowledge := sim.session.knowledge
	for other in sim.session.world.characters_in(sim.session.world.home_country_id):
		if other.status == "active" and other.secret_employer == s["country_id"] and knowledge.suspicion(other.id, "foreign_agent") < 0.7:
			var report := _source_report(s, c, "Source %s: a source among us" % codename(s), "")
			report["character_id"] = other.id
			report["grade"] = "%s3" % reliability_letter(s)
			report["body"] = "Our agent %s reports that their service runs %s." % [codename(s), other.display_name()]
			knowledge.add_suspicion(other.id, "foreign_agent", MOLE_TIP_WEIGHT, report["id"], str(s["country_id"]))
			report_received.emit(report)
			return


func _false_accusation(s: Dictionary, c: Character) -> void:
	var knowledge := sim.session.knowledge
	var loyal := sim.session.world.characters_in(sim.session.world.home_country_id).filter(func(x: Character) -> bool:
		return x.status == "active" and x.secret_employer == "" and x.role in ["minister", "general", "police_chief", "intelligence_officer"])
	if loyal.is_empty():
		return
	var victim: Character = sim.session.rng.pick(loyal)
	var report := _source_report(s, c, "Source %s: a source among us" % codename(s), "")
	report["character_id"] = victim.id
	report["grade"] = "%s3" % reliability_letter(s)
	report["planted"] = true
	report["planted_by"] = str(s["dangle_by"])
	report["body"] = "Our source %s reports that their service runs %s." % [codename(s), victim.display_name()]
	knowledge.add_suspicion(victim.id, "foreign_agent", DANGLE_ACCUSE_WEIGHT, report["id"], str(s["country_id"]))
	report_received.emit(report)


func _quits(s: Dictionary, c: Character) -> void:
	var report := _source_report(s, c, "Source lost: " + codename(s), "QUIT")
	report["body"] = "%s no longer comes to meetings. Unhappy with how we treated them, they have broken off contact." % c.display_name()
	if sim.session.rng.chance(0.3) and opportunities != null:
		opportunities.start_fight(c.country_id, 120, "a source of ours who went to their security service")
		report["body"] += " We fear they have told their security service."
	_end(s, "quit", "Broke off contact.")
	report_received.emit(report)


func _arrested(s: Dictionary, c: Character) -> void:
	var country := sim.session.world.get_country(c.country_id)
	c.status = "arrested"
	CaptiveSystem.lost_abroad(sim.session.service, c.id, c.country_id, sim.session.tick, "source")
	_change_trust(TRUST_LOST)
	if opportunities != null:
		opportunities.start_fight(c.country_id, 180, "catching our source %s" % c.display_name())
	var report := _source_report(s, c, "Source arrested: " + c.display_name(), "LOST")
	report["kind"] = "news"
	report["map_index"] = country.map_index if country != null else -1
	report["body"] = "The %s security service has arrested %s, our %s. The government is displeased." % [country.adjective if country != null else "", c.display_name(), rank_words(str(s["rank"]))]
	_end(s, "lost", "Arrested by their security service.")
	report_received.emit(report)


# --- Ways out ------------------------------------------------------------------

func exfil_cost() -> Dictionary:
	return {"money": EXFIL_COST * ServiceState.MONEY_SCALE, "man_hours": 0, "red_tape": 0}


func exit_blocker(s: Dictionary, how: String) -> String:
	if s.is_empty() or s["status"] != "active":
		return "Not one of our sources."
	if s.get("busy", "") != "":
		return "Already under way."
	if how == "exfiltrate":
		if s["rank"] == "contact":
			return "Only sources and agents can be brought out."
		if handler_strength(s["country_id"]) <= 0.0:
			return "Nobody there to bring them out."
		if _service().money < int(exfil_cost()["money"]):
			return "Not enough money."
	if how == "burn" and s["rank"] == "contact":
		return "A contact has nothing to burn."
	return ""


## Brings a source home. Takes two weeks; may fail if they are already watched.
func exfiltrate(source_id: int) -> bool:
	var s := get_source(source_id)
	if exit_blocker(s, "exfiltrate") != "":
		return false
	_service().money -= int(exfil_cost()["money"])
	s["busy"] = "exfiltrate"
	_log(s, "Exfiltration under way.")
	sim.schedule_in(EXFIL_DAYS * GameSession.HOURS_PER_DAY, EXFIL_EVENT, {"source_id": source_id})
	resources_changed.emit()
	sources_changed.emit()
	return true


func exfil_chance(s: Dictionary) -> float:
	return clampf(0.9 - float(s["exposure"]) / 200.0 + 0.1 * handler_strength(s["country_id"]), 0.2, 0.95)


func _on_exfiltrated(event: Dictionary) -> void:
	var s := get_source(int(event["data"]["source_id"]))
	if s.is_empty() or s["status"] != "active":
		return
	s.erase("busy")
	var c := sim.session.world.get_character(s["character_id"])
	if c == null or c.status != "active":
		return
	if s["dangle"] or sim.session.rng.chance(exfil_chance(s)):
		c.status = "resettled"
		_change_trust(TRUST_EXFILTRATED if s["rank"] == "agent" else 1)
		var report := _source_report(s, c, "Brought out: " + c.display_name(), "EXFILTRATED")
		report["body"] = "%s is safe on our soil. The debriefing has begun." % c.display_name()
		report_received.emit(report)
		for i in 3:
			_produce(s, c, 2)
		_end(s, "exfiltrated", "Brought home.")
	else:
		_arrested(s, c)


## Ends the contact. A resentful source may report us.
func drop(source_id: int) -> void:
	var s := get_source(source_id)
	if exit_blocker(s, "drop") != "":
		return
	var c := sim.session.world.get_character(s["character_id"])
	if float(s["loyalty"]) < 40.0 and sim.session.rng.chance(0.25) and opportunities != null and c != null:
		opportunities.start_fight(c.country_id, 90, "a source we dropped, who went to their security service")
	_end(s, "dropped", "Dropped.")


## One last reckless haul: everything they can reach, then they are lost.
func burn(source_id: int) -> void:
	var s := get_source(source_id)
	if exit_blocker(s, "burn") != "":
		return
	var c := sim.session.world.get_character(s["character_id"])
	if c == null:
		return
	for i in 4:
		_produce(s, c, 2)
	var circle := sim.session.world.characters_in(s["country_id"]).filter(func(x: Character) -> bool: return x.status == "active" and x.id != c.id)
	for i in mini(2, circle.size()):
		var target: Character = sim.session.rng.pick(circle)
		for t in target.trait_ids:
			if str(data.get_entry("traits", t).get("visibility", "public")) != "public" and not s["dangle"]:
				sim.session.knowledge.learn_trait(target.id, t)
	if not s["dangle"]:
		c.status = "arrested"
		if opportunities != null:
			opportunities.start_fight(c.country_id, 180, "the reckless last haul of our source %s" % c.display_name())
	_end(s, "burned", "Burned: one last haul, then lost.")


# --- Testing a source: the barium meal -----------------------------------------

func test_cost() -> Dictionary:
	return {"money": TEST_COST * ServiceState.MONEY_SCALE, "man_hours": 0, "red_tape": 0}


func test_blocker(s: Dictionary) -> String:
	if s.is_empty() or s["status"] != "active" or s["rank"] == "contact":
		return "Only sources and agents can be tested."
	if s.get("busy", "") != "":
		return "Already under way."
	if s["dangle_known"]:
		return "We already know whose they are."
	if _service().money < int(test_cost()["money"]):
		return "Not enough money."
	return ""


## Feeds a unique, harmless false detail only to this source, then listens for
## it on the other side.
func test_source(source_id: int) -> bool:
	var s := get_source(source_id)
	if test_blocker(s) != "":
		return false
	_service().money -= int(test_cost()["money"])
	s["busy"] = "test"
	_log(s, "Fed a marked detail (a barium meal).")
	sim.schedule_in(TEST_DAYS * GameSession.HOURS_PER_DAY, TEST_EVENT, {"source_id": source_id})
	resources_changed.emit()
	sources_changed.emit()
	return true


func _on_tested(event: Dictionary) -> void:
	var s := get_source(int(event["data"]["source_id"]))
	if s.is_empty() or s["status"] != "active":
		return
	s.erase("busy")
	var c := sim.session.world.get_character(s["character_id"])
	if s["dangle"]:
		var country := sim.session.world.get_country(str(s["dangle_by"]))
		var report := _source_report(s, c, "Barium meal: source %s" % codename(s), "THEIRS")
		report["body"] = "The detail we fed only to %s has come back to us from the %s service. The source is theirs, and has been all along. Every report from it is struck from the files." % [codename(s), country.adjective if country != null else "other"]
		report_received.emit(report)
		expose_dangle(s)
	else:
		s["confirmed"] = int(s["confirmed"]) + 2
		var report := _source_report(s, c, "Barium meal: source %s" % codename(s), "CLEAN")
		report["body"] = "The detail we fed only to %s never surfaced anywhere. The source looks genuine." % codename(s)
		report_received.emit(report)
	sources_changed.emit()


## A dangle is found out: attribute it, strike its reports, take back its lies.
func expose_dangle(s: Dictionary) -> void:
	if s["dangle_known"]:
		return
	s["dangle_known"] = true
	s["refuted"] = int(s["refuted"]) + 1
	var knowledge := sim.session.knowledge
	for r in knowledge.reports:
		if int(r.get("source_id", 0)) != int(s["id"]) or r.get("discredited", false):
			continue
		for f in r.get("falsehoods", []):
			var attribute := data.get_entry("character_attributes", str(f[1]))
			if not attribute.is_empty():
				knowledge.unobserve(str(f[0]), attribute, float(f[2]), float(f[3]))
		knowledge.discredit(int(r["id"]))
	_log(s, "Found out: a plant of the other side.")
	_end(s, "dropped", "Contact ended: theirs all along.")


## ActionSystem tells us when one of our sources' reports was re-examined.
func on_reexamined(report: Dictionary, planted: bool) -> void:
	var s := get_source(int(report.get("source_id", 0)))
	if s.is_empty():
		return
	if planted:
		expose_dangle(s)
	else:
		s["confirmed"] = int(s["confirmed"]) + 1
	sources_changed.emit()


# --- Words ---------------------------------------------------------------------

## The Admiralty reliability letter, as the service believes it.
static func reliability_letter(s: Dictionary) -> String:
	var ok := int(s["confirmed"])
	var bad := int(s["refuted"])
	if bad >= 2:
		return "E"
	if bad == 1:
		return "D"
	if ok >= 5:
		return "A"
	if ok >= 3:
		return "B"
	if ok >= 1:
		return "C"
	return "F"


static func reliability_words(s: Dictionary) -> String:
	return {"A": "completely reliable", "B": "usually reliable", "C": "fairly reliable", "D": "not usually reliable",
			"E": "unreliable", "F": "reliability cannot be judged"}[reliability_letter(s)]


static func rank_words(rank: String) -> String:
	return {"contact": "a contact being cultivated", "source": "a source", "agent": "an agent in place"}.get(rank, rank)


static func motive_words(motive: String) -> String:
	return {"money": "money", "ideology": "conviction", "coercion": "pressure (we hold something over them)", "ego": "pride: they want to matter"}.get(motive, motive)


static func exposure_words(exposure: float) -> String:
	if exposure < 25.0:
		return "unsuspected"
	if exposure < 50.0:
		return "perhaps noticed"
	if exposure < 75.0:
		return "probably watched"
	return "in danger"


## A codename from the source's number, stable for the whole game.
static func codename(s: Dictionary) -> String:
	const NAMES := ["HERON", "LANTERN", "BIRCH", "COPPER", "WREN", "MILLSTONE", "ORCHARD", "FERRY", "SLATE", "THISTLE",
			"QUARRY", "LINDEN", "MARLIN", "TALLOW", "BRAMBLE", "CINDER", "HARBOUR", "KESTREL", "PEWTER", "RUSHLIGHT"]
	var id := int(s["id"])
	var name: String = NAMES[(id - 1) % NAMES.size()]
	return name if id <= NAMES.size() else "%s-%d" % [name, (id - 1) / NAMES.size() + 1]


# --- Helpers -----------------------------------------------------------------

func _end(s: Dictionary, status: String, text: String) -> void:
	s["status"] = status
	s.erase("busy")
	_log(s, text)
	resources_changed.emit()
	sources_changed.emit()


func _log(s: Dictionary, text: String) -> void:
	s["log"].append({"tick": sim.session.tick, "text": text})


func _source_report(s: Dictionary, c: Character, title: String, stamp: String) -> Dictionary:
	return sim.session.knowledge.add_report(sim.session.tick, c.id if c != null else "", title, "",
			{"kind": "intel" if stamp == "" else "order", "stamp": stamp, "source_id": int(s["id"])})


func _change_trust(amount: int) -> void:
	sim.session.service.trust = clampi(sim.session.service.trust + amount, 0, 100)
