class_name Needs
extends RefCounted
## What drives an actor (GDD section 2.2b), in the spirit of "allostatic"
## actors: people do not just react, they try to stay ahead of what threatens
## them and what they want.
##
## Three NEEDS, 0..100, always computed from the state of the world, never set
## directly by actions (an action changes the world; the needs follow):
##   survival  - how threatened their freedom, life or position is
##   growth    - how far their power is from what their ambition wants
##   impact    - how far the country is from what they believe in
## Each actor weighs the three differently (traits, attributes).
## MOTIVATION = sum of weight x (need/100)^2, scaled to 0..100. Above a
## threshold the actor acts.
##
## FORECAST: each month the world produces an outlook (is the government about
## to fall? is a crackdown coming? is the Director about to go?). Actors with
## access (by position) and competence see it, with noise, and their needs
## anticipate it: a minister who expects the government to fall looks to his
## survival and his place in the next one.

const MOTIVATION_TO_ACT := 6.0

## How well a position sees what is coming (0..1).
const ACCESS := {
	"minister": 0.9, "general": 0.8, "military_intelligence_chief": 0.95, "police_chief": 0.85,
	"intelligence_officer": 0.7, "industrialist": 0.5, "journalist": 0.6, "opposition_leader": 0.5,
	"cleric": 0.3, "union_leader": 0.4,
}
## Rank: a high position satisfies some ambition already.
const RANK := {
	"minister": 25, "general": 20, "military_intelligence_chief": 20, "police_chief": 18,
	"industrialist": 15, "intelligence_officer": 8, "journalist": 5, "opposition_leader": 5,
	"cleric": 10, "union_leader": 5,
}
## Factions that resent dictatorships, and factions that resent democracies.
const FREEDOM_FACTIONS := ["liberals", "press", "students", "intelligentsia", "labour_unions", "judiciary"]
const ORDER_FACTIONS := ["army_officers", "young_officers", "nationalists", "presidential_guard", "gendarmerie", "aristocracy", "landowners"]
const MINORITY_FACTIONS := ["ethnic_minority", "separatists"]


## The month's outlook for the home country: 0..1 each.
static func outlook(session: GameSession) -> Dictionary:
	var home := session.world.home_country()
	var fall := clampf((50.0 - home.stability) / 60.0, 0.0, 0.6)
	for p in session.actors.active_plans("coup_plot"):
		fall += 0.1 * (int(p["step"]) + 1)
	var crackdown := 0.0
	if home.regime_type in ["military_junta", "personalist_dictatorship", "one_party_state"]:
		crackdown += 0.3
	crackdown += clampf((40.0 - home.stability) / 80.0, 0.0, 0.4)
	var director := clampf((45.0 - session.service.trust) / 40.0, 0.0, 1.0)
	return {"fall": clampf(fall, 0.0, 1.0), "crackdown": clampf(crackdown, 0.0, 1.0), "director": director}


## What this actor makes of the outlook: their access and competence decide how
## much of it they see. rng adds the noise of imperfect knowledge.
static func perceived(c: Character, true_outlook: Dictionary, rng: GameRandom) -> Dictionary:
	var sight := float(ACCESS.get(c.role, 0.3)) * (0.5 + c.get_attribute("competence") / 200.0)
	var result := {}
	for key in true_outlook:
		result[key] = clampf(float(true_outlook[key]) * sight + rng.rand_normal(0.0, 0.08), 0.0, 1.0)
	return result


## The three needs of an actor right now.
static func compute(c: Character, session: GameSession, grievance: float, seen: Dictionary) -> Dictionary:
	var state := session.actors
	var home := session.world.home_country()
	var tick := session.tick
	var dictatorship := home.regime_type in ["military_junta", "personalist_dictatorship", "one_party_state"]
	var plan := state.plan_involving(c.id)
	var treason: bool = not plan.is_empty() and plan["type"] in ["coup_plot", "recruit_official"] and plan["target_id"] != c.id \
			or c.secret_employer != ""

	# Survival.
	var survival := 10.0
	if state.is_alerted(c.id, tick):
		survival += 35.0
	if treason:
		survival += 25.0
		if not plan.is_empty() and plan["type"] == "coup_plot":
			survival += 6.0 * int(plan["step"])
	survival += 20.0 * float(state.fear.get(c.id, 0.0))
	if dictatorship and _in_any(c, FREEDOM_FACTIONS + MINORITY_FACTIONS):
		survival += 15.0
	survival += 25.0 * float(seen.get("crackdown", 0.0)) * (1.0 if _in_any(c, FREEDOM_FACTIONS + MINORITY_FACTIONS) else 0.3)
	survival += 15.0 * float(seen.get("fall", 0.0)) if c.role in ["minister", "police_chief"] else 0.0
	survival += maxf(0.0, (50.0 - c.get_attribute("health")) / 4.0)

	# Growth.
	var growth := 0.55 * c.get_attribute("ambition") + 0.35 * grievance - float(RANK.get(c.role, 10))
	growth -= float(state.influence.get(c.id, 0.0)) * 0.3
	growth += 15.0 * float(seen.get("fall", 0.0))   # a new government means new places
	if c.role == "intelligence_officer" or c.role == "minister":
		growth += 10.0 * float(seen.get("director", 0.0))   # the Director's chair may be free

	# Impact.
	var mismatch := 0.0
	if dictatorship and _in_any(c, FREEDOM_FACTIONS):
		mismatch = 60.0
	elif not dictatorship and _in_any(c, ORDER_FACTIONS):
		mismatch = 35.0
	if _in_any(c, MINORITY_FACTIONS) or c.in_faction("communists") and home.regime_type != "one_party_state":
		mismatch = maxf(mismatch, 50.0)
	var impact := 0.5 * mismatch + 0.35 * Motives.disloyalty(c) + 0.15 * float(100 - home.stability)
	if c.has_trait("idealist") or c.has_trait("pious"):
		impact += 10.0
	if c.has_trait("cynical") or c.has_trait("content"):
		impact -= 10.0

	return {
		"survival": clampf(survival, 0.0, 100.0),
		"growth": clampf(growth, 0.0, 100.0),
		"impact": clampf(impact, 0.0, 100.0),
	}


## How much each need matters to this person.
static func weights(c: Character) -> Dictionary:
	var s := 1.0 + 0.4 * _has_any(c, ["cautious", "paranoid", "cowardly", "nervous"]) - 0.3 * _has_any(c, ["brave", "reckless"])
	var g := 0.5 + c.get_attribute("ambition") / 100.0 + 0.3 * _has_any(c, ["ambitious", "greedy", "opportunist", "vain"])
	var i := 0.5 + 0.4 * _has_any(c, ["idealist", "pious", "ascetic"]) - 0.2 * _has_any(c, ["cynical", "content"])
	return {"survival": maxf(s, 0.2), "growth": maxf(g, 0.2), "impact": maxf(i, 0.2)}


## 0..100: how strongly the actor is pushed to do something.
static func motivation(needs: Dictionary, w: Dictionary) -> float:
	var total := 0.0
	var weight_sum := 0.0
	for key in needs:
		total += float(w[key]) * pow(float(needs[key]) / 100.0, 2)
		weight_sum += float(w[key])
	return 100.0 * total / maxf(weight_sum, 0.01)


static func _in_any(c: Character, factions: Array) -> bool:
	for f in factions:
		if c.in_faction(str(f)):
			return true
	return false


static func _has_any(c: Character, traits: Array) -> float:
	for t in traits:
		if c.has_trait(str(t)):
			return 1.0
	return 0.0
