class_name AgendaSystem
extends RefCounted
## The government's agenda for the service (GDD section 2.1).
##
## A new agenda is set when the game starts (later also when a government falls)
## and after every review. It has a few priorities (data/agenda_priorities.json),
## chosen to fit the regime and the leader's character, each with objectives the
## service can actually meet:
##   report_on       file reports on N different people of certain roles
##   assess          be at least "probably" sure about one attribute of a person
##   uncover_secret  discover N secret traits among people of certain roles
##   follow_signs    follow up N signs of certain kinds (conspiracy, foreign agent...)
## Every REVIEW_DAYS the government reviews the service: met objectives raise
## trust, missed ones lower it. Trust sets the next money and the monthly warrants. Too
## little trust and the Director is dismissed, which ends the run.

signal agenda_set(agenda: Dictionary)
signal review_completed(review: Dictionary)
signal dismissed(reason: String)
## The government asks for something specific; the opportunity system turns it
## into a lead ("government_brief") so the objective can actually be worked on.
signal brief_requested(target_id: String, attribute_id: String)

## Set by GameState: need shapes the budget, a friend in government softens reviews.
var politics: PoliticsSystem = null
## Set by GameState: the national aims are judged at each review too.
var aims: AimsSystem = null

const REVIEW_EVENT := "agenda_review"
const REVIEW_DAYS := 120
const PRIORITIES_PER_AGENDA := 2
const OBJECTIVES_PER_PRIORITY := 2
## An "assess" objective is met at this confidence: between "possibly" (0.40)
## and "probably" (0.63) in Kent's words. Tuned so that two or three relevant
## leads are enough in a four-month term.
const CONFIDENT := 0.5
const TRUST_PER_MET := 5
const TRUST_PER_MISSED := 6
const TRUST_ALL_MET_BONUS := 3
const DISMISSAL_TRUST := 15
## Money granted at a review at trust 50 (more with more trust, less with less).
const BASE_BUDGET := 60
## Rising expectations: after every N reviews, objectives ask for one more,
## up to a maximum. {objective type: [reviews per step, max extra]}
const EXPECTATIONS := {"report_on": [3, 2], "uncover_secret": [4, 1], "follow_signs": [4, 1]}

var sim: Simulation
var data: DataRegistry


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data
	sim.register_handler(REVIEW_EVENT, func(_event: Dictionary) -> void: review())


# --- Setting the agenda ------------------------------------------------------

func start_new_agenda() -> Dictionary:
	var session := sim.session
	var home := session.world.home_country()
	var leader := session.world.get_character(home.leader_id)
	var candidates: Array = data.get_all("agenda_priorities")
	var chosen: Array = []
	while chosen.size() < PRIORITIES_PER_AGENDA and not candidates.is_empty():
		var weights: Array = candidates.map(func(p: Dictionary) -> float: return _priority_weight(p, home, leader))
		var pick: Dictionary = session.rng.weighted_pick(candidates, weights)
		chosen.append(pick)
		candidates.erase(pick)

	var objectives: Array = []
	var next_id := 1
	for priority in chosen:
		var pool: Array = priority.get("objectives", []).duplicate()
		session.rng.shuffle(pool)
		var taken := 0
		for spec in pool:
			if taken >= OBJECTIVES_PER_PRIORITY:
				break
			var objective := _make_objective(spec, str(priority["id"]), next_id)
			if not objective.is_empty():
				objectives.append(objective)
				next_id += 1
				taken += 1

	var agenda := {
		"started": session.tick,
		"review": session.tick + REVIEW_DAYS * GameSession.HOURS_PER_DAY,
		"priorities": chosen.map(func(p: Dictionary) -> String: return p["id"]),
		"objectives": objectives,
	}
	var old_event := int(session.service.agenda.get("review_event", 0))
	if old_event > 0:
		session.scheduler.cancel(old_event)
	agenda["review_event"] = sim.schedule_in(REVIEW_DAYS * GameSession.HOURS_PER_DAY, REVIEW_EVENT)
	session.service.agenda = agenda
	agenda_set.emit(agenda)
	for objective in objectives:
		if objective["type"] == "assess":
			brief_requested.emit(objective["target_id"], objective["attribute"])
	return agenda


func _priority_weight(priority: Dictionary, home: Country, leader: Character) -> float:
	var weight := float(priority.get("base_weight", 1))
	weight += float(priority.get("regime_weights", {}).get(home.regime_type, 0))
	if leader != null:
		var trait_weights: Dictionary = priority.get("leader_trait_weights", {})
		for trait_id in leader.trait_ids:
			weight += float(trait_weights.get(trait_id, 0))
	return weight


## Turns an objective spec into a concrete objective, or {} if impossible
## (e.g. nobody to assess).
func _make_objective(spec: Dictionary, priority_id: String, id: int) -> Dictionary:
	var extra := 0
	if EXPECTATIONS.has(str(spec["type"])):
		var rule: Array = EXPECTATIONS[str(spec["type"])]
		extra = mini(sim.session.service.reviews.size() / int(rule[0]), int(rule[1]))
	var objective := {
		"id": id, "priority": priority_id, "type": str(spec["type"]),
		"roles": spec.get("roles", []).duplicate(), "scope": str(spec.get("scope", "home")),
		"count": int(spec.get("count", 1)) + extra, "attribute": str(spec.get("attribute", "")),
		"signs": spec.get("signs", []).duplicate(),
		"target_id": "",
	}
	var target_name := ""
	if objective["type"] == "assess":
		var people := matching_people(objective)
		if people.is_empty():
			return {}
		var target: Character = sim.session.rng.pick(people)
		objective["target_id"] = target.id
		objective["count"] = 1
		target_name = target.display_name()
	objective["text"] = _plural(str(spec.get("text", "")).replace("{count}", str(objective["count"])).replace("{target}", target_name), int(objective["count"]))
	return objective


## "Uncover 1 secret(s)" -> "Uncover a secret"; "Uncover 2 secret(s)" -> "Uncover 2 secrets".
static func _plural(text: String, count: int) -> String:
	if count == 1:
		return text.replace("1 secret(s)", "a secret").replace("1 sign(s)", "a sign").replace("(s)", "")
	return text.replace("(s)", "s")


## Active people (not the player) who match an objective's roles and scope.
func matching_people(objective: Dictionary) -> Array:
	var world := sim.session.world
	var result: Array = []
	for c: Character in world.characters.values():
		if c.id == world.player_character_id or c.status != "active":
			continue
		if not objective["roles"].is_empty() and not objective["roles"].has(c.role):
			continue
		var is_home := c.country_id == world.home_country_id
		if (objective["scope"] == "home" and not is_home) or (objective["scope"] == "foreign" and is_home):
			continue
		result.append(c)
	return result


# --- Progress ----------------------------------------------------------------

## [achieved, needed] for an objective of the current agenda.
func progress(objective: Dictionary) -> Array[int]:
	var session := sim.session
	var started := int(session.service.agenda.get("started", 0))
	var needed := int(objective["count"])
	match objective["type"]:
		"assess":
			var attribute := data.get_entry("character_attributes", objective["attribute"])
			var sure := session.knowledge.confidence(objective["target_id"], attribute) >= CONFIDENT
			return [1 if sure else 0, 1]
		"follow_signs":
			var followed := 0
			for r in session.knowledge.reports:
				if r.get("kind", "intel") == "intel" and int(r["tick"]) >= started and objective.get("signs", []).has(r.get("sign", "")):
					followed += 1
			return [mini(followed, needed), needed]
		"report_on", "uncover_secret":
			var eligible := {}
			for c in matching_people(objective):
				eligible[c.id] = true
			var people := {}
			var secrets := 0
			for r in session.knowledge.reports:
				if r.get("kind", "intel") != "intel" or int(r["tick"]) < started or not eligible.has(r["character_id"]):
					continue
				people[r["character_id"]] = true
				secrets += r.get("discovered", []).size() + (1 if r.get("confirmed", false) else 0)
			var achieved := people.size() if objective["type"] == "report_on" else secrets
			return [mini(achieved, needed), needed]
	return [0, needed]


## Is this person relevant to an objective of the current agenda that is not
## met yet? The service looks harder where the government wants it to, so
## leads about such people come up more often.
## Cached for the current hour: who the unmet objectives are about.
var _interest_tick := -1
var _interest_ids := {}


func is_of_interest(c: Character) -> bool:
	if _interest_tick != sim.session.tick:
		_interest_tick = sim.session.tick
		_interest_ids.clear()
		for objective in sim.session.service.agenda.get("objectives", []):
			if is_met(objective):
				continue
			if objective["type"] == "assess":
				_interest_ids[str(objective["target_id"])] = true
			else:
				for person in matching_people(objective):
					_interest_ids[person.id] = true
	return _interest_ids.has(c.id)


func is_met(objective: Dictionary) -> bool:
	var p := progress(objective)
	return p[0] >= p[1]


# --- The review --------------------------------------------------------------

func review() -> Dictionary:
	var session := sim.session
	var service := session.service
	var met: Array[String] = []
	var missed: Array[String] = []
	for objective in service.agenda.get("objectives", []):
		(met if is_met(objective) else missed).append(str(objective["text"]))

	var change := met.size() * TRUST_PER_MET - missed.size() * TRUST_PER_MISSED
	var cushion := politics.review_cushion(missed.size()) if politics != null else 0
	change += cushion
	if missed.is_empty() and not met.is_empty():
		change += TRUST_ALL_MET_BONUS
	var aim_lines: Array = []
	if aims != null:
		var aim_result := aims.check()
		change += int(aim_result["change"])
		aim_lines = aim_result["lines"]
	service.trust = clampi(service.trust + change, 0, 100)
	var need_factor := politics.budget_factor() if politics != null else 1.0
	var money := roundi(BASE_BUDGET * ServiceState.MONEY_SCALE * (0.5 + service.trust / 100.0) * need_factor * maxf(session.mod("budget_mult", 1.0), 0.3))

	var lines: Array[String] = ["The government has reviewed the service's work."]
	for text in met:
		lines.append("Achieved: %s." % text)
	for text in missed:
		lines.append("Not achieved: %s." % text)
	for text in aim_lines:
		lines.append(str(text))
	if cushion > 0:
		lines.append("%s spoke up for the service." % politics.friend_in_government().display_name())
	if change > 0:
		lines.append("The government's confidence in the service has grown.")
	elif change < 0:
		lines.append("The government's confidence in the service has weakened.")
	else:
		lines.append("The government's confidence in the service is unchanged.")

	var dismissed_now := service.trust < DISMISSAL_TRUST
	if dismissed_now:
		lines.append("The government has lost confidence in the Director, who is dismissed.")
	else:
		service.money += money
		if politics != null:
			lines.append("On the budget, %s." % PoliticsSystem.need_words(service.need))
		lines.append("New allocation: %.2fM in funds. Warrants for work at home are granted at the start of each month, more of them the more the government trusts the service." % (money / 1000.0))

	var leader_id := session.world.home_country().leader_id
	session.knowledge.add_report(session.tick, leader_id, "Government review", "\n".join(lines), {"kind": "review"})
	var review_record := {
		"tick": session.tick, "met": met.size(), "missed": missed.size(), "trust_change": change,
		"trust": service.trust, "money": 0 if dismissed_now else money,
		"red_tape": 0, "text": "\n".join(lines),
	}
	service.reviews.append(review_record)
	review_completed.emit(review_record)

	if dismissed_now:
		# The agency goes on with a new chief (AgencySystem); the new chief gets a new agenda.
		dismissed.emit("The government lost confidence in the Director.")
	else:
		start_new_agenda()
	return review_record
