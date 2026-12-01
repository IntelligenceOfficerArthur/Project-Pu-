extends Control
## Temporary debug screen: the clock with pause and speed controls, a browser
## for the generated world, the opportunities that come in, and reports.
## Keys: Space = pause/resume, 1-4 = speed.

var _clock_label: Label
var _pause_button: Button
var _speed_buttons: Array[Button] = []
var _country_list: ItemList
var _character_list: ItemList
var _opportunity_list: ItemList
var _report_list: ItemList
var _accept_button: Button
var _decline_button: Button
var _reveal_check: CheckBox
var _details: RichTextLabel
var _status_label: Label
var _resources_label: Label

var _country_ids: Array[String] = []
## Each entry: {"kind": "character" or "group", "id": ...}
var _entries: Array[Dictionary] = []
var _opportunity_ids: Array[int] = []
var _report_ids: Array[int] = []
## What the details panel shows, so it can be refreshed: {"kind": ..., "id": ...}
var _shown: Dictionary = {}


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Palette.PAPER
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	root.add_child(_build_top_bar())

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 10)
	root.add_child(columns)

	# Left: countries, opportunities, reports.
	var left := _make_column(columns, 0.9)
	_country_list = _make_list(left, "COUNTRIES", 1.0)
	_country_list.item_selected.connect(_on_country_selected)
	_opportunity_list = _make_list(left, "OPPORTUNITIES", 1.0)
	_opportunity_list.item_selected.connect(_on_opportunity_selected)
	var buttons := HBoxContainer.new()
	left.add_child(buttons)
	_accept_button = _make_button(buttons, "Accept", _on_accept_pressed)
	_decline_button = _make_button(buttons, "Decline", _on_decline_pressed)
	_report_list = _make_list(left, "REPORTS", 0.8)
	_report_list.item_selected.connect(_on_report_selected)

	# Middle: people of the selected country.
	var middle := _make_column(columns, 1.0)
	_character_list = _make_list(middle, "PEOPLE", 1.0)
	_character_list.item_selected.connect(_on_character_selected)

	# Right: details.
	var right := _make_column(columns, 1.4)
	_reveal_check = CheckBox.new()
	_reveal_check.text = "Reveal hidden truth (debug)"
	_reveal_check.add_theme_color_override("font_color", Palette.INK_FADED)
	_reveal_check.toggled.connect(func(_on: bool) -> void: _refresh_details())
	right.add_child(_reveal_check)
	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_theme_color_override("default_color", Palette.INK)
	right.add_child(_details)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Palette.INK_FADED)
	root.add_child(_status_label)

	EventBus.time_advanced.connect(func(_tick: int) -> void: _refresh_clock())
	EventBus.speed_changed.connect(func(_speed: int, _paused: bool) -> void: _refresh_clock())
	EventBus.opportunities_changed.connect(_fill_opportunities)
	EventBus.report_received.connect(_on_report_received)
	for sig in [EventBus.resources_changed, EventBus.agenda_set, EventBus.review_completed]:
		sig.connect(func(_a = null) -> void: _refresh_service())
	EventBus.dismissed.connect(func(reason: String) -> void: _status_label.text = reason)
	EventBus.game_ended.connect(func() -> void: _status_label.text = "The game has ended.")

	_fill_countries()
	_fill_opportunities()
	_fill_reports()
	_refresh_clock()
	_refresh_service()
	var home_index := _country_ids.find(GameState.session.world.home_country_id)
	if home_index >= 0:
		_country_list.select(home_index)
		_on_country_selected(home_index)


# --- Building blocks ---------------------------------------------------------

func _build_top_bar() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	_clock_label = Label.new()
	_clock_label.custom_minimum_size = Vector2(340, 0)
	_clock_label.add_theme_font_size_override("font_size", 20)
	_clock_label.add_theme_color_override("font_color", Palette.INK)
	bar.add_child(_clock_label)
	_pause_button = _make_button(bar, "Pause", GameState.toggle_pause)
	for i in range(1, GameState.MAX_SPEED + 1):
		_speed_buttons.append(_make_button(bar, ">".repeat(i), GameState.set_speed.bind(i)))
	_make_button(bar, "+1 day", GameState.advance_hours.bind(24))
	_resources_label = Label.new()
	_resources_label.add_theme_color_override("font_color", Palette.INK)
	_resources_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resources_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar.add_child(_resources_label)
	_make_button(bar, "Agenda", func() -> void: _show({"kind": "agenda", "id": ""}))
	_make_button(bar, "Plots", func() -> void: _show({"kind": "plots", "id": ""}))
	_make_button(bar, "Map", func() -> void: get_tree().change_scene_to_file(PhaseManager.MAP_SCENE))
	_make_button(bar, "Save", _on_save_pressed)
	_make_button(bar, "Main Menu", PhaseManager.return_to_main_menu)
	return bar


func _make_column(parent: Node, ratio: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = ratio
	parent.add_child(column)
	return column


func _make_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _make_list(parent: Node, heading: String, ratio: float) -> ItemList:
	var label := Label.new()
	label.text = heading
	label.add_theme_color_override("font_color", Palette.INK_FADED)
	parent.add_child(label)
	var list := ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.size_flags_stretch_ratio = ratio
	parent.add_child(list)
	return list


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE:
			GameState.toggle_pause()
		KEY_1, KEY_2, KEY_3, KEY_4:
			GameState.set_speed(key.keycode - KEY_0)
		_:
			return
	get_viewport().set_input_as_handled()


func _refresh_service() -> void:
	_resources_label.text = ServiceText.resources_line()
	_fill_reports()
	_update_opportunity_buttons()
	if _shown.get("kind") in ["agenda", "opportunity"]:
		_refresh_details()


func _refresh_clock() -> void:
	var s: GameSession = GameState.session
	var weekday: String = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][s.weekday()]
	_clock_label.text = "%s %s" % [weekday, s.format_datetime()]
	_pause_button.text = "Resume" if GameState.paused else "Pause"
	for i in _speed_buttons.size():
		_speed_buttons[i].disabled = (i + 1) == GameState.speed


# --- Lists -------------------------------------------------------------------

func _fill_countries() -> void:
	var world: World = GameState.session.world
	_country_list.clear()
	_country_ids.clear()
	for c: Country in world.countries.values():
		var label := c.name
		if c.id == world.home_country_id:
			label += "  [HOME]"
		elif c.is_superpower:
			label += "  [SUPERPOWER]"
		_country_list.add_item(label)
		_country_ids.append(c.id)


func _fill_opportunities() -> void:
	var board: OpportunityBoard = GameState.session.opportunities
	_opportunity_list.clear()
	_opportunity_ids.clear()
	for o: Dictionary in board.entries.values():
		var prefix := "[working] " if o["status"] == OpportunityBoard.IN_PROGRESS else ""
		if not Data.get_entry("opportunities", o["template"]).get("trace", []).is_empty():
			prefix += "[sign] "
		_opportunity_list.add_item(prefix + str(o["title"]))
		_opportunity_ids.append(int(o["id"]))
	_update_opportunity_buttons()
	if _shown.get("kind") == "opportunity":
		_refresh_details()


func _fill_reports() -> void:
	var knowledge: Knowledge = GameState.session.knowledge
	_report_list.clear()
	_report_ids.clear()
	for i in range(knowledge.reports.size() - 1, -1, -1):   # newest first
		var r := knowledge.reports[i]
		_report_list.add_item("%s  %s" % [GameState.session.date_at(r["tick"]).format_iso(), r["title"]])
		_report_ids.append(int(r["id"]))


func _update_opportunity_buttons() -> void:
	var o := _selected_opportunity()
	var open: bool = not o.is_empty() and o["status"] == OpportunityBoard.OPEN
	_accept_button.disabled = not open or GameState.opportunities.shortfall(o) != ""
	_decline_button.disabled = not open


func _selected_opportunity() -> Dictionary:
	if _shown.get("kind") != "opportunity":
		return {}
	return GameState.session.opportunities.get_opportunity(int(_shown["id"]))


# --- Selection ---------------------------------------------------------------

func _on_country_selected(index: int) -> void:
	var world: World = GameState.session.world
	var country := world.get_country(_country_ids[index])
	_character_list.clear()
	_entries.clear()
	var commanders := {}
	for g in world.groups_in(country.id):
		commanders[g.commander_id] = true
	for c in world.characters_in(country.id):
		if commanders.has(c.id):
			continue
		var label := c.display_name()
		if c.id == world.player_character_id:
			label += "  (YOU)"
		_character_list.add_item(label)
		_entries.append({"kind": "character", "id": c.id})
	for g in world.groups_in(country.id):
		var commander := world.get_character(g.commander_id)
		_character_list.add_item("%s — %s  (+%d)" % [g.name, commander.display_name(), g.member_names.size()])
		_entries.append({"kind": "group", "id": g.id})
	_show({"kind": "country", "id": country.id})


func _on_character_selected(index: int) -> void:
	_show(_entries[index])


func _on_opportunity_selected(index: int) -> void:
	_show({"kind": "opportunity", "id": _opportunity_ids[index]})


func _on_report_selected(index: int) -> void:
	_show({"kind": "report", "id": _report_ids[index]})


func _show(what: Dictionary) -> void:
	_shown = what
	_refresh_details()
	_update_opportunity_buttons()


func _refresh_details() -> void:
	var world: World = GameState.session.world
	match _shown.get("kind", ""):
		"country":
			_details.text = _describe_country(world.get_country(_shown["id"]))
		"character":
			_details.text = _describe_character(world.get_character(_shown["id"]))
		"group":
			_details.text = _describe_group(world.get_group(_shown["id"]))
		"opportunity":
			_details.text = _describe_opportunity(GameState.session.opportunities.get_opportunity(_shown["id"]))
		"report":
			_details.text = _describe_report(int(_shown["id"]))
		"agenda":
			_details.text = ServiceText.agenda_bbcode()
		"plots":
			_details.text = _describe_plots()
		_:
			_details.text = ""


# --- Descriptions ------------------------------------------------------------

func _heading(text: String) -> String:
	return "[b][font_size=22]%s[/font_size][/b]" % text


func _describe_country(c: Country) -> String:
	var leader := GameState.session.world.get_character(c.leader_id)
	var lines: Array[String] = [
		_heading(c.name),
		"Capital: %s" % c.capital,
		"Regime: %s" % Data.get_entry("regime_types", c.regime_type).get("name", c.regime_type),
		"Bloc: %s" % Data.get_entry("blocs", c.bloc).get("name", c.bloc),
		"Culture: %s" % Data.get_entry("cultures", c.culture_id).get("name", c.culture_id),
		"Population: %.1f million" % c.population_millions,
		"Stability %d · Counter-intelligence %d" % [c.stability, c.counterintel_strength],
		"Leader: %s" % (leader.display_name() if leader != null else "—"),
	]
	return "\n".join(lines)


func _describe_group(g: Group) -> String:
	var lines: Array[String] = [
		_heading(g.name),
		"[i]%s[/i]" % Data.get_entry("groups", g.type_id).get("description", ""),
		"%d people" % g.size(),
		"",
		"[b]COMMANDER[/b]",
		_describe_character(GameState.session.world.get_character(g.commander_id)),
		"",
		"[b]Members[/b] [color=#5a554c](background, no dossier)[/color]",
	]
	for member in g.member_names:
		lines.append("  " + member)
	return "\n".join(lines)


func _describe_character(c: Character) -> String:
	var world: World = GameState.session.world
	var knowledge: Knowledge = GameState.session.knowledge
	var reveal := _reveal_check.button_pressed
	var lines: Array[String] = [
		_heading(c.display_name()),
		"%s, %s" % [Data.get_entry("roles", c.role).get("name", c.role), world.get_country(c.country_id).name],
		"%s, age %d" % [c.gender.capitalize(), c.age_in(GameState.session.date.year)],
		"",
		"[b]Factions[/b]",
	]
	for f in c.faction_ids:
		lines.append("  " + str(Data.get_entry("factions", f).get("name", f)))

	lines.append("")
	lines.append("[b]Traits[/b]")
	for t in c.trait_ids:
		var entry := Data.get_entry("traits", t)
		var known := knowledge.knows_trait(c.id, entry)
		if known or reveal:
			var line := "  %s — [i]%s[/i]" % [entry.get("name", t), entry.get("description", "")]
			if not known:
				line = "[color=#8b1a1a]%s  [hidden][/color]" % line
			elif entry.get("visibility") == "secret":
				line += "  [color=#8b1a1a](secret, discovered)[/color]"
			lines.append(line)
	if c.id != world.player_character_id:
		lines.append("  [color=#5a554c]Other secrets may remain undiscovered.[/color]")

	var suspicion_lines: Array[String] = []
	for kind_entry in Data.get_all("suspicions"):
		var kind := str(kind_entry["id"])
		var level := knowledge.suspicion(c.id, kind)
		if level <= 0.0:
			continue
		var evidence: int = knowledge.suspicions[c.id][kind].size()
		var label := str(kind_entry["name"])
		var detail := knowledge.suspicion_detail(c.id, kind)
		if kind == "foreign_agent" and detail != "":
			label += " (%s)" % world.get_country(detail).name
		var text := "  %s: %s  [color=#5a554c](%d piece%s of evidence)[/color]" % [
				label, Knowledge.suspicion_words(level), evidence, "" if evidence == 1 else "s"]
		if level >= 0.63:
			text = "[color=#8b1a1a]%s[/color]" % text
		if reveal:
			var truly := not GameState.opportunities.involvement(c, kind).is_empty()
			text += "  [color=#8b1a1a][%s][/color]" % ("TRUE" if truly else "FALSE")
		suspicion_lines.append(text)
	if not suspicion_lines.is_empty():
		lines.append("")
		lines.append("[b]Suspicions[/b]")
		lines.append_array(suspicion_lines)

	lines.append("")
	lines.append("[b]Assessment[/b]")
	for a in Data.get_all("character_attributes"):
		var assessment := knowledge.describe(c.id, a)
		var text := "  %s: %s" % [a["name"], assessment]
		if assessment == Likelihood.UNKNOWN:
			text = "[color=#5a554c]%s[/color]" % text
		if reveal:
			text += "  [color=#8b1a1a][true: %d][/color]" % c.get_attribute(str(a["id"]))
		lines.append(text)

	if reveal:
		lines.append("")
		lines.append("[color=#8b1a1a][b]Hidden truth[/b]")
		var grievance := GameState.actors.grievance_of(c)
		lines.append("  Grievance: %d" % roundi(grievance))
		lines.append("  Coup readiness: %d (plots at %d)" % [roundi(Motives.coup_readiness(c, grievance)), roundi(Motives.COUP_READINESS)])
		lines.append("  Espionage readiness: %d (sells out at %d)" % [roundi(Motives.espionage_readiness(c)), roundi(Motives.ESPIONAGE_READINESS)])
		if c.secret_employer != "":
			lines.append("  SECRETLY WORKS FOR: %s" % world.get_country(c.secret_employer).name)
		var plan: Dictionary = GameState.session.actors.plan_involving(c.id)
		if not plan.is_empty():
			lines.append("  Involved in: %s (%s)" % [Data.get_entry("actor_plans", plan["type"]).get("name", ""), plan["status"]])
		lines.append("[/color]")

	var reports := knowledge.reports_on(c.id)
	if not reports.is_empty():
		lines.append("")
		lines.append("[b]Reports[/b]")
		for r in reports:
			lines.append("  %s: %s" % [GameState.session.date_at(r["tick"]).format_long(), str(r["body"]).replace("\n", " ")])
	return "\n".join(lines)


func _describe_plots() -> String:
	if not _reveal_check.button_pressed:
		return "[i]Plans are hidden. Tick \"Reveal hidden truth (debug)\" to see them.[/i]"
	var world: World = GameState.session.world
	var state: ActorState = GameState.session.actors
	var lines: Array[String] = [_heading("Hidden plans (debug)")]
	if state.plans.is_empty():
		lines.append("[i]No plans yet.[/i]")
	var plans: Array = state.plans.values()
	plans.reverse()
	for p: Dictionary in plans:
		var def := Data.get_entry("actor_plans", p["type"])
		var owner := world.get_character(p["owner_id"])
		var header := "[b]%s[/b] by %s — %s" % [def.get("name", p["type"]), owner.display_name() if owner else "?", p["status"]]
		if p["target_id"] != "":
			header += ", target %s" % world.get_character(p["target_id"]).display_name()
		if not p["members"].is_empty():
			header += ", %d conspirators" % p["members"].size()
		lines.append("")
		lines.append(header)
		if p["status"] == "active":
			var step: Dictionary = def["steps"][p["step"]]
			lines.append("  Now: %s (due %s)" % [step["name"], GameState.session.date_at(int(p["step_due"])).format_long()])
		for entry in p["log"]:
			lines.append("  [color=#5a554c]%s[/color]" % entry)
	return "\n".join(lines)


func _describe_opportunity(o: Dictionary) -> String:
	if o.is_empty():
		return "[i]This opportunity is gone.[/i]"
	var s: GameSession = GameState.session
	var template := Data.get_entry("opportunities", o["template"])
	var lines: Array[String] = [_heading(str(template.get("name", ""))), "", str(o["text"]), ""]
	var sign := GameState.opportunities._sign_kind(template)
	if sign != "":
		lines.append("A possible sign of: %s." % str(Data.get_entry("suspicions", sign).get("name", sign)).to_lower())
	lines.append("Risk: %s." % GameState.opportunities.risk_words(o))
	if _reveal_check.button_pressed and o.get("planted", false):
		lines.append("[color=#8b1a1a][PLANTED by %s][/color]" % s.world.get_country(o["planted_by"]).name)
	lines.append(ServiceText.cost_line(o.get("cost", {})))
	if o["status"] == OpportunityBoard.OPEN:
		var missing := GameState.opportunities.shortfall(o)
		if missing != "":
			lines.append("[color=#8b1a1a]%s[/color]" % missing)
		lines.append("Takes %d days if accepted." % int(template.get("duration_days", 0)))
		lines.append("[color=#8b1a1a]Expires %s.[/color]" % s.date_at(int(o["expires"])).format_long())
	else:
		lines.append("[color=#8b1a1a]Under way. Report due %s.[/color]" % s.date_at(int(o["completes"])).format_long())
	return "\n".join(lines)


func _describe_report(id: int) -> String:
	for r in GameState.session.knowledge.reports:
		if int(r["id"]) == id:
			var date := GameState.session.date_at(r["tick"]).format_long()
			var text := "%s\n%s\n\n%s" % [_heading(str(r["title"])), date, r["body"]]
			if _reveal_check.button_pressed and r.get("planted", false):
				text += "\n\n[color=#8b1a1a][This report was planted: disinformation][/color]"
			return text
	return ""


# --- Actions -----------------------------------------------------------------

func _on_accept_pressed() -> void:
	var o := _selected_opportunity()
	if not o.is_empty() and GameState.opportunities.accept(int(o["id"])):
		_status_label.text = "Accepted: %s" % o["title"]
		_fill_opportunities()


func _on_decline_pressed() -> void:
	var o := _selected_opportunity()
	if not o.is_empty() and GameState.opportunities.decline(int(o["id"])):
		_status_label.text = "Declined: %s" % o["title"]
		_shown = {}
		_details.text = ""
		_fill_opportunities()


func _on_report_received(report: Dictionary) -> void:
	_status_label.text = "Report received: %s" % report["title"]
	_fill_reports()
	if _shown.get("kind") in ["character", "group"]:
		_refresh_details()


func _on_save_pressed() -> void:
	var err: Error = GameState.save_game()
	_status_label.text = "Saved." if err == OK else "Save failed: %s" % error_string(err)
