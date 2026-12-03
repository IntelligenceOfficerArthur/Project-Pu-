class_name ServiceText
extends RefCounted
## Text for the service's resources and agenda, shared by the map and the desk.


## "0.80M · Hours 40/96 · Warrants 2/4 · Trust firm · Attention 3/7" (warrants left / granted
## this month; attention: matters the Director follows / can follow with full care)
## The currencies are numbers (the player budgets with them); the government's
## confidence is words: the number behind it stays hidden.
static func resources_line() -> String:
	var s: GameSession = GameState.session
	var capacity := ServiceState.man_hours_capacity(s.world, int(s.mod("man_hours")))
	var free: int = GameState.opportunities.man_hours_free() if GameState.opportunities != null else capacity
	var quota: int = GameState.opportunities.warrant_quota() if GameState.opportunities != null else s.service.red_tape
	var money := millions(s.service.money)
	if s.service.illicit > 0:
		money += " (+%s dark)" % millions(s.service.illicit)
	return "%s · Hours %d/%d · Warrants %d/%d · Trust %d · Attention %.0f/%.0f" % [
		money, free, capacity, s.service.red_tape, quota, s.service.trust,
		Attention.used(s), Attention.capacity(s)]


static func resources_tip() -> String:
	return "Trust: the government's confidence, 0-100. Below %d it demands cuts; below %d at a review the Director is dismissed. It also sets the budget and the monthly warrants." % [
			CommunitySystem.DOWNSIZE_TRUST, AgendaSystem.DISMISSAL_TRUST]


## The government's confidence in the service, in words.
static func trust_words(trust: int) -> String:
	if trust >= 80:
		return "strong"
	if trust >= 60:
		return "firm"
	if trust >= 40:
		return "shaky"
	if trust >= 25:
		return "weak"
	return "almost gone"


## The current agenda as BBCode: priorities, objectives with progress, review date.
static func agenda_bbcode() -> String:
	var s: GameSession = GameState.session
	var agenda := s.service.agenda
	if s.service.end_reason != "":
		return "[b]DISMISSED[/b]\n%s" % s.service.end_reason
	if agenda.is_empty():
		return "[i]No agenda yet.[/i]"
	var lines: Array[String] = [
		"[b]GOVERNMENT AGENDA[/b]",
		"[color=#d9573f]Review on %s[/color]" % s.date_at(int(agenda["review"])).format_long(),
	]
	for priority_id in agenda["priorities"]:
		var priority := Data.get_entry("agenda_priorities", priority_id)
		lines.append("")
		lines.append("[b]%s[/b]" % priority.get("name", priority_id))
		lines.append("[i]%s[/i]" % priority.get("description", ""))
		for o in agenda["objectives"]:
			if o["priority"] != priority_id:
				continue
			var p: Array[int] = GameState.agenda.progress(o)
			var done := p[0] >= p[1]
			var mark := "[color=#6fbf73][x][/color]" if done else "[ ]"
			lines.append("%s %s  [color=#8b919a](%d of %d)[/color]" % [mark, o["text"], p[0], p[1]])
	lines.append("")
	lines.append("[i]The government's confidence: %s (%d/100).[/i]" % [trust_words(s.service.trust), s.service.trust])
	return "\n".join(lines)


## "4k · 10 h · 1 tape": a short cost for buttons.
static func cost_short(cost: Dictionary) -> String:
	var parts: Array[String] = []
	if int(cost.get("money", 0)) > 0:
		parts.append(millions(int(cost["money"])))
	if int(cost.get("man_hours", 0)) > 0:
		parts.append("%d h" % int(cost["man_hours"]))
	if int(cost.get("red_tape", 0)) > 0:
		parts.append("%d warrant%s" % [int(cost["red_tape"]), "" if int(cost["red_tape"]) == 1 else "s"])
	return " · ".join(parts) if not parts.is_empty() else "free"


## "Costs 4k funds · 10 man-hours a week · 1 warrant"
static func cost_line(cost: Dictionary) -> String:
	var parts: Array[String] = []
	if int(cost.get("money", 0)) > 0:
		parts.append(millions(int(cost["money"])))
	if int(cost.get("man_hours", 0)) > 0:
		parts.append("%d man-hours a week" % int(cost["man_hours"]))
	if int(cost.get("red_tape", 0)) > 0:
		parts.append("%d warrant%s" % [int(cost["red_tape"]), "" if int(cost["red_tape"]) == 1 else "s"])
	return "Costs " + (" · ".join(parts) if not parts.is_empty() else "nothing")


## For the map's side panel: case files waiting for a decision, and the latest news.
static func pending_bbcode() -> String:
	var session: GameSession = GameState.session
	var lines: Array[String] = []
	var waiting := session.story.open_threads().filter(func(t: Dictionary) -> bool:
		return str(t["stage"]) != "" and int(t["busy_until"]) == 0)
	if not waiting.is_empty():
		lines.append("[b]WAITING FOR YOUR DECISION[/b] (open the Desk)")
		for t in waiting:
			lines.append("[color=#d9573f]%s[/color], by %s" % [t["title"], session.date_at(int(t["decide_by"])).format_long()])
		lines.append("")
	var news: Array = session.knowledge.reports.filter(func(r: Dictionary) -> bool: return r.get("kind") == "news")
	if not news.is_empty():
		lines.append("[b]LATEST NEWS[/b]")
		for r in news.slice(maxi(0, news.size() - 3)):
			lines.append("%s: %s" % [session.date_at(int(r["tick"])).format_iso(), r["title"]])
	return "\n".join(lines)


## 500 -> "0.50M" (money is counted in thousands).
static func millions(thousands: int) -> String:
	return "%.2fM" % (thousands / 1000.0)
