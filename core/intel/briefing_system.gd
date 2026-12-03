class_name BriefingSystem
extends RefCounted
## BRIEFINGS (GDD section 34): three regular papers that keep the Director
## oriented.
##
## THE WEEK: every Monday, a digest of what happened in the world in the last
## seven days (all news reports), with the great powers' posture and the home
## country's mood. Quiet weeks send nothing.
## SITUATION REPORT: on the first day and every five years, the country and the
## service in figures; later ones also sum up the past five years.
## THE DEPUTY'S ADVICE: on the first of each month, what the deputy would do:
## money, programmes, renewals, cuts, sources in danger, people we could ask
## for something, aims not met. Sent only when there is something to say.

signal report_received(report: Dictionary)

const SITUATION_DAYS := 5 * 365
const WEEK_DAYS := 7

var sim: Simulation
var data: DataRegistry
## Set by GameState (optional).
var holds: HoldSystem = null
var aims: AimsSystem = null
var community: CommunitySystem = null
var escalation: EscalationSystem = null


func _init(p_sim: Simulation, p_data: DataRegistry) -> void:
	sim = p_sim
	data = p_data


func on_day(_sim: Simulation) -> void:
	var session := sim.session
	var day := session.tick / GameSession.HOURS_PER_DAY
	var last := int(session.service.aim_results.get("situation", -1))
	if last < 0 or day - last >= SITUATION_DAYS:
		situation_report()
	if session.weekday() == 0 and day > 0:
		week()


func on_month(_sim: Simulation) -> void:
	deputy_advice()


func _send(title: String, body: String, stamp: String, character_id: String = "") -> Dictionary:
	var report := sim.session.knowledge.add_report(sim.session.tick, character_id, title, body, {"kind": "briefing", "stamp": stamp})
	report_received.emit(report)
	return report


# --- The week ---------------------------------------------------------------------------

func week() -> Dictionary:
	var session := sim.session
	var since := session.tick - WEEK_DAYS * GameSession.HOURS_PER_DAY
	var items: Array[String] = []
	for r in session.knowledge.reports:
		if int(r["tick"]) > since and str(r.get("kind", "")) == "news":
			items.append("%s  %s" % [session.date_at(int(r["tick"])).format_iso().substr(5), r["title"]])
	if items.is_empty():
		return {}
	var lines: Array[String] = ["[b]IN THE WORLD[/b]"]
	for line in items:
		lines.append("- " + line)
	var home := session.world.home_country()
	lines.append("")
	lines.append("[b]AT HOME[/b]")
	lines.append("Stability %d/100. The government's confidence in the service: %d/100." % [home.stability, session.service.trust])
	if escalation != null and not escalation.powers().is_empty():
		var postures: Array[String] = []
		for id in escalation.powers():
			var c := session.world.get_country(str(id))
			postures.append("%s at rung %d (as shown)" % [c.name, int(escalation.state_of(str(id))["shown"])])
		lines.append("")
		lines.append("[b]THE GREAT POWERS[/b]")
		lines.append(", ".join(postures) + ".")
	return _send("The week to %s" % session.date.format_long(), "\n".join(lines), "DIGEST")


# --- Situation report ------------------------------------------------------------------

func situation_report() -> Dictionary:
	var session := sim.session
	var service := session.service
	var world := session.world
	var home := world.home_country()
	var day := session.tick / GameSession.HOURS_PER_DAY
	var first := int(service.aim_results.get("situation", -1)) < 0
	var lines: Array[String] = ["[b]THE COUNTRY[/b]"]
	var leader := world.get_character(home.leader_id)
	lines.append("%s, %s. Head of state: %s. Stability %d/100; security service %d/100." % [home.name,
			str(data.get_entry("regime_types", home.regime_type).get("name", home.regime_type)).to_lower(),
			leader.display_name() if leader != null else "none", home.stability, home.counterintel_strength])
	if aims != null:
		lines.append("National aims: %s." % aims.describe(home.id))
	lines.append("")
	lines.append("[b]THE SERVICE[/b]")
	lines.append("Funds %s, dark money %s. Confidence %d/100. Warrants %d." % [CommunitySystem._m(service.money), CommunitySystem._m(service.illicit), service.trust, service.red_tape])
	var sources := service.active_sources().size()
	var stations: int = (session.stations.get("stations", {}) as Dictionary).size()
	var sections: int = (session.sections.get("sections", {}) as Dictionary).size()
	lines.append("Stations %d, sections %d, sources %d, branches %d." % [stations, sections, sources, session.agency.branches.size()])
	if holds != null:
		var held := 0
		for id in service.holds:
			var c := world.get_character(str(id))
			if c != null and holds.hold(c) >= 25:
				held += 1
		lines.append("People we hold 25 or more: %d." % held)
	if not first:
		var since := session.tick - SITUATION_DAYS * GameSession.HOURS_PER_DAY
		var news := 0
		var reviews := 0
		var gained := 0
		for r in session.knowledge.reports:
			if int(r["tick"]) > since and str(r.get("kind", "")) == "news":
				news += 1
		for r in service.reviews:
			if int(r["tick"]) > since:
				reviews += 1
				gained += int(r["trust_change"])
		lines.append("")
		lines.append("[b]THE PAST FIVE YEARS[/b]")
		lines.append("%d events in the news. %d government reviews, confidence %+d over them. Directors: %d so far." % [news, reviews, gained, session.agency.chiefs.size()])
	service.aim_results["situation"] = day
	return _send("Situation report, %d" % session.date.year, "\n".join(lines), "SITUATION")


# --- The deputy's advice -----------------------------------------------------------------

func advice() -> Array[String]:
	var session := sim.session
	var service := session.service
	var agency := session.agency
	var world := session.world
	var items: Array[String] = []
	if service.money < 100:
		items.append("Money is short (%s). Launder dark money, or ask someone we hold to find us some." % CommunitySystem._m(service.money))
	if community != null:
		if not agency.downsizing.is_empty():
			items.append("The government still waits for our answer on cuts.")
		for id in agency.renewals:
			items.append("Our %s needs fresh money, or it will run down." % str(data.get_entry("capabilities", str(id)).get("name", id)).to_lower())
		if agency.programmes.size() < CommunitySystem.MAX_PROGRAMMES and service.money > CommunitySystem.CAPABILITY_COST * 3:
			items.append("We can afford another programme: a capability, training or hiring.")
		if service.illicit > 300:
			items.append("We sit on %s of dark money; laundering it would fill the budget." % CommunitySystem._m(service.illicit))
	for s in service.active_sources():
		if float(s.get("exposure", 0.0)) >= 70.0:
			var c := world.get_character(str(s["character_id"]))
			if c != null:
				items.append("%s is close to being caught. Bring them home, or drop them." % c.display_name())
	if holds != null:
		var ready := 0
		var example := ""
		for id in service.holds:
			var c := world.get_character(str(id))
			if c == null:
				continue
			for n in holds.nudges_for(c):
				if holds.nudge_blocker(c, n) == "":
					ready += 1
					if example == "":
						example = "%s could be asked to %s" % [c.display_name(), str(n["name"]).to_lower()]
					break
		if ready > 0:
			items.append("We hold %d person(s) well enough to ask something of them: %s." % [ready, example])
	if aims != null:
		for id in aims.aims_of(world.home_country_id):
			if not aims.is_met(str(id)):
				items.append("Aim not met yet: %s. %s" % [str(data.get_entry("national_aims", id).get("name", id)).to_lower(), data.get_entry("national_aims", id).get("description", "")])
	return items


func deputy_advice() -> Dictionary:
	var items := advice()
	if items.is_empty():
		return {}
	var lines: Array[String] = ["What I would look at this month:"]
	for line in items:
		lines.append("- " + line)
	return _send("The deputy's advice", "\n".join(lines), "MEMO")
