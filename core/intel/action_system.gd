class_name ActionSystem
extends RefCounted
## The Director's orders against people and reports (GDD section 2.5, milestone D).
##
## Orders are only possible on the basis of what the service SUSPECTS (Knowledge),
## but their outcome is decided by the TRUTH:
##   arrest     guilty: their plot or network is broken, accomplices named;
##              innocent: released, confidence falls, their circles grow resentful
##   turn       a real foreign agent may become our double agent; may flee instead
##   warn       the government acts on the warning, for better or worse
##   reexamine  a planted report is struck from the files with its suspicions
## Actors react: foreign services retaliate (plant more false leads), remaining
## conspirators go quiet, and resentment from false arrests feeds future plots.

signal resources_changed()
signal report_received(report: Dictionary)
signal orders_changed()

const COMPLETE_EVENT := "order_complete"
## Positions that need extra warrants (red tape) to arrest.
const SENIOR_ROLES := ["minister", "general", "military_intelligence_chief", "police_chief"]

const TRUST_TRUE_ARREST := 6
const TRUST_PLOT_LEADER_BONUS := 4
const TRUST_FALSE_ARREST := -8
const TRUST_FALSE_ARREST_DEMOCRACY := -4   ## extra, where the press and courts matter
const TRUST_WARN_TRUE := 8
const TRUST_WARN_FALSE := -6
const TRUST_WARN_RIVAL_TRUE := 3
const TRUST_WARN_RIVAL_FALSE := -4
const TRUST_TURNED := 3
const TRUST_TURN_FLED := -3
const TRUST_TURN_INNOCENT := -2
const TRUST_DOUBLE_BLOWN := -2

const GRIEVANCE_VICTIM := 40.0
const GRIEVANCE_CIRCLE := 15.0      ## people sharing a faction with a falsely accused
const GRIEVANCE_PURGE := 8.0        ## the army, when the government purges plotters
const GRIEVANCE_SNUBBED := 20.0

const CONFESSION_WEIGHT := 0.95
const ACCOMPLICE_WEIGHT := 0.6
const RETALIATION_DAYS := 180
const ALERT_DAYS := 60

## Double agents.
const DOUBLE_REPORT_CHANCE := 0.7
const DOUBLE_BLOWN_CHANCE := 0.05
const DOUBLE_TIP_WEIGHT := 0.6

var sim: Simulation
var data: DataRegistry
var actors: ActorSystem
## Set by GameState (to start tradecraft fights). Optional.
var opportunities: OpportunitySystem = null
## Set by GameState: re-examining a source's report grades the source.
var sources: SourceSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry, p_actors: ActorSystem) -> void:
	sim = p_sim
	data = p_data
	actors = p_actors
	sim.register_handler(COMPLETE_EVENT, _on_complete)


# --- What the Director can order ---------------------------------------------

## Why this order cannot be given against this person, or "" if it can.
func person_blocker(action_id: String, c: Character) -> String:
	var world := sim.session.world
	if c == null or c.status != "active":
		return "Not possible: they are out of reach."
	if c.id == world.player_character_id:
		return "Not possible against yourself."
	if c.id == world.home_country().leader_id:
		return "Not possible against the head of state."
	if c.country_id != world.home_country_id:
		return "Only possible at home."
	if has_order_on(str(c.id)):
		return "An order concerning them is already under way."
	if sim.session.service.double_agents.has(c.id):
		return "They are our double agent."
	var needed: Array = data.get_entry("actions", action_id).get("requires_suspicion", [])
	for kind in needed:
		if sim.session.knowledge.suspicion(c.id, str(kind)) > 0.0:
			return ""
	return "The service has no grounds for this."


func report_blocker(r: Dictionary) -> String:
	if r.get("kind", "intel") != "intel":
		return "Only intelligence reports can be re-examined."
	if r.get("discredited", false):
		return "Already struck from the files."
	if str(r.get("sign", "")) == "" and not r.get("confirmed", false) and int(r.get("source_id", 0)) == 0:
		return "Nothing in this report to re-examine."
	if has_order_on("report_%d" % int(r["id"])):
		return "Already being re-examined."
	return ""


func has_order_on(target_id: String) -> bool:
	for order in sim.session.service.orders:
		if order["target_id"] == target_id:
			return true
	return false


func cost_for(action_id: String, c: Character = null) -> Dictionary:
	var action := data.get_entry("actions", action_id)
	var base: Dictionary = action.get("cost", {})
	var red_tape := int(base.get("red_tape", 0))
	if c != null and (SENIOR_ROLES.has(c.role) or _is_commander(c)):
		red_tape += int(action.get("senior_extra_red_tape", 0))
	return {"money": int(base.get("money", 0)) * ServiceState.MONEY_SCALE, "man_hours": int(base.get("man_hours", 0)), "red_tape": red_tape}


func shortfall(cost: Dictionary) -> String:
	var service := sim.session.service
	var free := 0
	if opportunities != null:
		free = opportunities.man_hours_free()
	else:
		var used := 0
		for o in sim.session.opportunities.with_status(OpportunityBoard.IN_PROGRESS):
			used += int(o.get("cost", {}).get("man_hours", 0))
		for order in service.orders:
			used += int(order.get("cost", {}).get("man_hours", 0))
		used += service.field_man_hours()
		free = ServiceState.man_hours_capacity(sim.session.world, int(sim.session.mod("man_hours"))) - used
	var missing: Array[String] = []
	if int(cost.get("money", 0)) > service.money:
		missing.append("money")
	if int(cost.get("man_hours", 0)) > free:
		missing.append("man-hours")
	if int(cost.get("red_tape", 0)) > service.red_tape:
		missing.append("warrants")
	return "" if missing.is_empty() else "Not enough " + " and ".join(missing) + "."


## Gives an order against a person. Returns the order, or {} if not possible.
##
## without_warrant: an arrest with no warrant. Illegal: a skeleton in the cupboard.
func order_against(action_id: String, c: Character, without_warrant: bool = false) -> Dictionary:
	if person_blocker(action_id, c) != "":
		return {}
	var cost := cost_for(action_id, c)
	if without_warrant and int(cost["red_tape"]) > 0:
		cost["red_tape"] = 0
		var order := _start(action_id, c.id, cost)
		if not order.is_empty():
			PoliticsSystem.record(sim.session.service, sim.session.tick, "took %s (%s) with no warrant" % [c.display_name(), action_id], "illegal")
		return order
	return _start(action_id, c.id, cost)


## Orders a report to be re-examined. Returns the order, or {}.
func reexamine(r: Dictionary) -> Dictionary:
	if report_blocker(r) != "":
		return {}
	return _start("reexamine", "report_%d" % int(r["id"]), cost_for("reexamine"))


func _start(action_id: String, target_id: String, cost: Dictionary) -> Dictionary:
	if shortfall(cost) != "":
		return {}
	var service := sim.session.service
	service.money -= int(cost["money"])
	service.red_tape -= int(cost["red_tape"])
	var hours := int(data.get_entry("actions", action_id).get("duration_days", 7)) * GameSession.HOURS_PER_DAY
	var order := {
		"id": service.new_order_id(), "action": action_id, "target_id": target_id,
		"started": sim.session.tick, "completes": sim.session.tick + hours, "cost": cost,
	}
	service.orders.append(order)
	sim.schedule_in(hours, COMPLETE_EVENT, {"order_id": order["id"]})
	resources_changed.emit()
	orders_changed.emit()
	return order


# --- Outcomes ----------------------------------------------------------------

func _on_complete(event: Dictionary) -> void:
	var service := sim.session.service
	var order := {}
	for o in service.orders:
		if int(o["id"]) == int(event["data"]["order_id"]):
			order = o
	if order.is_empty():
		return
	service.orders.erase(order)
	var report := {}
	if order["action"] == "reexamine":
		report = _reexamine(int(str(order["target_id"]).trim_prefix("report_")))
	else:
		var c := sim.session.world.get_character(order["target_id"])
		if c != null and c.status == "active":
			match order["action"]:
				"arrest":
					report = _arrest(c)
				"turn":
					report = _turn(c)
				"warn":
					report = _warn(c)
	if not report.is_empty():
		report_received.emit(report)
	resources_changed.emit()
	orders_changed.emit()


## The plan a person is really part of, of a given type, or {}.
func _plan_of(c: Character, plan_type: String) -> Dictionary:
	for p in sim.session.actors.active_plans(plan_type):
		if p["owner_id"] == c.id or p["members"].has(c.id) or p["target_id"] == c.id:
			return p
	return {}


func _arrest(c: Character) -> Dictionary:
	var lines: Array[String] = []
	var plot := _plan_of(c, "coup_plot")
	var employer := c.secret_employer
	if plot.is_empty() and employer == "":
		return _false_accusation(c, "Arrest: " + c.display_name(), "arrested", TRUST_FALSE_ARREST)
	var report := _order_report(c, "Arrest: " + c.display_name(), "ARRESTED")
	var change := 0
	if not plot.is_empty():
		lines.append("Under interrogation, %s confessed to conspiring against the government." % c.display_name())
		change += TRUST_TRUE_ARREST + (TRUST_PLOT_LEADER_BONUS if plot["owner_id"] == c.id else 0)
		lines.append_array(_break_plot(plot, c, report))
	if employer != "":
		var country := sim.session.world.get_country(employer)
		lines.append("%s admitted to working for the %s intelligence service." % [c.display_name(), country.adjective])
		change += TRUST_TRUE_ARREST if plot.is_empty() else 0
		_break_network(c, employer)
	sim.session.knowledge.add_suspicion(c.id, "conspiracy" if not plot.is_empty() else "foreign_agent", CONFESSION_WEIGHT, report["id"], employer)
	_take_into_custody(c)
	if employer != "":
		CaptiveSystem.hold(sim.session.service, c.id, employer, sim.session.tick)
		lines.append("%s is in our custody. What happens to them now is the Director's decision." % c.display_name())
	_change_trust(change)
	lines.append("The government's confidence in the service has grown.")
	report["body"] = "\n".join(lines)
	return report


## Breaks up a coup plot after one of its people is taken. Returns report lines.
func _break_plot(plot: Dictionary, taken: Character, report: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var named: Array[String] = []
	for person_id in [plot["owner_id"]] + plot["members"]:
		if person_id == taken.id:
			continue
		var accomplice := sim.session.world.get_character(person_id)
		if accomplice != null and accomplice.status == "active":
			sim.session.knowledge.add_suspicion(accomplice.id, "conspiracy", ACCOMPLICE_WEIGHT, report["id"])
			sim.session.actors.alerted[accomplice.id] = sim.session.tick + ALERT_DAYS * GameSession.HOURS_PER_DAY
			named.append(accomplice.display_name())
	if not named.is_empty():
		lines.append("Accomplices named: %s." % ", ".join(named))
	if plot["owner_id"] == taken.id:
		plot["status"] = "stopped"
		plot["log"].append("%s: Stopped: the leader was arrested." % sim.session.date.format_iso())
		lines.append("Without its leader, the conspiracy has collapsed.")
	else:
		plot["members"].erase(taken.id)
		lines.append("The others will be more careful now.")
	return lines


func _break_network(agent: Character, employer: String) -> void:
	for p in sim.session.actors.active_plans("recruit_official"):
		if p["target_id"] == agent.id:
			p["status"] = "stopped"
	if opportunities != null:
		opportunities.start_fight(employer, RETALIATION_DAYS, "we took one of its agents")
	else:
		sim.session.actors.retaliation[employer] = sim.session.tick + RETALIATION_DAYS * GameSession.HOURS_PER_DAY
	sim.session.service.double_agents.erase(agent.id)


func _take_into_custody(c: Character) -> void:
	c.status = "arrested"
	actors._replace_commander(c)
	actors.spread_fear(c)


## An innocent person was accused. They are released; the evidence against them
## is withdrawn; they and their circles grow resentful.
func _false_accusation(c: Character, title: String, how: String, trust_change: int) -> Dictionary:
	var report := _order_report(c, title, "RELEASED")
	var knowledge := sim.session.knowledge
	var planted := 0
	for report_id in knowledge.evidence_reports(c.id):
		for r in knowledge.reports:
			if int(r["id"]) == report_id and r.get("planted", false):
				knowledge.discredit(report_id)
				planted += 1
	knowledge.clear_suspicions(c.id)
	var regime := data.get_entry("regime_types", sim.session.world.home_country().regime_type)
	var change := trust_change
	var lines: Array[String] = ["After weeks of questioning, nothing was found against %s, who has been released." % c.display_name()]
	if float(regime.get("red_tape_multiplier", 1.0)) >= 1.0:
		change += TRUST_FALSE_ARREST_DEMOCRACY
		lines.append("The case has reached the newspapers.")
	if planted > 0:
		lines.append("Looking back, part of the evidence appears to have been planted. It has been struck from the files.")
	_resent(c)
	_change_trust(change)
	lines.append("%s and the people around %s will not forget being %s." % [c.display_name(), "her" if c.gender == "female" else "him", how])
	lines.append("The government's confidence in the service has weakened.")
	report["body"] = "\n".join(lines)
	return report


func _resent(victim: Character) -> void:
	var grievance := sim.session.actors.grievance
	grievance[victim.id] = minf(float(grievance.get(victim.id, 50.0)) + GRIEVANCE_VICTIM, 100.0)
	for other in sim.session.world.characters_in(sim.session.world.home_country_id):
		if other.id == victim.id or other.status != "active":
			continue
		for f in victim.faction_ids:
			if other.faction_ids.has(f):
				grievance[other.id] = minf(float(grievance.get(other.id, 50.0)) + GRIEVANCE_CIRCLE, 100.0)
				break


## Public entry points for counter-intelligence cases (InvestigationSystem).
func resolve_arrest(c: Character) -> Dictionary:
	var report := _arrest(c)
	report_received.emit(report)
	resources_changed.emit()
	return report


func resolve_turn(c: Character, bonus: float = 0.0) -> Dictionary:
	var report := _turn(c, bonus)
	report_received.emit(report)
	resources_changed.emit()
	return report


func _turn(c: Character, bonus: float = 0.0) -> Dictionary:
	var employer := c.secret_employer
	if employer == "":
		var innocent := _order_report(c, "Approach: " + c.display_name(), "NOTHING TO TURN")
		sim.session.knowledge.clear_suspicions(c.id)
		sim.session.actors.grievance[c.id] = minf(actors.grievance_of(c) + GRIEVANCE_SNUBBED, 100.0)
		_change_trust(TRUST_TURN_INNOCENT)
		innocent["body"] = "%s had no idea what our officers meant. There is nothing to turn, and an innocent official now knows the service suspected them." % c.display_name()
		return innocent
	var country := sim.session.world.get_country(employer)
	if sim.session.rng.chance(clampf(turn_chance(c) + bonus, 0.0, 0.95)):
		sim.session.service.double_agents[c.id] = {"employer": employer, "since": sim.session.tick}
		var report := _order_report(c, "Approach: " + c.display_name(), "TURNED")
		sim.session.knowledge.add_suspicion(c.id, "foreign_agent", CONFESSION_WEIGHT, report["id"], employer)
		_change_trust(TRUST_TURNED)
		report["body"] = "Faced with the evidence, %s admitted working for the %s service and agreed to work for us instead. From now on, the %s handlers will receive only what we let through, and we will hear what they ask for." % [c.display_name(), country.adjective, country.adjective]
		return report
	var fled := _order_report(c, "Approach: " + c.display_name(), "FLED")
	_break_network(c, employer)
	c.status = "fled"
	actors._replace_commander(c)
	_change_trust(TRUST_TURN_FLED)
	fled["body"] = "%s refused, and within days fled to %s. The network is broken, but the government asks why a traitor was allowed to escape." % [c.display_name(), country.name]
	return fled


## How likely a real agent is to accept being turned (hidden from the player).
func turn_chance(c: Character) -> float:
	var p := 0.35 + 0.3 * c.get_attribute("blackmail_vulnerability") / 100.0
	for t in ["cowardly", "greedy", "opportunist", "gambler"]:
		if c.has_trait(t):
			p += 0.15
	for t in ["brave", "stubborn", "idealist"]:
		if c.has_trait(t):
			p -= 0.2
	return clampf(p, 0.15, 0.85)


func _warn(c: Character) -> Dictionary:
	var knowledge := sim.session.knowledge
	var about_plot := knowledge.suspicion(c.id, "conspiracy") >= knowledge.suspicion(c.id, "intrigue")
	var leader := sim.session.world.get_character(sim.session.world.home_country().leader_id)
	if about_plot:
		var plot := _plan_of(c, "coup_plot")
		if plot.is_empty():
			if leader != null and leader.has_trait("paranoid"):
				return _false_accusation(c, "Warning: " + c.display_name(), "accused", TRUST_WARN_FALSE)
			var dismissed := _order_report(c, "Warning: " + c.display_name(), "DISMISSED")
			sim.session.actors.grievance[c.id] = minf(actors.grievance_of(c) + GRIEVANCE_SNUBBED, 100.0)
			_change_trust(TRUST_WARN_FALSE)
			dismissed["body"] = "The government looked into the warning about %s and found nothing. Word of the accusation has spread.\nThe government's confidence in the service has weakened." % c.display_name()
			_withdraw(c, "conspiracy")
			return dismissed
		var report := _order_report(c, "Warning: " + c.display_name(), "ACTED UPON")
		var lines: Array[String] = ["Acting on our warning, the government arrested %s for conspiracy." % c.display_name()]
		lines.append_array(_break_plot(plot, c, report))
		sim.session.knowledge.add_suspicion(c.id, "conspiracy", CONFESSION_WEIGHT, report["id"])
		_take_into_custody(c)
		# The government follows up with a purge in the army.
		for other in sim.session.world.characters_in(sim.session.world.home_country_id):
			if other.status == "active" and other.in_faction("army_officers"):
				sim.session.actors.grievance[other.id] = minf(actors.grievance_of(other) + GRIEVANCE_PURGE, 100.0)
		_change_trust(TRUST_WARN_TRUE)
		lines.append("The government is grateful: its confidence in the service has grown. A purge of the officer corps has begun.")
		report["body"] = "\n".join(lines)
		return report
	var intrigue := _plan_of(c, "undermine_director")
	var result := _order_report(c, "Warning: " + c.display_name(), "ACTED UPON" if not intrigue.is_empty() else "DISMISSED")
	if not intrigue.is_empty():
		intrigue["status"] = "stopped"
		sim.session.actors.grievance[c.id] = minf(actors.grievance_of(c) + GRIEVANCE_SNUBBED, 100.0)
		_change_trust(TRUST_WARN_RIVAL_TRUE)
		result["body"] = "The leader has been told what %s is up to. Their complaints about the service will carry no weight now." % c.display_name()
	else:
		_change_trust(TRUST_WARN_RIVAL_FALSE)
		result["body"] = "The leader found the warning about %s petty. The government's confidence in the service has weakened." % c.display_name()
		_withdraw(c, "intrigue")
	return result


## A warning came to nothing: the evidence of that kind is set aside, so the
## service does not make the same accusation again on the same grounds.
func _withdraw(c: Character, kind: String) -> void:
	var s: Dictionary = sim.session.knowledge.suspicions.get(c.id, {})
	s.erase(kind)


func _reexamine(report_id: int) -> Dictionary:
	var knowledge := sim.session.knowledge
	var original := {}
	for r in knowledge.reports:
		if int(r["id"]) == report_id:
			original = r
	if original.is_empty():
		return {}
	var subject := sim.session.world.get_character(original["character_id"])
	if sources != null and int(original.get("source_id", 0)) > 0:
		sources.on_reexamined(original, original.get("planted", false))
	if original.get("planted", false):
		knowledge.discredit(report_id)
		var country := sim.session.world.get_country(str(original.get("planted_by", "")))
		var by := "the %s service" % country.adjective if country != null else "a foreign service"
		var report := _order_report(subject, "Source re-examined: IR-%04d" % report_id, "STRUCK OFF")
		report["body"] = "The source of report IR-%04d on %s was planted by %s. The report has been struck from the files, and the suspicions it raised have been withdrawn." % [report_id, subject.display_name(), by]
		return report
	var holds := _order_report(subject, "Source re-examined: IR-%04d" % report_id, "HOLDS UP")
	holds["body"] = "The source of report IR-%04d on %s has been checked again. It holds up." % [report_id, subject.display_name()]
	return holds


# --- Double agents -----------------------------------------------------------

func on_month(_sim: Simulation) -> void:
	var service := sim.session.service
	for agent_id in service.double_agents.keys():
		var c := sim.session.world.get_character(agent_id)
		var employer := str(service.double_agents[agent_id]["employer"])
		if c == null or c.status != "active":
			service.double_agents.erase(agent_id)
			continue
		var country := sim.session.world.get_country(employer)
		if sim.session.rng.chance(DOUBLE_BLOWN_CHANCE):
			service.double_agents.erase(agent_id)
			c.status = "vanished"
			actors._replace_commander(c)
			_change_trust(TRUST_DOUBLE_BLOWN)
			var gone := _order_report(c, "Double agent lost: " + c.display_name(), "LOST")
			gone["body"] = "%s has vanished. The %s service must have found out." % [c.display_name(), country.adjective]
			report_received.emit(gone)
			continue
		if sim.session.rng.chance(DOUBLE_REPORT_CHANCE):
			report_received.emit(_double_agent_report(c, country))


## A turned agent reveals another of their service's agents, or one of its plants.
func _double_agent_report(agent: Character, country: Country) -> Dictionary:
	var knowledge := sim.session.knowledge
	var report := _order_report(agent, "From our double agent %s" % agent.display_name(), "")
	for other in sim.session.world.characters_in(sim.session.world.home_country_id):
		if other.id != agent.id and other.status == "active" and other.secret_employer == country.id \
				and not sim.session.service.double_agents.has(other.id) and knowledge.suspicion(other.id, "foreign_agent") < 0.9:
			knowledge.add_suspicion(other.id, "foreign_agent", DOUBLE_TIP_WEIGHT, report["id"], country.id)
			report["body"] = "%s reports that the %s service also runs %s." % [agent.display_name(), country.adjective, other.display_name()]
			return report
	for r in knowledge.reports:
		if r.get("planted", false) and not r.get("discredited", false) and str(r.get("planted_by", "")) == country.id:
			var subject := sim.session.world.get_character(r["character_id"])
			knowledge.discredit(int(r["id"]))
			report["body"] = "%s reports that the %s service planted the report IR-%04d on %s. It has been struck from the files." % [agent.display_name(), country.adjective, int(r["id"]), subject.display_name()]
			return report
	report["body"] = "%s reports that the %s handlers are quiet. Nothing new." % [agent.display_name(), country.adjective]
	return report


# --- Helpers -----------------------------------------------------------------

func _order_report(c: Character, title: String, stamp: String) -> Dictionary:
	return sim.session.knowledge.add_report(sim.session.tick, c.id if c != null else "", title, "", {"kind": "order", "stamp": stamp})


func _change_trust(amount: int) -> void:
	sim.session.service.trust = clampi(sim.session.service.trust + amount, 0, 100)


func _is_commander(c: Character) -> bool:
	for g: Group in sim.session.world.groups.values():
		if g.commander_id == c.id:
			return true
	return false
