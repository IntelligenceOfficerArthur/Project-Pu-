extends Control
## The start of a game: the world has been generated, and several governments
## offer the player the post of Director. Each dossier lists the country's
## strengths and weaknesses (CountryProfile). The player picks one.

const DESK := Color("#2a2420")
const DESK_LIGHT := Color("#d9ceb2")
const LIST_BG := Color("#3a322b")

var _candidates: Array[Dictionary] = []
var _selected := 0
var _view: DocumentView
var _buttons: Array[Button] = []


func _ready() -> void:
	var background := ColorRect.new()
	background.color = DESK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 16)
	add_child(root)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(340, 0)
	side.add_theme_constant_override("separation", 10)
	var side_margin := MarginContainer.new()
	for edge in ["left", "top", "bottom"]:
		side_margin.add_theme_constant_override("margin_" + edge, 24)
	side_margin.add_child(side)
	root.add_child(side_margin)

	side.add_child(_label("PUČ — %d" % GameSession.START_YEAR, 28, Palette.ACCENT))
	side.add_child(_label("Several governments have offered you the post of Director of their intelligence service. Read the dossiers and choose one.", 15, DESK_LIGHT))
	side.add_child(HSeparator.new())

	_candidates = GameState.prepare_new_game(PhaseManager.pending_seed)
	for i in _candidates.size():
		var c: Country = _candidates[i]["country"]
		var b := Button.new()
		b.text = "%s\n%s" % [c.name, Data.get_entry("regime_types", c.regime_type).get("name", c.regime_type)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 56)
		b.pressed.connect(_select.bind(i))
		side.add_child(b)
		_buttons.append(b)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(spacer)
	var take := Button.new()
	take.text = "Accept the post"
	take.custom_minimum_size = Vector2(0, 48)
	take.pressed.connect(_accept)
	side.add_child(take)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(PhaseManager.return_to_main_menu)
	side.add_child(back)

	_view = DocumentView.new()
	root.add_child(_view)
	_select(0)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _select(i: int) -> void:
	if _candidates.is_empty():
		return
	_selected = i
	for j in _buttons.size():
		_buttons[j].button_pressed = j == i
		_buttons[j].toggle_mode = true
	_view.show_document(_candidates[i]["dossier"])


func _accept() -> void:
	if _candidates.is_empty():
		return
	PhaseManager.start_with_country(str(_candidates[_selected]["history_id"]))
