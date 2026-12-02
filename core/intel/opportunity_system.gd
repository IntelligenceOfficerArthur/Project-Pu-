class_name OpportunitySystem
extends RefCounted
## The service does not choose missions from a menu: opportunities come to it
## (GDD sections 2.3 and 8.0).
##
## Where leads come from:
## - SIGNS OF REAL ACTIVITY: when an actor's plan leaves a trace (night meetings,
##   embassy contact, unusual payments...), the service may notice it and get a
##   lead about that person (on_trace).
## - NOISE: leads appear at random too, about innocent people as well; the same
##   sign can have a harmless explanation (generate_random).
## - PLANTS: hostile foreign services feed false leads that point at loyal
##   people, to waste the service's resources or turn it on the innocent.
## - FOLLOW-UPS: what one lead finds opens the next (watch the meeting place, tap
##   the line, follow the money).
##
## Following a lead costs money, red tape and man-hours, and carries a RISK: the
## source can be caught, the target alerted (they lie low), and intrusive work at
## home can become a press scandal.
##
## A lead's result is decided by the hidden truth at the moment it reports, not
## by how the lead came about. Results build SUSPICIONS (Knowledge) that can be
## right or wrong.

signal opportunity_added(opportunity: Dictionary)
signal opportunity_expired(opportunity: Dictionary)
signal report_received(report: Dictionary)
## Money, red tape, man-hours or trust changed.
signal resources_changed()
## A tradecraft fight with this country's service has just begun.
signal fight_started(country_id: String)

const COMPLETE_EVENT := "opportunity_complete"
## Lower since world events and case files (StorySystem) also bring work.
const DAILY_CHANCE := 0.3
const MAX_OPEN := 7
## Signs of real activity may exceed MAX_OPEN by this much.
const MAX_OPEN_WITH_SIGNS := 10
const TRIGGER_TRAIT_WEIGHT := 3.0
## Weight bonus for people the current agenda is about (see AgendaSystem).
const AGENDA_INTEREST_WEIGHT := 6.0
## Noise of one observation, from hard-to-observe to easy-to-observe attributes.
const WORST_SD := 30.0
const BEST_SD := 6.0

## Noticing traces: chance = trace visibility x these factors.
const NOTICE_AGENDA_FACTOR := 1.5
const NOTICE_CAREFUL_FACTOR := 0.5     ## the person is Cunning or Cautious
const NOTICE_ALERTED_FACTOR := 0.3     ## the person knows they are watched
## During a tradecraft fight, the hostile service's monthly chance to plant a
## false lead (none at all outside a fight).
const RETALIATION_PLANT_CHANCE := 0.4

## Following up a sign: how likely a real sign is confirmed (x quality).
const CONFIRM_CHANCE := 0.7
## Evidence weights for suspicions (see Knowledge.suspicion).
const CONFIRM_WEIGHT := 0.5
const MEMBER_WEIGHT := 0.45
const STAGE_WEIGHT := 0.35
const EMPLOYER_WEIGHT := 0.6
const FALSE_POSITIVE_CHANCE := 0.1
const FALSE_POSITIVE_WEIGHT := 0.15
const MEMBER_SPOT_CHANCE := 0.6

## Mishaps.
const RISK_PARANOID_FACTOR := 1.5     ## the person is truly Paranoid or Cunning
const RISK_ALERTED_FACTOR := 1.3
const MAX_RISK := 0.8
const ALERT_DAYS := 90
const SCANDAL_CHANCE := 0.5
const TRUST_SCANDAL := -4

const INNOCENT_EXPLANATIONS := {
	"conspiracy": [
		"The night drives were to a card game among old friends.",
		"{target} has been visiting a lover, not fellow plotters.",
		"It was grumbling, nothing more. No one is organising anything.",
	],
	"foreign_agent": [
		"The contacts were social and cleared with the foreign ministry.",
		"The money comes from an inheritance, which checks out.",
		"The questions were for a harmless newspaper profile.",
	],
	"intrigue": [
		"{target} was preparing a routine report for the cabinet.",
		"The meetings concerned an ordinary ministry matter.",
	],
}

var sim: Simulation
var data: DataRegistry
## Set by GameState; used to steer leads toward the agenda. Optional.
var agenda: AgendaSystem = null
## Set by GameState; signs about a person at home are kept in a case file. Optional.
var story: StorySystem = null
## Set by GameState; stations tie up man-hours and help notice signs. Optional.
var stations: StationSystem = null
## Set by GameState; sections on counter-intelligence help notice signs. Optional.
var sections: SectionSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data
	sim.register_handler(COMPLETE_EVENT, _on_complete)


static func noise_sd(attribute: Dictionary) -> float:
	return lerpf(WORST_SD, BEST_SD, float(attribute.get("observability", 0.5)))


# --- Simulation hooks --------------------------------------------------------

func on_day(_sim: Simulation) -> void:
	_expire_old()
	if _open_count() < MAX_OPEN and sim.session.rng.chance(DAILY_CHANCE):
		generate_random()


func on_month(_sim: Simulation) -> void:
	_plant_leads()
	refill_warrants()


## WARRANTS (red tape): the signatures the government gives the service each
## month for intrusive work at home: taps, searches, surveillance, arrests.
## How many depends on the regime (a democracy gives few), the government's
## confidence, the country and the Director. Unused warrants do not carry
## over. Work abroad needs none.
func warrant_quota() -> int:
	var session := sim.session
	var regime := data.get_entry("regime_types", session.world.home_country().regime_type)
	var quota := int(regime.get("warrants_per_month", 4))
	var trust := session.service.trust
	if trust >= 80:
		quota += 2
	elif trust >= 60:
		quota += 1
	elif trust < 25:
		quota -= 1
	quota += int(session.mod("red_tape"))
	return maxi(quota, 2)


func refill_warrants() -> void:
	sim.session.service.red_tape = warrant_quota()
	resources_changed.emit()


func _open_count() -> int:
	return sim.session.opportunities.with_status(OpportunityBoard.OPEN).size()


func _expire_old() -> void:
	var board := sim.session.opportunities
	for o in board.with_status(OpportunityBoard.OPEN):
		if int(o["expires"]) <= sim.session.tick:
			board.remove(o["id"])
			opportunity_expired.emit(o)


# --- Creating opportunities --------------------------------------------------

## Noise: picks a template and a target at random. Returns the new opportunity or {}.
func generate_random() -> Dictionary:
	var rng := sim.session.rng
	var templates := data.get_all("opportunities")
	var weights: Array = templates.map(func(t: Dictionary) -> float: return float(t.get("weight", 1.0)))
	var template: Dictionary = rng.weighted_pick(templates, weights)
	if template == null or template.is_empty():
		return {}
	var candidates := _candidates(template)
	if candidates.is_empty():
		return {}
	var target_weights: Array = candidates.map(func(c: Character) -> float: return _target_weight(c, template))
	var target: Character = rng.weighted_pick(candidates, target_weights)
	return create(str(template["id"]), target.id)


## An actor left a trace (ActorSystem.trace_left). The service may notice it.
func on_trace(trace: Dictionary) -> void:
	var kind := str(trace["kind"])
	var visibility := float(data.get_entry("traces", kind).get("visibility", 0.0))
	var c := sim.session.world.get_character(str(trace["character_id"]))
	if visibility <= 0.0 or c == null or c.status != "active" or c.id == sim.session.world.player_character_id:
		return
	if int(sim.session.service.buried.get(c.id, -1)) > sim.session.tick:
		return   # a buried case: the service looks the other way
	if _open_count() >= MAX_OPEN_WITH_SIGNS:
		return
	var chance := visibility * sim.session.mod("notice_mult", 1.0)
	if stations != null:   # a station at home has informers listening
		var home_station := stations.station_in(sim.session.world.home_country_id)
		if not home_station.is_empty():
			chance *= 1.0 + float(home_station["network"]) / 100.0
	if sections != null:   # sections on counter-intelligence at home watch for signs
		chance *= 1.0 + 1.5 * sections.ci_cover(sim.session.world.home_country_id)
	if agenda != null and agenda.is_of_interest(c):
		chance *= NOTICE_AGENDA_FACTOR
	if c.has_trait("cunning") or c.has_trait("cautious"):
		chance *= NOTICE_CAREFUL_FACTOR
	if sim.session.actors.is_alerted(c.id, sim.session.tick):
		chance *= NOTICE_ALERTED_FACTOR
	if not sim.session.rng.chance(chance):
		return
	var template := _sign_template_for(kind, c)
	if not template.is_empty():
		var plan: Dictionary = sim.session.actors.plans.get(int(trace["plan_id"]), {})
		create(str(template["id"]), c.id, {"foreign_id": str(plan.get("sponsor_id", ""))})


## A sign found by our own people (a section): a lead of the kind that detects
## this trace, on this person. {} if none fits or one is already open.
func notice_sign(kind: String, character_id: String, foreign_id: String = "") -> Dictionary:
	var c := sim.session.world.get_character(character_id)
	if c == null or c.status != "active" or _open_count() >= MAX_OPEN_WITH_SIGNS:
		return {}
	var template := _sign_template_for(kind, c)
	if template.is_empty():
		return {}
	return create(str(template["id"]), c.id, {"foreign_id": foreign_id})


## A sign template (not a follow-up) that detects this trace kind.
func _sign_template_for(kind: String, c: Character) -> Dictionary:
	var options: Array = []
	var weights: Array = []
	for t in data.get_all("opportunities"):
		if float(t.get("weight", 0)) > 0.0 and t.get("trace", []).has(kind) \
				and not sim.session.opportunities.has_open_on(c.id, str(t["id"])):
			options.append(t)
			weights.append(float(t["weight"]))
	var picked: Variant = sim.session.rng.weighted_pick(options, weights)
	return picked if picked != null else {}


## A TRADECRAFT FIGHT: when we hurt a foreign service (took its agent, ran an
## aggressive station in its country) or it hurt us (rolled up our station), it
## turns on us for a while, and only then does it plant false leads. Planting
## is a weapon of such fights, not an everyday occurrence.
## (State: ActorState.retaliation, country id -> tick the fight ends.)
func start_fight(country_id: String, days: int, reason: String) -> void:
	var session := sim.session
	var country := session.world.get_country(country_id)
	if country == null or country_id == session.world.home_country_id:
		return
	var was := in_fight(country_id)
	session.actors.retaliation[country_id] = maxi(int(session.actors.retaliation.get(country_id, 0)),
			session.tick + days * GameSession.HOURS_PER_DAY)
	if not was:
		fight_started.emit(country_id)
		var report := session.knowledge.add_report(session.tick, "", "The %s service moves against us" % country.adjective,
				"Counter-intelligence assessment: after %s, the %s service has turned its attention to us. Expect provocations and false trails for some months; treat new signs with care." % [reason, country.adjective],
				{"kind": "order", "stamp": "WARNING"})
		report_received.emit(report)


func in_fight(country_id: String) -> bool:
	return int(sim.session.actors.retaliation.get(country_id, -1)) > sim.session.tick


## Services in a tradecraft fight with us plant false leads pointing at loyal,
## important people.
func _plant_leads() -> void:
	var world := sim.session.world
	var home := world.home_country()
	var sign_templates := data.get_all("opportunities").filter(
			func(t: Dictionary) -> bool: return float(t.get("weight", 0)) > 0.0 and not t.get("trace", []).is_empty())
	if sign_templates.is_empty():
		return
	for country: Country in world.countries.values():
		if not in_fight(country.id):
			continue
		var chance := RETALIATION_PLANT_CHANCE * sim.session.mod("plant_mult", 1.0)
		if sim.session.story.tension_until > sim.session.tick:
			chance *= 1.5
		if sections != null:   # our counter-intelligence at home makes planting harder
			chance *= 1.0 - sections.ci_cover(home.id)
		if not sim.session.rng.chance(chance):
			continue
		var candidates: Array = []
		var weights: Array = []
		for c in world.characters_in(home.id):
			if c.status == "active" and c.id != world.player_character_id and c.id != home.leader_id:
				candidates.append(c)
				weights.append(maxf(c.get_attribute("loyalty_to_regime") + 100.0, 1.0))
		var target: Character = sim.session.rng.weighted_pick(candidates, weights)
		if target != null:
			var template: Dictionary = sim.session.rng.pick(sign_templates)
			create(str(template["id"]), target.id, {"planted": true, "planted_by": country.id})


## Creates a specific opportunity. extra may hold:
##   planted (bool), planted_by (country id), foreign_id (country id for {foreign}),
##   secret (trait name for {secret})
func create(template_id: String, target_id: String, extra: Dictionary = {}) -> Dictionary:
	var template := data.get_entry("opportunities", template_id)
	var target := sim.session.world.get_character(target_id)
	if template.is_empty() or target == null:
		return {}
	var places: Array = template.get("places", [])
	var place := str(sim.session.rng.pick(places)) if not places.is_empty() else ""
	var foreign := sim.session.world.get_country(_foreign_id_for(target, str(extra.get("foreign_id", ""))))
	var foreign_adjective := foreign.adjective if foreign != null else "foreign"
	var fill := func(text: String) -> String:
		return text.replace("{target}", target.display_name()).replace("{place}", place) \
				.replace("{foreign}", foreign_adjective).replace("{secret}", str(extra.get("secret", "")))
	var opportunity := sim.session.opportunities.add({
		"template": template_id,
		"cost": cost_for(template, target),
		"target_id": target_id,
		"title": "%s: %s" % [template["name"], target.display_name()],
		"text": fill.call(str(template["text"])),
		"source": fill.call(str(template.get("source", "a source"))),
		"created": sim.session.tick,
		"expires": sim.session.tick + int(template.get("expires_days", 7)) * GameSession.HOURS_PER_DAY,
		"status": OpportunityBoard.OPEN,
		# Hidden truth, never shown to the player:
		"planted": bool(extra.get("planted", false)),
		"planted_by": str(extra.get("planted_by", "")),
		# Attributes to observe instead of the template's (e.g. a government request).
		"observe": extra.get("observe", template.get("observe", [])).duplicate(),
	})
	# Signs about someone at home go into that person's case file.
	if story != null and (not template.get("trace", []).is_empty() or opportunity["planted"]) \
			and target.country_id == sim.session.world.home_country_id:
		var file := story.file_for(target.id)
		if not file.is_empty():
			opportunity["thread_id"] = int(file["id"])
			story.note(int(file["id"]), "Lead: %s. %s" % [template["name"], opportunity["text"]])
	opportunity_added.emit(opportunity)
	return opportunity


## Which foreign country a sign mentions: the real one if there is one,
## otherwise a superpower of the other bloc.
func _foreign_id_for(target: Character, given: String) -> String:
	if given != "":
		return given
	if target.secret_employer != "":
		return target.secret_employer
	var home := sim.session.world.home_country()
	for c: Country in sim.session.world.countries.values():
		if c.is_superpower and c.bloc != home.bloc:
			return c.id
	return ""


func _candidates(template: Dictionary) -> Array:
	var world := sim.session.world
	var scope := str(template.get("targets", "any"))
	var result: Array = []
	for c: Character in world.characters.values():
		if c.id == world.player_character_id or c.status != "active":
			continue
		var is_home := c.country_id == world.home_country_id
		if (scope == "home" and not is_home) or (scope == "foreign" and is_home):
			continue
		if sim.session.opportunities.has_open_on(c.id, str(template["id"])):
			continue
		result.append(c)
	return result


func _target_weight(c: Character, template: Dictionary) -> float:
	var weight := 1.0
	if agenda != null and agenda.is_of_interest(c):
		weight += AGENDA_INTEREST_WEIGHT
	for trait_id in template.get("trigger_traits", []):
		if c.has_trait(str(trait_id)):
			weight += TRIGGER_TRAIT_WEIGHT
	return weight


# --- Costs and risk ----------------------------------------------------------

## What following this lead costs: {money, man_hours (per week while it runs),
## red_tape (warrants, only at home)}. Work abroad costs half as much money again.
func cost_for(template: Dictionary, target: Character) -> Dictionary:
	var base: Dictionary = template.get("cost", {})
	var session := sim.session
	var regime := data.get_entry("regime_types", session.world.home_country().regime_type)
	# Warrants are needed only at home; the regime sets how many there are.
	var red_tape := int(base.get("red_tape", 0)) if target.country_id == session.world.home_country_id else 0
	var money := int(base.get("money", 0)) * ServiceState.MONEY_SCALE
	if target.country_id != session.world.home_country_id:
		money = ceili(money * 1.5 * session.mod("foreign_cost_mult", 1.0))
	else:
		money = ceili(money * session.mod("home_cost_mult", 1.0))
	return {"money": money, "man_hours": int(base.get("man_hours", 0)), "red_tape": red_tape}


## Man-hours per week tied up by leads and orders that are under way.
func man_hours_in_use() -> int:
	var total := 0
	for o in sim.session.opportunities.with_status(OpportunityBoard.IN_PROGRESS):
		total += int(o.get("cost", {}).get("man_hours", 0))
	for order in sim.session.service.orders:
		total += int(order.get("cost", {}).get("man_hours", 0))
	total += sim.session.service.field_man_hours()
	if story != null:
		total += story.man_hours_in_use()
	if stations != null:
		total += stations.man_hours_in_use()
	return total


func man_hours_free() -> int:
	return ServiceState.man_hours_capacity(sim.session.world, int(sim.session.mod("man_hours"))) - man_hours_in_use()


## Why the service cannot afford this lead, or "" if it can.
func shortfall(o: Dictionary) -> String:
	var cost: Dictionary = o.get("cost", {})
	var service := sim.session.service
	var missing: Array[String] = []
	if int(cost.get("money", 0)) > service.money:
		missing.append("money")
	if int(cost.get("man_hours", 0)) > man_hours_free():
		missing.append("man-hours")
	if int(cost.get("red_tape", 0)) > service.red_tape:
		missing.append("warrants")
	return "" if missing.is_empty() else "Not enough " + " and ".join(missing) + "."


## As shortfall, ignoring warrants: can it be done illegally?
func shortfall_without_warrant(o: Dictionary) -> String:
	var copy := o.duplicate()
	var cost: Dictionary = o.get("cost", {}).duplicate()
	cost["red_tape"] = 0
	copy["cost"] = cost
	return shortfall(copy)


## The real chance that following this lead goes wrong (hidden from the player).
func true_risk(o: Dictionary) -> float:
	var template := data.get_entry("opportunities", o["template"])
	var target := sim.session.world.get_character(o["target_id"])
	var risk := float(template.get("risk", 0.0))
	if o.has("station_id"):
		risk *= StationSystem.LEAD_RISK_FACTOR
	if target != null:
		var abroad := target.country_id != sim.session.world.home_country_id
		risk *= sim.session.mod("foreign_risk_mult" if abroad else "home_risk_mult", 1.0)
		if target.has_trait("paranoid") or target.has_trait("cunning"):
			risk *= RISK_PARANOID_FACTOR
		if sim.session.actors.is_alerted(target.id, sim.session.tick):
			risk *= RISK_ALERTED_FACTOR
	return minf(risk, MAX_RISK)


## What the player is told about the risk: based on the lead itself only, since
## the service cannot know how careful the target really is.
func risk_words(o: Dictionary) -> String:
	var risk := float(data.get_entry("opportunities", o["template"]).get("risk", 0.0))
	if risk <= 0.0:
		return "none"
	if risk < 0.1:
		return "low"
	if risk < 0.2:
		return "moderate"
	return "high"


# --- Player decisions --------------------------------------------------------

## Accepts an open opportunity if the service can afford it: money and red tape
## are spent now, man-hours stay tied up until the lead reports.
## Returns false if it is not open or not affordable.
##
## without_warrant: intrusive work at home done anyway, with no warrant. No
## warrant is spent, but it is ILLEGAL: a skeleton in the service's cupboard.
func accept(id: int, without_warrant: bool = false) -> bool:
	var o := sim.session.opportunities.get_opportunity(id)
	if o.is_empty() or o["status"] != OpportunityBoard.OPEN:
		return false
	if (shortfall_without_warrant(o) if without_warrant else shortfall(o)) != "":
		return false
	var cost: Dictionary = o.get("cost", {})
	sim.session.service.money -= int(cost.get("money", 0))
	if without_warrant and int(cost.get("red_tape", 0)) > 0:
		var target := sim.session.world.get_character(str(o.get("target_id", "")))
		PoliticsSystem.record(sim.session.service, sim.session.tick, "put %s under %s" % [
				target.display_name() if target != null else "a citizen", str(o.get("title", "surveillance")).to_lower()], "illegal")
	else:
		sim.session.service.red_tape -= int(cost.get("red_tape", 0))
	var hours := int(data.get_entry("opportunities", o["template"]).get("duration_days", 7)) * GameSession.HOURS_PER_DAY
	o["status"] = OpportunityBoard.IN_PROGRESS
	o["completes"] = sim.session.tick + hours
	sim.schedule_in(hours, COMPLETE_EVENT, {"opportunity_id": id})
	resources_changed.emit()
	return true


func decline(id: int) -> bool:
	var o := sim.session.opportunities.get_opportunity(id)
	if o.is_empty() or o["status"] != OpportunityBoard.OPEN:
		return false
	sim.session.opportunities.remove(id)
	return true


# --- Results -----------------------------------------------------------------

func _on_complete(event: Dictionary) -> void:
	var id := int(event["data"]["opportunity_id"])
	var session := sim.session
	var o := session.opportunities.get_opportunity(id)
	session.opportunities.remove(id)
	var target := session.world.get_character(str(o.get("target_id", "")))
	if o.is_empty() or target == null:
		return
	var template := data.get_entry("opportunities", o["template"])

	if session.rng.chance(true_risk(o)):
		_mishap(o, template, target)
		resources_changed.emit()
		return

	var sign := _sign_kind(template)
	var report := session.knowledge.add_report(session.tick, target.id, "Report on %s" % target.display_name(), "",
			{"trace": str(template.get("trace", [""])[0]) if not template.get("trace", []).is_empty() else "",
			 "sign": sign, "planted": o.get("planted", false), "planted_by": str(o.get("planted_by", ""))})
	var body: Array[String] = ["Source: %s." % o["source"]]
	var tags := {}
	match str(template.get("mode", "investigate")):
		"confirm":
			_resolve_confirm(o, template, target, sign, report, body, tags)
		"confirm_employer":
			_resolve_employer(o, template, target, report, body, tags)
		"identify_members":
			_resolve_members(o, target, report, body, tags)
		"plan_stage":
			_resolve_stage(o, target, report, body, tags)
		_:
			_resolve_investigation(o, template, target, report, body, tags)
	report["body"] = "\n".join(body)
	if story != null and o.has("thread_id"):
		report["thread_id"] = int(o["thread_id"])
		story.note(int(o["thread_id"]), "Report: " + " ".join(body.slice(1)))
	for tag in tags:
		if str(tag).begins_with("confirmed:"):
			report["confirmed"] = true   # a confirmed sign counts as an uncovered secret
	_follow_ups(template, target, tags)
	report_received.emit(report)
	resources_changed.emit()   # its man-hours are free again


## The suspicion a sign template points to: "conspiracy", "foreign_agent", "intrigue" or "".
func _sign_kind(template: Dictionary) -> String:
	for kind in template.get("trace", []):
		var sus := str(data.get_entry("traces", kind).get("suspicion", ""))
		if sus != "":
			return sus
	return ""


## Is the target really doing what the sign suggests? Returns the plan, or {}.
## For foreign agents, a person already turned counts even without a plan.
func involvement(target: Character, kind: String) -> Dictionary:
	var plan_type := str(data.get_entry("suspicions", kind).get("plan", ""))
	for p in sim.session.actors.active_plans(plan_type):
		if p["owner_id"] == target.id or p["members"].has(target.id) or p["target_id"] == target.id:
			return p
	if kind == "foreign_agent" and target.secret_employer != "":
		return {"type": "recruit_official", "sponsor_id": target.secret_employer, "members": [], "owner_id": "", "step": 2}
	return {}


func _resolve_confirm(o: Dictionary, template: Dictionary, target: Character, sign: String,
		report: Dictionary, body: Array[String], tags: Dictionary) -> void:
	var rng := sim.session.rng
	var knowledge := sim.session.knowledge
	var quality := float(template.get("quality", 1.0))
	var name := str(data.get_entry("suspicions", sign).get("name", "something")).to_lower()
	var real := not involvement(target, sign).is_empty()
	if o.get("planted", false) or (real and rng.chance(clampf(CONFIRM_CHANCE * quality + sim.session.mod("confirm_bonus"), 0.3, 0.95))):
		var detail := _employer_detail(o, target) if sign == "foreign_agent" else ""
		knowledge.add_suspicion(target.id, sign, clampf(CONFIRM_WEIGHT * quality, 0.3, 0.7), report["id"], detail)
		body.append("The sign holds up. %s may be %s." % [target.display_name(), name])
		tags["confirmed:" + sign] = true
	elif real:
		body.append("Nothing conclusive. The sign could not be explained, or confirmed.")
	else:
		var options: Array = INNOCENT_EXPLANATIONS.get(sign, ["There is an innocent explanation."])
		body.append(str(rng.pick(options)).replace("{target}", target.display_name()))
		if rng.chance(FALSE_POSITIVE_CHANCE):
			knowledge.add_suspicion(target.id, sign, FALSE_POSITIVE_WEIGHT, report["id"])
			body.append("Still, something about it does not sit right.")


## The employer named by evidence about a foreign agent.
func _employer_detail(o: Dictionary, target: Character) -> String:
	if o.get("planted", false):
		return _foreign_id_for(target, "")
	var plan := involvement(target, "foreign_agent")
	return str(plan.get("sponsor_id", target.secret_employer))


func _resolve_employer(o: Dictionary, template: Dictionary, target: Character,
		report: Dictionary, body: Array[String], tags: Dictionary) -> void:
	var paid_by := target.secret_employer
	if o.get("planted", false):
		paid_by = _foreign_id_for(target, "")
	if paid_by != "":
		var country := sim.session.world.get_country(paid_by)
		sim.session.knowledge.add_suspicion(target.id, "foreign_agent",
				clampf(EMPLOYER_WEIGHT * float(template.get("quality", 1.0)), 0.3, 0.8), report["id"], paid_by)
		body.append("The money leads abroad: payments through an account linked to %s." % country.name)
		tags["confirmed:foreign_agent"] = true
	else:
		body.append("The money is explained: family money, winnings and a loan. Nothing foreign.")


func _resolve_members(o: Dictionary, target: Character, report: Dictionary, body: Array[String], tags: Dictionary) -> void:
	var rng := sim.session.rng
	var plan := involvement(target, "conspiracy")
	var seen: Array[String] = []
	if o.get("planted", false):
		var candidates := sim.session.world.characters_in(sim.session.world.home_country_id).filter(
				func(c: Character) -> bool: return c.status == "active" and c.id != target.id and c.role == "general")
		for c: Character in candidates.slice(0, 2):
			sim.session.knowledge.add_suspicion(c.id, "conspiracy", MEMBER_WEIGHT, report["id"])
			seen.append(c.display_name())
	elif not plan.is_empty():
		var people: Array = [plan["owner_id"]] + plan["members"]
		for person_id in people:
			if person_id != target.id and rng.chance(MEMBER_SPOT_CHANCE):
				var c := sim.session.world.get_character(person_id)
				sim.session.knowledge.add_suspicion(c.id, "conspiracy", MEMBER_WEIGHT, report["id"])
				seen.append(c.display_name())
		sim.session.knowledge.add_suspicion(target.id, "conspiracy", MEMBER_WEIGHT, report["id"])
	if seen.is_empty():
		body.append("No one of interest came to the meeting place while we watched.")
	else:
		body.append("Photographed at the meeting place with %s: %s." % [target.display_name(), ", ".join(seen)])
		tags["confirmed:conspiracy"] = true


func _resolve_stage(o: Dictionary, target: Character, report: Dictionary, body: Array[String], tags: Dictionary) -> void:
	var plan := involvement(target, "conspiracy")
	if o.get("planted", false) or not plan.is_empty():
		var step := 3 if plan.is_empty() else int(plan["step"])
		sim.session.knowledge.add_suspicion(target.id, "conspiracy", STAGE_WEIGHT, report["id"])
		var stage: String = ["They are still sounding out friends.", "They are recruiting allies.",
				"They are looking for foreign backing.", "They are preparing units. They seem close to acting.",
				"They are about to act."][clampi(step, 0, 4)]
		body.append("The calls are guarded, but clear enough. %s" % stage)
		tags["confirmed:conspiracy"] = true
	else:
		body.append("Two weeks of calls about family, money and gossip. Nothing more.")


## The original kind of lead: noisy observations of attributes, maybe a secret.
func _resolve_investigation(o: Dictionary, template: Dictionary, target: Character, report: Dictionary,
		body: Array[String], tags: Dictionary) -> void:
	var session := sim.session
	var quality := maxf(float(template.get("quality", 1.0)), 0.1)
	var observed: Array[String] = []
	for attr_id in o.get("observe", template.get("observe", [])):
		var attribute := data.get_entry("character_attributes", str(attr_id))
		if attribute.is_empty() or not target.has_attribute(str(attr_id)):
			continue
		var sd := noise_sd(attribute) / quality * session.mod("noise_mult", 1.0)
		var value := float(target.get_attribute(str(attr_id))) + session.rng.rand_normal(0.0, sd)
		session.knowledge.observe(target.id, attribute, value, sd)
		observed.append(str(attribute["name"]))
		report["observed"].append(str(attr_id))
	var discovered: Array[String] = []
	for trait_id in template.get("reveal_traits", []):
		var trait_entry := data.get_entry("traits", str(trait_id))
		if target.has_trait(str(trait_id)) and not session.knowledge.knows_trait(target.id, trait_entry) \
				and session.rng.chance(float(template.get("reveal_chance", 0.0))):
			session.knowledge.learn_trait(target.id, str(trait_id))
			discovered.append(str(trait_entry["name"]))
			report["discovered"].append(str(trait_id))
			tags["discovered:" + str(trait_id)] = true
	if not observed.is_empty():
		body.append("Observations on: %s." % ", ".join(observed))
	if not discovered.is_empty():
		body.append("Discovered: %s." % ", ".join(discovered))
	elif not template.get("reveal_traits", []).is_empty():
		body.append("Nothing compromising was found.")


func _follow_ups(template: Dictionary, target: Character, tags: Dictionary) -> void:
	for fu in template.get("follow_ups", []):
		if tags.has(str(fu["when"])) and sim.session.rng.chance(float(fu.get("chance", 1.0))) \
				and not sim.session.opportunities.has_open_on(target.id, str(fu["template"])):
			create(str(fu["template"]), target.id)


## The lead went wrong: no intelligence, the target is alerted, and intrusive
## work at home may become a scandal in a country where it matters.
func _mishap(o: Dictionary, template: Dictionary, target: Character) -> void:
	var session := sim.session
	session.actors.alerted[target.id] = session.tick + ALERT_DAYS * GameSession.HOURS_PER_DAY
	var body: Array[String] = [
		"Source: %s." % o["source"],
		"It went wrong. Our people were spotted, and %s now knows someone is watching." % target.display_name(),
	]
	var regime := data.get_entry("regime_types", session.world.home_country().regime_type)
	var at_home := target.country_id == session.world.home_country_id
	if template.get("scandal", false) and at_home and float(regime.get("red_tape_multiplier", 1.0)) >= 1.0 \
			and session.rng.chance(SCANDAL_CHANCE):
		session.service.trust = clampi(session.service.trust + TRUST_SCANDAL, 0, 100)
		body.append("Worse, a newspaper has learned that the service was spying on %s. Government trust falls." % target.display_name())
	var report := session.knowledge.add_report(session.tick, target.id, "Operation compromised", "\n".join(body), {"kind": "mishap"})
	report_received.emit(report)
