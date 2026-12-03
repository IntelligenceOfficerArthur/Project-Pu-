class_name SecretSystem
extends RefCounted
## SECRETS AND LEAKS (GDD section 25).
##
## Everyone has something to hide: habits (drink, women, cards, a needle, a
## bribe, cruelty, contempt for a people), treason, a conspiracy. The service
## collects EVIDENCE of them (ServiceState.evidence):
##   allegation  word of mouth: a trait the service has learned, a suspicion
##   document    photographs, letters: from a black-bag job, or a suspicion
##               so strong it is all but proven
## What a secret is worth depends on the country: a mistress ends a career in a
## democracy and nobody blinks in a junta; treason ends it everywhere.
## Uses: LEAK it to the press (true: the target falls, or their country is
## shaken; false: it rebounds on us), GIVE it to the government (once), or hold
## it as leverage for a recruitment pitch (SourceSystem).

signal secrets_changed()
signal report_received(report: Dictionary)
signal resources_changed()

const SCANDALS := ["heavy_drinker", "womanizer", "gambler", "addict", "corrupt", "sadistic", "bigot"]
## Severity 1..3 by kind, for open societies and for closed ones.
const SEVERITY_OPEN := {"heavy_drinker": 1, "womanizer": 2, "gambler": 1, "addict": 2, "corrupt": 2, "sadistic": 2, "bigot": 1, "treason": 3, "conspiracy": 3}
const SEVERITY_CLOSED := {"heavy_drinker": 0, "womanizer": 0, "gambler": 1, "addict": 1, "corrupt": 1, "sadistic": 0, "bigot": 0, "treason": 3, "conspiracy": 3}
const ALLEGATION_SUSPICION := 0.35
const DOCUMENT_SUSPICION := 0.8
const FALL_PER_SEVERITY := 0.25
const DOCUMENT_BONUS := 0.3
const STABILITY_PER_SEVERITY := 3
const TRUST_FALSE_LEAK := -5
const TRACED_CHANCE := 0.2
const TRUST_TRACED := -2
const TRUST_GIVEN := 2
const NEED_GIVEN := 3.0

var sim: Simulation
var data: DataRegistry
var actors: ActorSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func _service() -> ServiceState:
	return sim.session.service


# --- Collecting -------------------------------------------------------------------

## Once a month, what the service knows becomes evidence it can use.
func on_month(_sim: Simulation) -> void:
	collect()


func collect() -> void:
	var knowledge := sim.session.knowledge
	var service := _service()
	for c: Character in sim.session.world.characters.values():
		if c.status != "active" or c.id == sim.session.world.player_character_id:
			continue
		for t in SCANDALS:
			if c.has_trait(t) and knowledge.known_traits.get(c.id, []).has(t):
				OperationSystem.add_evidence(service, c.id, t, "allegation", sim.session.tick, true, _trait_name(t))
		for pair in [["foreign_agent", "treason"], ["conspiracy", "conspiracy"]]:
			var s := knowledge.suspicion(c.id, pair[0])
			if s < ALLEGATION_SUSPICION:
				continue
			var is_true: bool = c.secret_employer != "" if pair[1] == "treason" else not sim.session.actors.plan_involving(c.id).is_empty()
			OperationSystem.add_evidence(service, c.id, pair[1], "document" if s >= DOCUMENT_SUSPICION else "allegation",
					sim.session.tick, is_true, "work for a foreign service" if pair[1] == "treason" else "a conspiracy against the government")
	secrets_changed.emit()


func secrets_on(character_id: String) -> Array:
	var c := sim.session.world.get_character(character_id)
	if c == null or c.status != "active":
		return []
	return _service().evidence.get(character_id, []).filter(func(e: Dictionary) -> bool: return not e.get("used", false))


func _item(character_id: String, kind: String) -> Dictionary:
	for e in secrets_on(character_id):
		if e["kind"] == kind:
			return e
	return {}


## How much this secret would hurt this person in their country, 0..3.
func severity(character_id: String, kind: String) -> int:
	var c := sim.session.world.get_character(character_id)
	var country := sim.session.world.get_country(c.country_id) if c != null else null
	var open := country != null and (CaptiveSystem.democratic(country.regime_type) or country.regime_type == "monarchy")
	return int((SEVERITY_OPEN if open else SEVERITY_CLOSED).get(kind, 1))


# --- Using them ---------------------------------------------------------------------

func leak_blocker(character_id: String, kind: String) -> String:
	var item := _item(character_id, kind)
	if item.is_empty():
		return "We have nothing on that."
	if severity(character_id, kind) <= 0:
		return "Nobody there would care."
	return ""


## Gives it to the press. The truth harms the target; a falsehood harms us.
func leak(character_id: String, kind: String) -> Dictionary:
	if leak_blocker(character_id, kind) != "":
		return {}
	var item := _item(character_id, kind)
	item["used"] = true
	var c := sim.session.world.get_character(character_id)
	var world := sim.session.world
	var country := world.get_country(c.country_id)
	var sev := severity(character_id, kind)
	var report := sim.session.knowledge.add_report(sim.session.tick, c.id, "Leaked: " + c.display_name(), "",
			{"kind": "news", "map_index": country.map_index if country != null else -1})
	var lines: Array[String] = ["The press has printed that %s %s." % [c.display_name(), _deed(kind, item)]]
	if not item.get("true", true):
		_change_trust(TRUST_FALSE_LEAK)
		PoliticsSystem.record(_service(), sim.session.tick, "leaked false accusations against %s" % c.display_name(), "grey")
		lines.append("It was not true, and %s has proven it. The story has turned on whoever spread it; the government suspects the service." % c.display_name())
		if actors != null:
			sim.session.actors.grievance[c.id] = minf(actors.grievance_of(c) + 20.0, 100.0)
	else:
		var fall := clampf(FALL_PER_SEVERITY * sev + (DOCUMENT_BONUS if item["level"] == "document" else 0.0) + sim.session.mod("leak_bonus", 0.0), 0.0, 0.95)
		if sim.session.rng.chance(fall):
			c.status = "disgraced"
			if actors != null and c.country_id == world.home_country_id:
				actors._replace_commander(c)
			lines.append("%s has resigned in disgrace." % c.display_name())
			if country != null and c.id == country.leader_id:
				country.stability = clampi(country.stability - 10, 0, 100)
				lines.append("%s is shaken." % country.name)
		else:
			lines.append("%s has weathered it, for now." % c.display_name())
		if country != null and c.country_id != world.home_country_id:
			country.stability = clampi(country.stability - STABILITY_PER_SEVERITY * sev, 0, 100)
		if c.country_id == world.home_country_id and sim.session.rng.chance(TRACED_CHANCE):
			_change_trust(TRUST_TRACED)
			lines.append("Journalists say the papers came from the service. The government does not like the service playing politics.")
	report["body"] = "\n".join(lines)
	report_received.emit(report)
	resources_changed.emit()
	secrets_changed.emit()
	return report


const EXTORT_BASE := 20            ## thousands
const EXTORT_PER_SEVERITY := 40
const EXTORT_GRIEVANCE := 30.0
const EXTORT_TRACED := 0.15
const TRUST_EXTORT_TRACED := -3


func extort_blocker(character_id: String, kind: String) -> String:
	var item := _item(character_id, kind)
	if item.is_empty():
		return "We have nothing on that."
	if item.get("extorted", false):
		return "Already squeezed."
	if not item.get("true", true) and item["level"] != "document":
		return "Nobody pays for a rumour that is not true."
	return ""


func extort_value(character_id: String, kind: String) -> int:
	var item := _item(character_id, kind)
	var value := EXTORT_BASE + EXTORT_PER_SEVERITY * maxi(severity(character_id, kind), 1)
	return roundi(value * (1.5 if item.get("level", "") == "document" else 1.0))


## Quietly makes them pay for our silence: dark money, a bitter enemy, and a
## deed of our own that may one day come out.
func extort(character_id: String, kind: String) -> int:
	if extort_blocker(character_id, kind) != "":
		return 0
	var item := _item(character_id, kind)
	item["extorted"] = true
	var amount := extort_value(character_id, kind)
	_service().illicit += amount
	var c := sim.session.world.get_character(character_id)
	sim.session.actors.grievance[c.id] = minf(float(sim.session.actors.grievance.get(c.id, 50.0)) + EXTORT_GRIEVANCE, 100.0)
	PoliticsSystem.record(_service(), sim.session.tick, "blackmailed %s for money" % c.display_name(), "illegal")
	var lines := ["%s has paid %.2fM to keep it quiet that they %s." % [c.display_name(), amount / 1000.0, _deed(kind, item)]]
	if c.country_id == sim.session.world.home_country_id and sim.session.rng.chance(EXTORT_TRACED):
		_change_trust(TRUST_EXTORT_TRACED)
		lines.append("They have complained to a minister. The government does not like it.")
	var report := sim.session.knowledge.add_report(sim.session.tick, c.id, "Paid for silence: " + c.display_name(), " ".join(lines),
			{"kind": "order", "stamp": "PAID"})
	report_received.emit(report)
	resources_changed.emit()
	secrets_changed.emit()
	return amount


func give_blocker(character_id: String, kind: String) -> String:
	var item := _item(character_id, kind)
	if item.is_empty():
		return "We have nothing on that."
	if item.get("given", false):
		return "The government has it already."
	return ""


## Hands it to the government quietly: useful to them, and to us.
func give_to_government(character_id: String, kind: String) -> bool:
	if give_blocker(character_id, kind) != "":
		return false
	var item := _item(character_id, kind)
	item["given"] = true
	_change_trust(TRUST_GIVEN)
	_service().need = minf(_service().need + NEED_GIVEN, 100.0)
	var c := sim.session.world.get_character(character_id)
	var report := sim.session.knowledge.add_report(sim.session.tick, character_id, "To the government: " + c.display_name(),
			"The service has passed the government what it knows: that %s %s." % [c.display_name(), _deed(kind, item)], {"kind": "order", "stamp": "PASSED ON"})
	report_received.emit(report)
	resources_changed.emit()
	secrets_changed.emit()
	return true


# --- Words ----------------------------------------------------------------------------

func _deed(kind: String, item: Dictionary) -> String:
	match kind:
		"treason":
			return "works for a foreign service"
		"conspiracy":
			return "is part of a conspiracy against the government"
	return "is %s" % str(item.get("what", _trait_name(kind)))


func _trait_name(t: String) -> String:
	return str(data.get_entry("traits", t).get("name", t)).to_lower()


func line(character_id: String, item: Dictionary) -> String:
	var sev := severity(character_id, str(item["kind"]))
	var weight: String = ["nobody would care", "an embarrassment", "would end a career", "would end anyone"][clampi(sev, 0, 3)]
	return "%s (%s; %s)%s" % [_deed(str(item["kind"]), item),
			"documents" if item["level"] == "document" else "an allegation", weight, ", passed to the government" if item.get("given", false) else ""]


func _change_trust(amount: int) -> void:
	_service().trust = clampi(_service().trust + amount, 0, 100)
