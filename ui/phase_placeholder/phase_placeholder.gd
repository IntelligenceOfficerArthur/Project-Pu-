extends Control
## Temporary debug screen used for every phase until the real screens exist.
## Shows the session state and lets you advance turns and save.

var _info_label: Label


func _ready() -> void:
	var background := ColorRect.new()
	background.color = Palette.PAPER
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	_info_label = Label.new()
	_info_label.add_theme_color_override("font_color", Palette.INK)
	_info_label.add_theme_font_size_override("font_size", 18)
	box.add_child(_info_label)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	buttons.add_child(_make_button("Next Turn", _on_next_turn_pressed))
	buttons.add_child(_make_button("Save", _on_save_pressed))
	buttons.add_child(_make_button("Main Menu", PhaseManager.return_to_main_menu))

	EventBus.turn_advanced.connect(_on_turn_advanced)
	_refresh()


func _make_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	return button


func _refresh(extra: String = "") -> void:
	var s: GameSession = GameState.session
	var lines: Array[String] = [
		"PHASE: %s (placeholder screen)" % GamePhase.display_name(s.phase),
		"DATE: %s    TURN: %d    (game ends %s)" % [s.date.format_long(), s.turn, s.end_date().format_long()],
		"SEED: %d" % s.seed_value,
		"",
		"Loaded data: %d traits, %d attributes, %d factions, %d regime types, %d blocs" % [
			Data.get_all("traits").size(),
			Data.get_all("character_attributes").size(),
			Data.get_all("factions").size(),
			Data.get_all("regime_types").size(),
			Data.get_all("blocs").size(),
		],
	]
	if extra != "":
		lines.append("")
		lines.append(extra)
	_info_label.text = "\n".join(lines)


func _on_turn_advanced(_turn: int, _date: GameDate) -> void:
	_refresh()


func _on_next_turn_pressed() -> void:
	GameState.advance_turn()


func _on_save_pressed() -> void:
	var err: Error = GameState.save_game()
	_refresh("Saved." if err == OK else "Save failed: %s" % error_string(err))
