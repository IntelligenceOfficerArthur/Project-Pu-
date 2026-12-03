extends Control
## The Director's desk: files on the left (countries, proposals, reports), case
## files and people in the middle, the open document on the right, typed on paper.
## Keys: Space = pause/resume, 1-4 = speed, F12 = developer view (debug builds).

const DESK := Color("#0f1216")
const DESK_LIGHT := Color("#c9ccd1")
const LIST_BG := Color("#191d23")

var _clock_label: Label
var _pause_button: Button
var _speed_buttons: Array[Button] = []
var _country_list: ItemList
var _character_list: ItemList
var _opportunity_list: ItemList
var _report_list: ItemList
var _thread_list: ItemList
var _thread_ids: Array[int] = []
var _plots_button: Button
var _debug_label: Label
var _dossier: Dossier
var _status_label: Label
var _resources_label: Label

var _country_ids: Array[String] = []
## Each entry: {"kind": "character" or "group", "id": ...}
var _entries: Array[Dictionary] = []
## Proposals and orders share a list: {"kind": "opportunity" or "order", "id": int}
var _proposal_entries: Array[Dictionary] = []
var _report_ids: Array[int] = []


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
	_dossier = Dossier.new()
	right.add_child(_dossier)
	_dossier.changed.connect(func() -> void:
		_refresh_service()
		_fill_opportunities())

	_status_label = _heading("")
	root.add_child(_status_label)

	EventBus.time_advanced.connect(func(_tick: int) -> void: _refresh_clock())
	EventBus.speed_changed.connect(func(_speed: int, _paused: bool) -> void: _refresh_clock())
	EventBus.opportunities_changed.connect(_fill_opportunities)
	EventBus.threads_changed.connect(_fill_threads)
	EventBus.threads_changed.connect(func() -> void:
		_dossier.refresh_if(["stations", "country", "ci"]))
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
	_resources_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_resources_label.tooltip_text = _resources_label.text + "\n" + ServiceText.resources_tip()
	_fill_reports()
	_dossier.refresh_if(["agenda", "opportunity", "agency"])


func _refresh_debug() -> void:
	_debug_label.visible = GameState.debug_reveal
	_plots_button.visible = GameState.debug_reveal
	_dossier.refresh()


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
	_dossier.refresh_if(["opportunity", "order"])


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
	_dossier.refresh_if(["thread"])


func _fill_reports() -> void:
	var knowledge: Knowledge = GameState.session.knowledge
	_report_list.clear()
	_report_ids.clear()
	for i in range(knowledge.reports.size() - 1, -1, -1):   # newest first
		var r := knowledge.reports[i]
		_report_list.add_item("%s  %s" % [GameState.session.date_at(r["tick"]).format_iso(), r["title"]])
		_report_ids.append(int(r["id"]))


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


# --- Actions -----------------------------------------------------------------

func _on_report_received(report: Dictionary) -> void:
	_status_label.text = "New: %s" % report["title"]
	_fill_reports()
	_dossier.refresh_if(["character", "group"])


func _on_save_pressed() -> void:
	var err: Error = GameState.save_game()
	_status_label.text = "Saved." if err == OK else "Save failed: %s" % error_string(err)




func _show(what: Dictionary) -> void:
	_dossier.show_file(what)
