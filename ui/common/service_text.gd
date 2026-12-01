class_name ServiceText
extends RefCounted
## Text for the service's resources and agenda, shared by the map and the desk.


## "Funds 80k · Man-hours 40 of 96 free · Red tape 3 · Trust 50"
static func resources_line() -> String:
	var s: GameSession = GameState.session
	var capacity := ServiceState.man_hours_capacity(s.world)
	var free: int = GameState.opportunities.man_hours_free() if GameState.opportunities != null else capacity
	return "Funds %dk  ·  Man-hours %d of %d free  ·  Red tape %d  ·  Trust %d" % [
		s.service.money, free, capacity, s.service.red_tape, s.service.trust]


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
		"[color=#8b1a1a]Review on %s[/color]" % s.date_at(int(agenda["review"])).format_long(),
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
			var mark := "[color=#2e6b34]✔[/color]" if done else "☐"
			lines.append("%s %s  [color=#5a554c](%d/%d)[/color]" % [mark, o["text"], p[0], p[1]])
	return "\n".join(lines)


## "Costs 4k funds · 10 man-hours a week · 1 red tape"
static func cost_line(cost: Dictionary) -> String:
	var parts: Array[String] = []
	if int(cost.get("money", 0)) > 0:
		parts.append("%dk funds" % int(cost["money"]))
	if int(cost.get("man_hours", 0)) > 0:
		parts.append("%d man-hours a week" % int(cost["man_hours"]))
	if int(cost.get("red_tape", 0)) > 0:
		parts.append("%d red tape" % int(cost["red_tape"]))
	return "Costs " + (" · ".join(parts) if not parts.is_empty() else "nothing")
