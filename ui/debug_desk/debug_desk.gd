extends Control
## Temporary debug screen: the clock with pause and speed controls, and a
## browser for the generated world (countries, characters, dossiers).
## Keys: Space = pause/resume, 1-4 = speed.

var _clock_label: Label
var _pause_button: Button
var _speed_buttons: Array[Button] = []
var _country_list: ItemList
var _character_list: ItemList
var _details: RichTextLabel
var _status_label: Label
var _country_ids: Array[String] = []
## Each entry: {"kind": "character" or "group", "id": ...}
var _entries: Array[Dictionary] = []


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

	_country_list = _make_list(columns, 0.8)
	_country_list.item_selected.connect(_on_country_selected)
	_character_list = _make_list(columns, 1.0)
	_character_list.item_selected.connect(_on_character_selected)

	_details = RichTextLabel.new()
	_details.bbcode_enabled = true
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details.size_flags_stretch_ratio = 1.4
	_details.add_theme_color_override("default_color", Palette.INK)
	columns.add_child(_details)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Palette.INK_FADED)
	root.add_child(_status_label)

	EventBus.time_advanced.connect(func(_tick: int) -> void: _refresh_clock())
	EventBus.speed_changed.connect(func(_speed: int, _paused: bool) -> void: _refresh_clock())
	EventBus.game_ended.connect(func() -> void: _status_label.text = "The game has ended.")

	_fill_countries()
	_refresh_clock()
	var home_index := _country_ids.find(GameState.session.world.home_country_id)
	if home_index >= 0:
		_country_list.select(home_index)
		_on_country_selected(home_index)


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

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)

	_make_button(bar, "Save", _on_save_pressed)
	_make_button(bar, "Main Menu", PhaseManager.return_to_main_menu)
	return bar


func _make_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _make_list(parent: Node, ratio: float) -> ItemList:
	var list := ItemList.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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


func _refresh_clock() -> void:
	var s: GameSession = GameState.session
	var weekday: String = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][s.weekday()]
	_clock_label.text = "%s %s" % [weekday, s.format_datetime()]
	_pause_button.text = "Resume" if GameState.paused else "Pause"
	for i in _speed_buttons.size():
		_speed_buttons[i].disabled = (i + 1) == GameState.speed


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


func _on_country_selected(index: int) -> void:
	var world: World = GameState.session.world
	var country := world.get_country(_country_ids[index])
	_character_list.clear()
	_entries.clear()
	# Individuals who are not group commanders: the leader and the player.
	var commanders := {}
	for g in world.groups_in(country.id):
		commanders[g.commander_id] = true
	for c in world.characters_in(country.id):
		if commanders.has(c.id):
			continue
		var label := c.display_name()
		if c.id == world.player_character_id:
			label += "  (YOU)"
		_add_entry(label, "character", c.id)
	for g in world.groups_in(country.id):
		var commander := world.get_character(g.commander_id)
		_add_entry("%s — %s  (+%d)" % [g.name, commander.display_name(), g.member_names.size()], "group", g.id)
	_details.text = _describe_country(country)


func _add_entry(label: String, kind: String, id: String) -> void:
	_character_list.add_item(label)
	_entries.append({"kind": kind, "id": id})


func _on_character_selected(index: int) -> void:
	var world: World = GameState.session.world
	var entry := _entries[index]
	if entry["kind"] == "group":
		_details.text = _describe_group(world.get_group(entry["id"]))
	else:
		_details.text = _describe_character(world.get_character(entry["id"]))


func _describe_group(g: Group) -> String:
	var world: World = GameState.session.world
	var lines: Array[String] = [
		"[b][font_size=22]%s[/font_size][/b]" % g.name,
		"[i]%s[/i]" % Data.get_entry("groups", g.type_id).get("description", ""),
		"%d people" % g.size(),
		"",
		"[b]COMMANDER[/b]",
		_describe_character(world.get_character(g.commander_id)),
		"",
		"[b]Members[/b] [color=#5a554c](background, no dossier)[/color]",
	]
	for member in g.member_names:
		lines.append("  " + member)
	return "\n".join(lines)


func _describe_country(c: Country) -> String:
	var world: World = GameState.session.world
	var leader := world.get_character(c.leader_id)
	var lines: Array[String] = [
		"[b][font_size=22]%s[/font_size][/b]" % c.name,
		"Capital: %s" % c.capital,
		"Regime: %s" % Data.get_entry("regime_types", c.regime_type).get("name", c.regime_type),
		"Bloc: %s" % Data.get_entry("blocs", c.bloc).get("name", c.bloc),
		"Culture: %s" % Data.get_entry("cultures", c.culture_id).get("name", c.culture_id),
		"Population: %.1f million" % c.population_millions,
		"Stability %d · Wealth %d · Counter-intelligence %d" % [c.stability, c.wealth, c.counterintel_strength],
		"Leader: %s" % (leader.display_name() if leader != null else "—"),
		"Detail level: %s" % Country.Detail.find_key(c.detail),
	]
	return "\n".join(lines)


func _describe_character(c: Character) -> String:
	var world: World = GameState.session.world
	var lines: Array[String] = [
		"[b][font_size=22]%s[/font_size][/b]" % c.display_name(),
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
		lines.append("  %s — [i]%s[/i]" % [entry.get("name", t), entry.get("description", "")])
	lines.append("")
	lines.append("[b]Attributes[/b]")
	for a in Data.get_all("character_attributes"):
		lines.append("  %s: %d" % [a["name"], c.get_attribute(str(a["id"]))])
	return "\n".join(lines)


func _on_save_pressed() -> void:
	var err: Error = GameState.save_game()
	_status_label.text = "Saved." if err == OK else "Save failed: %s" % error_string(err)
