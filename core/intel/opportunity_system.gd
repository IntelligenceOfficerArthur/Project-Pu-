class_name OpportunitySystem
extends RefCounted
## The service does not choose missions from a menu: opportunities come to it.
##
## Every day there is a chance that a new lead appears (data/opportunities.json):
## a talkative waiter, an unhappy driver, a window for a phone tap... Each lead
## concerns one character, expires after some days, and can be accepted or
## declined. Leads come up more often around characters who really have the
## matching secrets (trigger_traits). An accepted lead reports after its
## duration: noisy observations of some hidden attributes, and a chance to
## discover secret traits.

signal opportunity_added(opportunity: Dictionary)
signal opportunity_expired(opportunity: Dictionary)
signal report_received(report: Dictionary)

const COMPLETE_EVENT := "opportunity_complete"
const DAILY_CHANCE := 0.4
const MAX_OPEN := 6
## Weight bonus per matching trigger trait when choosing a lead's target.
const TRIGGER_TRAIT_WEIGHT := 3.0
## Noise of one observation, from hard-to-observe to easy-to-observe attributes.
const WORST_SD := 30.0
const BEST_SD := 6.0

var sim: Simulation
var data: DataRegistry


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data
	sim.register_handler(COMPLETE_EVENT, _on_complete)


static func noise_sd(attribute: Dictionary) -> float:
	return lerpf(WORST_SD, BEST_SD, float(attribute.get("observability", 0.5)))


# --- Simulation hooks --------------------------------------------------------

func on_day(_sim: Simulation) -> void:
	_expire_old()
	if sim.session.opportunities.with_status(OpportunityBoard.OPEN).size() < MAX_OPEN \
			and sim.session.rng.chance(DAILY_CHANCE):
		generate_random()


func _expire_old() -> void:
	var board := sim.session.opportunities
	for o in board.with_status(OpportunityBoard.OPEN):
		if int(o["expires"]) <= sim.session.tick:
			board.remove(o["id"])
			opportunity_expired.emit(o)


# --- Creating opportunities --------------------------------------------------

## Picks a template and a target at random. Returns the new opportunity or {}.
func generate_random() -> Dictionary:
	var rng := sim.session.rng
	var templates := data.get_all("opportunities")
	var weights: Array = templates.map(func(t: Dictionary) -> float: return float(t.get("weight", 1.0)))
	var template: Dictionary = rng.weighted_pick(templates, weights)
	var candidates := _candidates(template)
	if candidates.is_empty():
		return {}
	var target_weights: Array = candidates.map(func(c: Character) -> float: return _target_weight(c, template))
	var target: Character = rng.weighted_pick(candidates, target_weights)
	return create(str(template["id"]), target.id)


## Creates a specific opportunity (also used by tests and future events).
func create(template_id: String, target_id: String) -> Dictionary:
	var template := data.get_entry("opportunities", template_id)
	var target := sim.session.world.get_character(target_id)
	if template.is_empty() or target == null:
		return {}
	var places: Array = template.get("places", [])
	var place := str(sim.session.rng.pick(places)) if not places.is_empty() else ""
	var fill := func(text: String) -> String:
		return text.replace("{target}", target.display_name()).replace("{place}", place)
	var opportunity := sim.session.opportunities.add({
		"template": template_id,
		"target_id": target_id,
		"title": "%s: %s" % [template["name"], target.display_name()],
		"text": fill.call(str(template["text"])),
		"source": fill.call(str(template.get("source", "a source"))),
		"created": sim.session.tick,
		"expires": sim.session.tick + int(template.get("expires_days", 7)) * GameSession.HOURS_PER_DAY,
		"status": OpportunityBoard.OPEN,
	})
	opportunity_added.emit(opportunity)
	return opportunity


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
	for trait_id in template.get("trigger_traits", []):
		if c.has_trait(str(trait_id)):
			weight += TRIGGER_TRAIT_WEIGHT
	return weight


# --- Player decisions --------------------------------------------------------

## Accepts an open opportunity. Returns false if it is not open.
func accept(id: int) -> bool:
	var o := sim.session.opportunities.get_opportunity(id)
	if o.is_empty() or o["status"] != OpportunityBoard.OPEN:
		return false
	var hours := int(data.get_entry("opportunities", o["template"]).get("duration_days", 7)) * GameSession.HOURS_PER_DAY
	o["status"] = OpportunityBoard.IN_PROGRESS
	o["completes"] = sim.session.tick + hours
	sim.schedule_in(hours, COMPLETE_EVENT, {"opportunity_id": id})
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
	var quality := maxf(float(template.get("quality", 1.0)), 0.1)

	var observed: Array[String] = []
	for attr_id in template.get("observe", []):
		var attribute := data.get_entry("character_attributes", str(attr_id))
		if attribute.is_empty():
			continue
		var sd := noise_sd(attribute) / quality
		var value := float(target.get_attribute(str(attr_id))) + session.rng.rand_normal(0.0, sd)
		session.knowledge.observe(target.id, attribute, value, sd)
		observed.append(str(attribute["name"]))

	var discovered: Array[String] = []
	for trait_id in template.get("reveal_traits", []):
		var trait_entry := data.get_entry("traits", str(trait_id))
		if target.has_trait(str(trait_id)) and not session.knowledge.knows_trait(target.id, trait_entry) \
				and session.rng.chance(float(template.get("reveal_chance", 0.0))):
			session.knowledge.learn_trait(target.id, str(trait_id))
			discovered.append(str(trait_entry["name"]))

	var body: Array[String] = ["Source: %s." % o["source"]]
	if not observed.is_empty():
		body.append("Observations on: %s." % ", ".join(observed))
	if not discovered.is_empty():
		body.append("Discovered: %s." % ", ".join(discovered))
	elif not template.get("reveal_traits", []).is_empty():
		body.append("Nothing compromising was found.")
	var report := session.knowledge.add_report(session.tick, target.id, "Report on %s" % target.display_name(), "\n".join(body))
	report_received.emit(report)
