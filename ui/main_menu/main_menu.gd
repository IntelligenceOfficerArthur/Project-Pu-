extends Control
## Main menu. Built in code to keep the scene file trivial.

var _seed_edit: LineEdit
var _continue_button: Button
var _status_label: Label


func _ready() -> void:
	theme = Typewriter.theme()
	var background := ColorRect.new()
	background.color = Palette.BG
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(360, 0)
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	box.add_child(_make_label("PUČ", 72, Palette.ACCENT))
	box.add_child(_make_label(str(GameSession.START_YEAR), 24, Palette.INK_FADED))
	box.add_child(HSeparator.new())

	_seed_edit = LineEdit.new()
	_seed_edit.placeholder_text = "Seed (empty = random)"
	box.add_child(_seed_edit)

	box.add_child(_make_button("New Game", _on_new_game_pressed))
	_continue_button = _make_button("Continue", _on_continue_pressed)
	_continue_button.disabled = not GameState.has_save()
	box.add_child(_continue_button)
	box.add_child(_make_button("Quit", _on_quit_pressed))

	_status_label = _make_label("", 14, Palette.ACCENT)
	box.add_child(_status_label)


func _make_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _make_button(text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	return button


func _on_new_game_pressed() -> void:
	var text := _seed_edit.text.strip_edges()
	var seed_value := text.to_int() if text.is_valid_int() and text.to_int() >= 0 else -1
	PhaseManager.choose_country(seed_value)


func _on_continue_pressed() -> void:
	var err: Error = PhaseManager.continue_game()
	if err != OK:
		_status_label.text = "Could not load the save (%s)." % error_string(err)


func _on_quit_pressed() -> void:
	get_tree().quit()
