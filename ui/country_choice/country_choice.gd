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
var _list: VBoxContainer
var _status: Label
var _take: Button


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

	# The list of countries goes here once the world is ready.
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 10)
	side.add_child(_list)
	_status = _label("Preparing the world: five hundred years of history...", 14, DESK_LIGHT)
	_list.add_child(_status)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(spacer)
	_take = Button.new()
	_take.text = "Accept the post"
	_take.custom_minimum_size = Vector2(0, 48)
	_take.disabled = true
	_take.pressed.connect(_accept)
	side.add_child(_take)
	var other := Button.new()
	other.text = "Try another world"
	other.pressed.connect(func() -> void: _prepare(-1))
	side.add_child(other)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(PhaseManager.return_to_main_menu)
	side.add_child(back)

	_view = DocumentView.new()
	root.add_child(_view)
	_prepare(PhaseManager.pending_seed)


## Generates the world after the screen has been drawn, so the player sees
## that something is happening (it takes a moment).
func _prepare(seed_value: int) -> void:
	_take.disabled = true
	for b in _buttons:
		b.queue_free()
	_buttons.clear()
	_candidates = []
	_status.text = "Preparing the world: five hundred years of history..."
	_status.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	_candidates = GameState.prepare_new_game(seed_value)
	if _candidates.is_empty():
		_status.text = "No government in this world needs a Director. Try another world."
		return
	_status.visible = false
	for i in _candidates.size():
		var c: Country = _candidates[i]["country"]
		var b := Button.new()
		b.text = "%s\n%s" % [c.name, Data.get_entry("regime_types", c.regime_type).get("name", c.regime_type)]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 56)
		b.pressed.connect(_select.bind(i))
		_list.add_child(b)
		_buttons.append(b)
	_take.disabled = false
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
