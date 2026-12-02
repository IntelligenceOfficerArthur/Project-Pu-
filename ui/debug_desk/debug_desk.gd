extends Control
## The Director's desk: files on the left (countries, proposals, reports), case
## files and people in the middle, the open document on the right, typed on paper.
## Keys: Space = pause/resume, 1-4 = speed, F12 = developer view (debug builds).

const DESK := Color("#2a2420")
const DESK_LIGHT := Color("#d9ceb2")
const LIST_BG := Color("#3a322b")

var _clock_label: Label
var _pause_button: Button
var _speed_buttons: Array[Button] = []
var _country_list: ItemList
var _character_list: ItemList
var _opportunity_list: ItemList
var _report_list: ItemList
var _thread_list: ItemList
var _thread_ids: Array[int] = []
var _accept_button: Button
var _decline_button: Button
var _illegal_button: Button
var _plots_button: Button
var _debug_label: Label
var _doc: DocumentView
## Order buttons for the open document (Arrest, Turn, Warn, Re-examine).
var _order_bar: HFlowContainer
var _status_label: Label
var _resources_label: Label

var _country_ids: Array[String] = []
## Each entry: {"kind": "character" or "group", "id": ...}
var _entries: Array[Dictionary] = []
## Proposals and orders share a list: {"kind": "opportunity" or "order", "id": int}
var _proposal_entries: Array[Dictionary] = []
var _report_ids: Array[int] = []
## What the document shows, so it can be refreshed: {"kind": ..., "id": ...}
var _shown: Dictionary = {}


func _ready() -> void:
	theme = Typewriter.theme()
	var background := ColorRect.new()
	background.color = DESK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	root.add_child(_build_top_bar())

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 12)
	root.add_child(columns)

	var left := _make_column(columns, 0.8)
	_country_list = _make_list(left, "COUNTRIES", 0.8)
	_country_list.item_selected.connect(_on_country_selected)
	_opportunity_list = _make_list(left, "PROPOSALS", 1.0)
	_opportunity_list.item_selected.connect(_on_opportunity_selected)
	var buttons := HBoxContainer.new()
	left.add_child(buttons)
	_accept_button = _make_button(buttons, "Approve", _on_accept_pressed)
	_decline_button = _make_button(buttons, "Reject", _on_decline_pressed)
	_illegal_button = _make_button(buttons, "No warrant", _on_illegal_pressed)
	_illegal_button.tooltip_text = "Approve without a warrant. Illegal: if it ever comes out, it will cost the service dearly."
	_report_list = _make_list(left, "REPORTS", 1.0)
	_report_list.item_selected.connect(_on_report_selected)

	var middle := _make_column(columns, 0.8)
	_thread_list = _make_list(middle, "CASE FILES", 0.8)
	_thread_list.item_selected.connect(func(i: int) -> void: _show({"kind": "thread", "id": _thread_ids[i]}))
	_character_list = _make_list(middle, "PEOPLE", 1.0)
	_character_list.item_selected.connect(_on_character_selected)

	var right := _make_column(columns, 1.6)
	_debug_label = _heading("DEVELOPER VIEW (F12): hidden truth shown in blue")
	_debug_label.add_theme_color_override("font_color", Color("#8fb4e8"))
	right.add_child(_debug_label)
	_doc = DocumentView.new()
	right.add_child(_doc)
	_order_bar = HFlowContainer.new()
	_order_bar.add_theme_constant_override("separation", 8)
	right.add_child(_order_bar)

	_status_label = _heading("")
	root.add_child(_status_label)

	EventBus.time_advanced.connect(func(_tick: int) -> void: _refresh_clock())
	EventBus.speed_changed.connect(func(_speed: int, _paused: bool) -> void: _refresh_clock())
	EventBus.opportunities_changed.connect(_fill_opportunities)
	EventBus.threads_changed.connect(_fill_threads)
	EventBus.threads_changed.connect(func() -> void:
		if _shown.get("kind") in ["stations", "country", "ci"]:
			_refresh_document())
	EventBus.report_received.connect(_on_report_received)
	for sig in [EventBus.resources_changed, EventBus.agenda_set, EventBus.review_completed]:
		sig.connect(func(_a = null) -> void: _refresh_service())
	EventBus.dismissed.connect(func(reason: String) -> void: _status_label.text = reason)
	EventBus.game_ended.connect(func() -> void: _status_label.text = "The game has ended.")
	EventBus.debug_reveal_changed.connect(func(_on: bool) -> void: _refresh_debug())

	_fill_countries()
	_fill_opportunities()
	_fill_reports()
	_fill_threads()
	_refresh_clock()
	_refresh_service()
	_refresh_debug()
	var home_index := _country_ids.find(GameState.session.world.home_country_id)
	if home_index >= 0:
		_country_list.select(home_index)
		_on_country_selected(home_index)
	_show({"kind": "agenda", "id": ""})
	if not PhaseManager.desk_focus.is_empty():
		_show(PhaseManager.desk_focus)
		PhaseManager.desk_focus = {}


# --- Building blocks ---------------------------------------------------------

func _build_top_bar() -> HBoxContainer:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	_clock_label = _heading("")
	_clock_label.custom_minimum_size = Vector2(330, 0)
	_clock_label.add_theme_font_size_override("font_size", 20)
	bar.add_child(_clock_label)
	_pause_button = _make_button(bar, "Pause", GameState.toggle_pause)
	for i in range(1, GameState.MAX_SPEED + 1):
		_speed_buttons.append(_make_button(bar, ">".repeat(i), GameState.set_speed.bind(i)))
	_resources_label = _heading("")
	_resources_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resources_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Shrinks (with an ellipsis) rather than pushing the desk wider than the window.
	_resources_label.clip_text = true
	_resources_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_resources_label.custom_minimum_size = Vector2(120, 0)
	bar.add_child(_resources_label)
	_make_button(bar, "Agency", func() -> void: _show({"kind": "agency", "id": ""}))
	_make_button(bar, "Stations", func() -> void: _show({"kind": "stations", "id": ""}))
	_make_button(bar, "Counter-intel", func() -> void: _show({"kind": "ci", "id": ""}))
	_make_button(bar, "Directive", func() -> void: _show({"kind": "agenda", "id": ""}))
	_make_button(bar, "Archives", func() -> void: _show({"kind": "archives", "id": ""}))
	_plots_button = _make_button(bar, "Plots", func() -> void: _show({"kind": "plots", "id": ""}))
	_make_button(bar, "Map", func() -> void: get_tree().change_scene_to_file(PhaseManager.MAP_SCENE))
	_make_button(bar, "Save", _on_save_pressed)
	_make_button(bar, "Menu", PhaseManager.return_to_main_menu)
	return bar


func _heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", DESK_LIGHT)
	return label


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


func _make_list(parent: Node, title: String, ratio: float) -> ItemList:
	var label := _heading(title)
	label.add_theme_font_override("font", Typewriter.stamp())
	parent.add_child(label)
	var list := ItemList.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.size_flags_stretch_ratio = ratio
	var style := StyleBoxFlat.new()
	style.bg_color = LIST_BG
	style.set_content_margin_all(6)
	list.add_theme_stylebox_override("panel", style)
	list.add_theme_color_override("font_color", DESK_LIGHT)
	list.add_theme_font_size_override("font_size", 14)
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
		KEY_F12:
			GameState.toggle_debug_reveal()
		_:
			return
	get_viewport().set_input_as_handled()


func _refresh_clock() -> void:
	var s: GameSession = GameState.session
	var weekday: String = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][s.weekday()]
	_clock_label.text = "%s %s" % [weekday, s.format_datetime()]
	_pause_button.text = "Resume" if GameState.paused else "Pause"
	for i in _speed_buttons.size():
		_speed_buttons[i].disabled = (i + 1) == GameState.speed


func _refresh_service() -> void:
	_resources_label.text = ServiceText.resources_line()
	_resources_label.tooltip_text = _resources_label.text
	_fill_reports()
	_update_opportunity_buttons()
	if _shown.get("kind") in ["agenda", "opportunity", "agency"]:
		_refresh_document()


func _refresh_debug() -> void:
	_debug_label.visible = GameState.debug_reveal
	_plots_button.visible = GameState.debug_reveal
	_refresh_document()


# --- Lists -------------------------------------------------------------------

func _fill_countries() -> void:
	var world: World = GameState.session.world
	_country_list.clear()
	_country_ids.clear()
	for c: Country in world.countries.values():
		var label := c.name
		if c.id == world.home_country_id:
			label += "  (home)"
		elif c.is_superpower:
			label += "  (great power)"
		_country_list.add_item(label)
		_country_ids.append(c.id)


func _fill_opportunities() -> void:
	var board: OpportunityBoard = GameState.session.opportunities
	_opportunity_list.clear()
	_proposal_entries.clear()
	for order in GameState.session.service.orders:
		var action := Data.get_entry("actions", order["action"])
		var doc := DocumentWriter.order(order)
		_opportunity_list.add_item("ORDER · %s: %s" % [action.get("name", ""), doc["subject"]])
		_proposal_entries.append({"kind": "order", "id": int(order["id"])})
	for o: Dictionary in board.entries.values():
		var prefix := "IN HAND · " if o["status"] == OpportunityBoard.IN_PROGRESS else ""
		_opportunity_list.add_item(prefix + str(o["title"]))
		_proposal_entries.append({"kind": "opportunity", "id": int(o["id"])})
	_update_opportunity_buttons()
	if _shown.get("kind") in ["opportunity", "order"]:
		_refresh_document()


## Open case files first (those waiting for a decision marked), then closed ones.
func _fill_threads() -> void:
	var story: StoryState = GameState.session.story
	_thread_list.clear()
	_thread_ids.clear()
	var ordered: Array = story.threads.values()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["status"] == "open") != (b["status"] == "open"):
			return a["status"] == "open"
		return int(a["last_activity"]) > int(b["last_activity"]))
	for t: Dictionary in ordered.slice(0, 40):
		var mark := ""
		if t["status"] != "open":
			mark = "closed · "
		elif int(t["busy_until"]) > 0:
			mark = "under way · "
		elif str(t["stage"]) != "":
			mark = "DECIDE · "
		_thread_list.add_item(mark + str(t["title"]))
		_thread_ids.append(int(t["id"]))
	if _shown.get("kind") == "thread":
		_refresh_document()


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
	_illegal_button.visible = open and GameState.opportunities.shortfall(o) != "" and GameState.opportunities.shortfall_without_warrant(o) == ""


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
			label += "  (you)"
		_character_list.add_item(label)
		_entries.append({"kind": "character", "id": c.id})
	for g in world.groups_in(country.id):
		var commander := world.get_character(g.commander_id)
		_character_list.add_item("%s: %s" % [g.name, commander.display_name()])
		_entries.append({"kind": "group", "id": g.id})
	_show({"kind": "country", "id": country.id})


func _on_character_selected(index: int) -> void:
	_show(_entries[index])


func _on_opportunity_selected(index: int) -> void:
	_show(_proposal_entries[index])


func _on_report_selected(index: int) -> void:
	_show({"kind": "report", "id": _report_ids[index]})


func _show(what: Dictionary) -> void:
	_shown = what
	_refresh_document()
	_update_opportunity_buttons()


func _refresh_document() -> void:
	var world: World = GameState.session.world
	match _shown.get("kind", ""):
		"country":
			_doc.show_document(DocumentWriter.country(world.get_country(_shown["id"])))
		"character":
			_doc.show_document(DocumentWriter.person(world.get_character(_shown["id"])))
		"group":
			_doc.show_document(DocumentWriter.group(world.get_group(_shown["id"])))
		"opportunity":
			_doc.show_document(DocumentWriter.opportunity(GameState.session.opportunities.get_opportunity(_shown["id"])))
		"report":
			for r in GameState.session.knowledge.reports:
				if int(r["id"]) == int(_shown["id"]):
					_doc.show_document(DocumentWriter.report(r))
		"order":
			var found := {}
			for o in GameState.session.service.orders:
				if int(o["id"]) == int(_shown["id"]):
					found = o
			_doc.show_document(DocumentWriter.order(found) if not found.is_empty() else {"title": "Order completed", "body": "[i]See the reports.[/i]"})
		"agenda":
			_doc.show_document(DocumentWriter.agenda())
		"archives":
			match str(_shown.get("id", "")):
				"peoples":
					_doc.show_document(DocumentWriter.peoples_document())
				"figures":
					_doc.show_document(DocumentWriter.figures_document())
				_:
					_doc.show_document(DocumentWriter.archives())
		"plots":
			_doc.show_document(_plots_document())
		"thread":
			_doc.show_document(DocumentWriter.case_file(GameState.session.story.get_thread(int(_shown["id"]))))
		"agency":
			_doc.show_document(DocumentWriter.agency_document())
		"stations":
			_doc.show_document(DocumentWriter.stations_document())
		"ci":
			_doc.show_document(DocumentWriter.counter_intelligence())
		_:
			_doc.show_document({})
	_refresh_order_bar()


## Buttons for the orders the Director can give about the open document.
func _refresh_order_bar() -> void:
	for child in _order_bar.get_children():
		child.queue_free()
	var world: World = GameState.session.world
	var actions: ActionSystem = GameState.actions
	var person: Character = null
	match _shown.get("kind", ""):
		"archives":
			for section in [["", "Chronicle"], ["peoples", "Peoples of the world"], ["figures", "Who's who"]]:
				var button := Button.new()
				button.text = section[1]
				button.disabled = str(_shown.get("id", "")) == section[0]
				button.pressed.connect(_show.bind({"kind": "archives", "id": section[0]}))
				_order_bar.add_child(button)
		"agency":
			for d in Data.get_all("directorates"):
				var id := str(d["id"])
				var cost: Dictionary = GameState.agency.upgrade_cost(id)
				var blocker: String = GameState.agency.upgrade_blocker(id)
				var button := Button.new()
				button.text = "Expand %s  (%s)" % [d["name"], ServiceText.cost_short(cost)]
				button.disabled = blocker != ""
				button.tooltip_text = "%s%s" % [d["description"], ("\n" + blocker) if blocker != "" else ""]
				button.pressed.connect(func() -> void:
					if GameState.agency.upgrade(id):
						_status_label.text = "%s expanded." % d["name"]
						_refresh_service()
						_refresh_document())
				_order_bar.add_child(button)
			_signal_buttons()
		"thread":
			var t: Dictionary = GameState.session.story.get_thread(int(_shown["id"]))
			for c in GameState.story.choices(t):
				var cost: Dictionary = GameState.story.choice_cost(c)
				var button := Button.new()
				button.text = "%s  (%s)" % [c["label"], ServiceText.cost_short(cost)]
				var missing: String = GameState.story.shortfall(cost)
				button.disabled = missing != ""
				button.tooltip_text = "%s, about %d day(s).%s" % [ServiceText.cost_line(cost), int(c.get("days", 7)), ("\n" + missing) if missing != "" else ""]
				var choice_id := str(c["id"])
				button.pressed.connect(func() -> void:
					if GameState.story.choose(int(t["id"]), choice_id):
						_status_label.text = "Decided: %s." % c["label"]
						_refresh_document())
				_order_bar.add_child(button)
			var subject := world.get_character(str(t.get("roles", {}).get("subject", "")))
			if subject != null:
				person = subject
		"country":
			_station_buttons(world.get_country(_shown["id"]))
			_operation_buttons(str(_shown["id"]), ["bugging"])
			if str(GameState.escalation.pending().get("country_id", "")) == str(_shown["id"]):
				_assessment_buttons()
		"stations":
			_section_buttons()
		"ci":
			_threat_buttons()
		"character":
			person = world.get_character(_shown["id"])
		"group":
			person = world.get_character(world.get_group(_shown["id"]).commander_id)
		"report":
			for r in GameState.session.knowledge.reports:
				if int(r["id"]) == int(_shown["id"]):
					if str(r.get("assessment", "")) != "" and str(GameState.escalation.pending().get("country_id", "")) == str(r["assessment"]):
						_assessment_buttons()
					var blocker := actions.report_blocker(r)
					if r.get("kind", "") == "intel" and (str(r.get("sign", "")) != "" or r.get("confirmed", false) or int(r.get("source_id", 0)) > 0):
						_add_order_button("reexamine", blocker, actions.cost_for("reexamine"),
								func() -> void: _give_order(actions.reexamine(r), "Re-examine the source"))
	if person == null or person.id == world.player_character_id:
		return
	if not GameState.captives.captive_of(person.id).is_empty():
		_captive_buttons(person)
		return
	_operation_buttons(person.id, ["burglary", "snatch"])
	_secret_buttons(person)
	if person.status != "active":
		return
	_investigate_buttons(person)
	_contact_button(person)
	if person.country_id != world.home_country_id:
		_source_buttons(person)
		return
	_case_buttons(person)
	for action_id in ["arrest", "turn", "warn"]:
		var blocker := actions.person_blocker(action_id, person)
		if blocker == "The service has no grounds for this.":
			continue   # only show orders the service has grounds for
		var order_name := str(Data.get_entry("actions", action_id).get("name", action_id))
		var id: String = action_id
		_add_order_button(id, blocker, actions.cost_for(id, person),
				func() -> void: _give_order(actions.order_against(id, person), order_name))
		var cost := actions.cost_for(id, person)
		if blocker == "" and int(cost["red_tape"]) > GameState.session.service.red_tape:
			var free := cost.duplicate()
			free["red_tape"] = 0
			var why := actions.shortfall(free)
			_small_button("%s without a warrant" % order_name, func() -> void:
				_give_order(actions.order_against(id, person, true), order_name + " (no warrant)"), why != "",
				"Illegal. No warrant is spent, but if it ever comes out, it will cost the service dearly.\n" + why)


## The Director's one personal contact.
func _contact_button(person: Character) -> void:
	var politics: PoliticsSystem = GameState.politics
	var why := politics.contact_blocker(person)
	if why.begins_with("Only") or why.begins_with("Abroad") or why.begins_with("Out of"):
		return
	_small_button("Make a personal contact  (%s)" % ServiceText.millions(politics.contact_cost()), func() -> void:
		if politics.cultivate_contact(person):
			_status_label.text = "The Director begins to cultivate %s. Any other personal contact is set aside." % person.display_name()
		_refresh_service()
		_refresh_document(), why != "",
		"The Director's own contact, two months to build; only one at a time. At home: a friend in government. Abroad: a back channel.\n" + why)


## On the Agency page: messages without words to services we are fighting.
func _signal_buttons() -> void:
	var politics: PoliticsSystem = GameState.politics
	var hidden := politics.hidden_skeletons()
	for i in hidden.size():
		var sk: Dictionary = hidden[i]
		if sk.has("knowers") and (sk["knowers"] as Array).is_empty():
			continue
		var index := i
		var poor := GameState.session.service.money < politics.silence_cost()
		_small_button("Buy silence (%s): %s" % [ServiceText.millions(politics.silence_cost()), str(sk["what"]) if str(sk["what"]).length() <= 40 else str(sk["what"]).left(38) + "..."], func() -> void:
			if politics.buy_silence(index):
				_status_label.text = "Those who know have been looked after."
			_refresh_service()
			_refresh_document(), poor, "A promotion, a quiet posting, an envelope: those who know will be less inclined to talk.")
	for id in politics.fights():
		var country := GameState.session.world.get_country(id)
		var why := politics.signal_blocker(id)
		for kind in ["calm", "warn"]:
			var k: String = kind
			_small_button("%s the %s service" % ["Calm" if k == "calm" else "Warn", country.adjective], func() -> void:
				_status_label.text = politics.send_signal(id, k)
				_refresh_document(), why != "",
				("A quiet gesture. It may end the quarrel, or be read as weakness." if k == "calm" else "Show them we know their people. Works if we hold something over them; otherwise it may escalate.") + ("\n" + why if why != "" else ""))


## Abroad: cultivate a person, or run (and end) a source we have.
func _source_buttons(person: Character) -> void:
	var sources: SourceSystem = GameState.sources
	var src := sources.source_of(person.id)
	var redo := func() -> void:
		_refresh_service()
		_refresh_document()
	if src.is_empty():
		var why := sources.cultivate_blocker(person)
		_small_button("Cultivate as a contact  (%s)" % ServiceText.cost_short(sources.cultivate_cost()), func() -> void:
			if not sources.cultivate(person).is_empty():
				_status_label.text = "Our officers begin cultivating %s." % person.display_name()
			redo.call(), why != "", why)
		return
	var id := int(src["id"])
	var why_test := sources.test_blocker(src)
	_small_button("Test the source (barium meal, %s)" % ServiceText.cost_short(sources.test_cost()), func() -> void:
		sources.test_source(id)
		redo.call(), why_test != "", "Feed a marked detail only to this source and listen for it on the other side.\n" + why_test)
	var why_ex := sources.exit_blocker(src, "exfiltrate")
	_small_button("Bring them out  (%s)" % ServiceText.cost_short(sources.exfil_cost()), func() -> void:
		sources.exfiltrate(id)
		redo.call(), why_ex != "", "Exfiltrate: a last full debrief at home. Riskier the more exposed they are.\n" + why_ex)
	var why_burn := sources.exit_blocker(src, "burn")
	_small_button("Burn them", func() -> void:
		sources.burn(id)
		_status_label.text = "One last haul from %s." % SourceSystem.codename(src)
		redo.call(), why_burn != "", "One last reckless haul of everything they can reach. They will be lost.\n" + why_burn)
	_small_button("Drop them", func() -> void:
		sources.drop(id)
		redo.call(), sources.exit_blocker(src, "drop") != "", "End the contact. A resentful source may report us.")


## Counter-intelligence: open a case on a suspect, or steer the one that is open.
func _case_buttons(person: Character) -> void:
	var inv: InvestigationSystem = GameState.investigations
	var case := inv.case_on(person.id)
	var redo := func() -> void:
		_refresh_service()
		_refresh_document()
	if case.is_empty():
		var why := inv.open_blocker(person, "learn")
		if why == "The service has no grounds for this.":
			return
		_small_button("Open a counter-intelligence case...", _open_case_panel.bind(person), why != "", why)
		return
	var id := int(case["id"])
	for g in Data.get_all("ci_goals"):
		var goal := str(g["id"])
		if goal == str(case["goal"]):
			continue
		_small_button("Goal: %s" % g["name"], func() -> void:
			inv.set_goal(id, goal)
			redo.call(), goal != "bury" and not inv._has_grounds(person, goal), str(g["description"]))
	var aggr := int(case["aggression"])
	_small_button("More discreet", func() -> void:
		inv.set_aggression(id, aggr - 1)
		redo.call(), aggr <= 1)
	_small_button("More aggressive (now %d of 5)" % aggr, func() -> void:
		inv.set_aggression(id, aggr + 1)
		redo.call(), aggr >= 5)


## A new case: its goal and how hard to push.
func _open_case_panel(person: Character) -> void:
	var inv: InvestigationSystem = GameState.investigations
	var box := _new_panel("A COUNTER-INTELLIGENCE CASE: %s" % person.display_name().to_upper())
	var ink := Color("#22201c")
	var aggr_state := [2]
	var info := Label.new()
	info.add_theme_color_override("font_color", ink)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var describe := func() -> void:
		var cost := inv.open_cost(aggr_state[0])
		info.text = "Working %s (%d of 5): %s. Harder work is faster, and more likely to be noticed." % [
				InvestigationSystem.aggression_words(aggr_state[0]), aggr_state[0], ServiceText.cost_line(cost)]
	var slider := HSlider.new()
	slider.min_value = 1
	slider.max_value = 5
	slider.step = 1
	slider.value = 2
	slider.custom_minimum_size = Vector2(300, 24)
	slider.value_changed.connect(func(v: float) -> void:
		aggr_state[0] = int(v)
		describe.call())
	box.add_child(slider)
	describe.call()
	box.add_child(info)
	for g in Data.get_all("ci_goals"):
		var goal := str(g["id"])
		if goal == "bury":
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var text := Label.new()
		text.text = "%s. %s" % [g["name"], g["description"]]
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(560, 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_color_override("font_color", ink)
		row.add_child(text)
		var b := Button.new()
		b.text = "Open"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var why := inv.open_blocker(person, goal)
		b.disabled = why != ""
		b.tooltip_text = why
		b.pressed.connect(func() -> void:
			var short := inv.shortfall(inv.open_cost(aggr_state[0]))
			if short != "":
				_status_label.text = short
				return
			inv.open_case(person, goal, aggr_state[0])
			_panel_done("A case is opened on %s: %s." % [person.display_name(), str(g["name"]).to_lower()]))
		row.add_child(b)
		box.add_child(row)
	_close_panel_button(box)


## Launch an operation against this target, or steer the one under way.
func _operation_buttons(target_id: String, types: Array) -> void:
	var ops: OperationSystem = GameState.operations
	var redo := func() -> void:
		_refresh_service()
		_refresh_document()
	var op := ops.operation_on(target_id)
	if not op.is_empty():
		var id := int(op["id"])
		for pace in OperationSystem.PACES:
			var p: String = pace
			_small_button("Pace: " + OperationSystem.pace_words(p), func() -> void:
				ops.set_pace(id, p)
				redo.call(), op["pace"] == p, "Fast: done sooner, seen more. Lying low: slow, but hard to notice.")
		var why_bribe := ops.bribe_blocker(op)
		_small_button("Bribe a guard  (%s)" % ServiceText.millions(OperationSystem.BRIBE_COST * ServiceState.MONEY_SCALE), func() -> void:
			ops.bribe(id)
			redo.call(), why_bribe != "", "Safer at the next risk point. A guard may also sell us out.\n" + why_bribe)
		_small_button("Call it off", func() -> void:
			ops.abort(id)
			redo.call(), false, "Before the action it simply stops; after, the team must still get out.")
		return
	var country_id := ""
	for type_id in types:
		var t: String = type_id
		var why := ops.blocker(t, target_id)
		if why.begins_with("Only") or why == "Not possible." or why == "Nobody to take.":
			continue
		var data := Data.get_entry("operations", t)
		country_id = ops.where(t, target_id)
		var cost := ops.cost_for(t)
		var warrant := ops.needs_warrant(t, country_id)
		if warrant:
			cost["red_tape"] = 1
		_small_button("%s  (%s)" % [data["name"], ServiceText.cost_short(cost)], func() -> void:
			if not ops.launch(t, target_id).is_empty():
				_status_label.text = "Operation launched: %s." % data["name"]
			redo.call(), why != "", str(data["description"]) + ("\n" + why if why != "" else ""))
		if warrant and why == "Not enough warrants.":
			var why_illegal := ops.blocker(t, target_id, true)
			_small_button("%s without a warrant" % data["name"], func() -> void:
				if not ops.launch(t, target_id, true).is_empty():
					_status_label.text = "Operation launched, without a warrant."
				redo.call(), why_illegal != "", "Illegal: a skeleton in the service's closet.\n" + why_illegal)


## What we hold on a person: leak it, or hand it to the government.
func _secret_buttons(person: Character) -> void:
	var secrets: SecretSystem = GameState.secrets
	var home := person.country_id == GameState.session.world.home_country_id
	for item: Dictionary in secrets.secrets_on(person.id):
		var kind := str(item["kind"])
		var why := secrets.leak_blocker(person.id, kind)
		_small_button("Leak: " + secrets._deed(kind, item), func() -> void:
			secrets.leak(person.id, kind)
			_refresh_service()
			_refresh_document(), why != "", "Give it to the press. If it is true, it may end them; if not, it will end on us.\n" + why)
		if home:
			var why_give := secrets.give_blocker(person.id, kind)
			_small_button("Tell the government", func() -> void:
				secrets.give_to_government(person.id, kind)
				_refresh_service()
				_refresh_document(), why_give != "", "Quietly: the government will be grateful.\n" + why_give)


## The government wants our reading of a great power's move.
func _assessment_buttons() -> void:
	for how in EscalationSystem.ANSWERS:
		var h: String = how
		_small_button("Tell them: " + EscalationSystem.answer_words(h), func() -> void:
			GameState.escalation.answer(h)
			_refresh_service()
			_refresh_document(), false, "Check what our stations, sections and sources in that country say first (its brief).")


## A foreign agent in our hands: what to do with them.
func _captive_buttons(person: Character) -> void:
	var cap: CaptiveSystem = GameState.captives
	var captive := cap.captive_of(person.id)
	var id := person.id
	var done := func(ok: bool, text: String) -> void:
		if ok:
			_status_label.text = text
		_refresh_service()
		_refresh_document()
	var cost := ServiceText.cost_short(cap.interrogate_cost())
	var choices := [
		["interrogate", "Interrogate  (%s)" % cost, "Two weeks of questioning: names, handlers, planted reports.",
				func() -> void: done.call(cap.interrogate(id), "The questioning of %s begins." % person.display_name())],
		["harsh", "Harsh interrogation  (%s)" % cost, "Yields more. A grey act; illegal in a democracy. A broken prisoner may name an innocent.",
				func() -> void: done.call(cap.interrogate(id, true), "The questioning of %s begins. Harshly." % person.display_name())],
		["trial", "Put on trial", "A public trial: the government's confidence grows; their service stays angry longer.",
				func() -> void: done.call(cap.trial(id), "")],
		["turn", "Offer a way out (turn)", "Released as if for lack of evidence, as our double agent. They may refuse.",
				func() -> void: done.call(cap.turn(id), "")],
		["exchange", "Exchange", "For one of ours they hold.",
				func() -> void: done.call(cap.exchange(id), "")],
		["release", "Release quietly", "A gesture to their service: it may end a quarrel.",
				func() -> void: done.call(cap.release(id), "")],
		["execute", "Execute", "A long, bitter fight with their service follows; they may answer in kind.",
				func() -> void: done.call(cap.execute(id), "")],
	]
	for choice in choices:
		var why := cap.blocker(captive, str(choice[0]))
		_small_button(str(choice[1]), choice[3], why != "", str(choice[2]) + ("\n" + why if why != "" else ""))


## On the counter-intelligence page: look into indications nobody is named in yet.
func _threat_buttons() -> void:
	var inv: InvestigationSystem = GameState.investigations
	for f: Dictionary in inv.open_threat_files():
		if int(f["level"]) >= 2:
			continue
		var why := inv.look_into_blocker(f)
		var plan_id := int(f["plan_id"])
		_small_button("Look into: %s  (%s)" % [inv.threat_title(f), ServiceText.cost_short(inv.look_into_cost())], func() -> void:
			if inv.look_into(plan_id):
				_status_label.text = "Officers are going over the indication."
			_refresh_service()
			_refresh_document(), why != "", why)


## Put a section on this person: it investigates him, travelling to his
## country's capital first if it is elsewhere.
func _investigate_buttons(person: Character) -> void:
	var sections: SectionSystem = GameState.sections
	var country := GameState.session.world.get_country(person.country_id)
	if sections == null or country == null:
		return
	for s: Dictionary in sections.all_sections():
		if str(s["target_id"]) == person.id:
			continue
		var section_id := int(s["id"])
		var here: bool = s["country_id"] == country.id and not sections.travelling(s)
		var days := 0 if here else sections.travel_days(int(s["region"]), country.map_index)
		var b := Button.new()
		b.text = "%s: investigate him%s" % [s["name"], "" if here else " (%d days away)" % days]
		b.tooltip_text = "The section watches %s closely: reports on him, and signs if he hides something." % person.display_name()
		b.pressed.connect(func() -> void:
			if not here:
				sections.order_move(section_id, country.map_index)
			sections.set_mission(section_id, "investigation", person.id)
			_status_label.text = "The %s is on %s." % [s["name"], person.display_name()]
			_refresh_document())
		_order_bar.add_child(b)


func _add_order_button(action_id: String, blocker: String, cost: Dictionary, callback: Callable) -> void:
	var action := Data.get_entry("actions", action_id)
	var button := Button.new()
	button.text = "%s  (%s)" % [action.get("name", action_id), ServiceText.cost_short(cost)]
	var missing: String = GameState.actions.shortfall(cost)
	button.disabled = blocker != "" or missing != ""
	var why := blocker if blocker != "" else missing
	button.tooltip_text = "%s\n%s%s" % [action.get("description", ""), ServiceText.cost_line(cost), ("\n" + why) if why != "" else ""]
	button.pressed.connect(callback)
	_order_bar.add_child(button)


func _give_order(order: Dictionary, order_name: String) -> void:
	if order.is_empty():
		_status_label.text = "The order could not be given."
		return
	_status_label.text = "Order given: %s. Expected by %s." % [order_name, GameState.session.date_at(int(order["completes"])).format_long()]
	_fill_opportunities()
	_refresh_document()


## Developer view only: every hidden plan with its log.
func _plots_document() -> Dictionary:
	if not GameState.debug_reveal:
		return {"title": "Not available", "body": "[i]Plans are hidden.[/i]"}
	var world: World = GameState.session.world
	var state: ActorState = GameState.session.actors
	var lines: Array[String] = []
	var plans: Array = state.plans.values()
	plans.reverse()
	for p: Dictionary in plans:
		var def := Data.get_entry("actor_plans", p["type"])
		var owner := world.get_character(p["owner_id"])
		var header := "[b]%s[/b] by %s: %s" % [def.get("name", p["type"]), owner.display_name() if owner else "?", p["status"]]
		if p["target_id"] != "":
			header += ", target %s" % world.get_character(p["target_id"]).display_name()
		if not p["members"].is_empty():
			header += ", %d conspirators" % p["members"].size()
		lines.append(header)
		if p["status"] == "active":
			lines.append("  Now: %s (due %s)" % [def["steps"][p["step"]]["name"], GameState.session.date_at(int(p["step_due"])).format_long()])
		for entry in p["log"]:
			lines.append("  " + str(entry))
		lines.append("")
	if lines.is_empty():
		lines.append("[i]No plans yet.[/i]")
	return {"classification": "DEVELOPER VIEW", "title": "Hidden plans", "body": "[color=%s]%s[/color]" % [DocumentWriter.DEBUG_COLOR, "\n".join(lines)]}


# --- Actions -----------------------------------------------------------------

func _on_accept_pressed() -> void:
	var o := _selected_opportunity()
	if not o.is_empty() and GameState.opportunities.accept(int(o["id"])):
		_status_label.text = "Approved: %s" % o["title"]
		_fill_opportunities()
		_refresh_document()


func _on_illegal_pressed() -> void:
	var o := _selected_opportunity()
	if not o.is_empty() and GameState.opportunities.accept(int(o["id"]), true):
		_status_label.text = "Approved without a warrant: %s" % o["title"]
		_fill_opportunities()
		_refresh_document()


func _on_decline_pressed() -> void:
	var o := _selected_opportunity()
	if not o.is_empty() and GameState.opportunities.decline(int(o["id"])):
		_status_label.text = "Rejected: %s" % o["title"]
		_show({"kind": "agenda", "id": ""})
		_fill_opportunities()


func _on_report_received(report: Dictionary) -> void:
	_status_label.text = "New: %s" % report["title"]
	_fill_reports()
	if _shown.get("kind") in ["character", "group"]:
		_refresh_document()


func _on_save_pressed() -> void:
	var err: Error = GameState.save_game()
	_status_label.text = "Saved." if err == OK else "Save failed: %s" % error_string(err)


# --- Stations -------------------------------------------------------------------

var _station_panel: PanelContainer = null


func _small_button(text: String, callback: Callable, disabled: bool = false, tip: String = "") -> void:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.tooltip_text = tip
	b.pressed.connect(callback)
	_order_bar.add_child(b)


## Under a country's brief: open a station there, or run the one we have.
func _station_buttons(country: Country) -> void:
	var system: StationSystem = GameState.stations
	var s := system.station_in(country.id)
	if s.is_empty():
		_small_button("Open a station in %s..." % country.name, _open_station_panel.bind(country))
		return
	var id := int(s["id"])
	var size := int(s["size"])
	var aggr := int(s["aggression"])
	var redo := func() -> void:
		_refresh_service()
		_refresh_document()
	_small_button("Smaller", func() -> void:
		system.set_posture(id, size - 1, aggr)
		redo.call(), size <= 1)
	_small_button("Larger (%s)" % ServiceText.millions(int(system.open_cost(country.id, mini(size + 1, 3))["money"]) - int(system.open_cost(country.id, size)["money"])), func() -> void:
		system.set_posture(id, size + 1, aggr)
		redo.call(), size >= 3)
	_small_button("Aggressiveness -", func() -> void:
		system.set_posture(id, size, aggr - 1)
		redo.call(), aggr <= 1)
	_small_button("Aggressiveness + (now %d)" % aggr, func() -> void:
		system.set_posture(id, size, aggr + 1)
		redo.call(), aggr >= 10)
	_small_button("Close the station", func() -> void:
		system.close_station(id)
		redo.call())


## Under the Stations page: raise a section, or give a leaderless one a chief.
func _section_buttons() -> void:
	var sections: SectionSystem = GameState.sections
	_small_button("Raise a new section (%s)..." % ServiceText.millions(SectionSystem.RAISE_COST), _open_chief_panel.bind(-1))
	for s: Dictionary in sections.all_sections():
		if str(s["chief_id"]) == "":
			_small_button("A chief for the %s..." % s["name"], _open_chief_panel.bind(int(s["id"])))


## A centred panel in a scroll box no taller than the window.
func _new_panel(title_text: String) -> VBoxContainer:
	if _station_panel != null:
		_station_panel.queue_free()
	_station_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#efe7d2")
	style.set_border_width_all(2)
	style.border_color = Palette.ACCENT
	style.set_content_margin_all(16)
	_station_panel.add_theme_stylebox_override("panel", style)
	add_child(_station_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(740, mini(560, int(get_viewport_rect().size.y) - 120))
	_station_panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	var title := Label.new()
	title.text = title_text
	title.add_theme_color_override("font_color", Palette.ACCENT)
	box.add_child(title)
	return box


func _close_panel_button(box: VBoxContainer) -> void:
	var cancel := Button.new()
	cancel.text = "Cancel"
	cancel.pressed.connect(func() -> void:
		_station_panel.queue_free()
		_station_panel = null)
	box.add_child(cancel)
	_station_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)


func _panel_done(text: String) -> void:
	_status_label.text = text
	_station_panel.queue_free()
	_station_panel = null
	_refresh_service()
	_refresh_document()


## A new station: its size and aggressiveness.
func _open_station_panel(country: Country) -> void:
	var system: StationSystem = GameState.stations
	var box := _new_panel("A NEW STATION IN %s" % country.name.to_upper())
	var ink := Color("#22201c")
	var size_state := [2]
	var aggr_state := [5]
	var info := Label.new()
	info.add_theme_color_override("font_color", ink)
	var describe := func() -> void:
		info.text = "Size: %s (%s to open) · aggressiveness %d of 10   (more aggressive: more results, more risk)" % [
				StationSystem.size_words(size_state[0]), ServiceText.millions(int(system.open_cost(country.id, size_state[0])["money"])), aggr_state[0]]
	var size_row := HBoxContainer.new()
	box.add_child(size_row)
	for n in [1, 2, 3]:
		var b := Button.new()
		b.text = "%s (%s, %d h/week)" % [StationSystem.size_words(n), ServiceText.millions(int(system.open_cost(country.id, n)["money"])), StationSystem.MAN_HOURS[n]]
		b.pressed.connect(func() -> void:
			size_state[0] = n
			describe.call())
		size_row.add_child(b)
	var slider := HSlider.new()
	slider.min_value = 1
	slider.max_value = 10
	slider.step = 1
	slider.value = 5
	slider.custom_minimum_size = Vector2(300, 24)
	slider.value_changed.connect(func(v: float) -> void:
		aggr_state[0] = int(v)
		describe.call())
	box.add_child(slider)
	describe.call()
	box.add_child(info)
	var hint := Label.new()
	hint.text = "A career head of station runs it; its informers grow month by month. Our sections work better in a country where we have a station."
	hint.add_theme_color_override("font_color", ink)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	var open := Button.new()
	open.text = "Open the station"
	open.pressed.connect(func() -> void:
		var why := system.open_blocker(country.id, size_state[0])
		if why != "":
			_status_label.text = why
			return
		system.open_station(country.id, size_state[0], aggr_state[0])
		_panel_done("A station is opened in %s." % country.name))
	box.add_child(open)
	_close_panel_button(box)


## Choose a Section Chief: for a new section (-1) or one run by its deputy.
func _open_chief_panel(section_id: int) -> void:
	var sections: SectionSystem = GameState.sections
	if sections.candidates().is_empty():
		sections.offer_candidates()
	var section := sections.get_section(section_id)
	var box := _new_panel("A NEW SECTION" if section.is_empty() else "A NEW CHIEF FOR THE %s" % str(section["name"]).to_upper())
	var ink := Color("#22201c")
	var hint := Label.new()
	hint.text = "Choose the Section Chief. He brings his officers; what he is worth, we will learn from his work." \
			+ (" The section forms in the capital." if section.is_empty() else "")
	hint.add_theme_color_override("font_color", ink)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(hint)
	for id in sections.candidates():
		var c := GameState.session.world.get_character(str(id))
		if c == null:
			continue
		# The summary as wrapped text with its own button: a Button that wraps
		# its text measures itself far too tall.
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var text := Label.new()
		text.text = sections.chief_summary(c)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size = Vector2(560, 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.add_theme_color_override("font_color", ink)
		row.add_child(text)
		var b := Button.new()
		b.text = "Choose"
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(b)
		var chief_id := str(id)
		b.pressed.connect(func() -> void:
			if section.is_empty():
				var why := sections.raise_blocker(chief_id)
				if why != "":
					_status_label.text = why
					return
				var raised := sections.raise_section(chief_id)
				_panel_done("The %s is formed under %s." % [raised["name"], c.display_name()])
			elif sections.appoint_chief(section_id, chief_id):
				_panel_done("%s takes command of the %s." % [c.display_name(), section["name"]]))
		box.add_child(row)
		box.add_child(HSeparator.new())
	_close_panel_button(box)
