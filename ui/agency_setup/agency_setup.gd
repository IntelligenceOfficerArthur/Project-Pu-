extends Control
## Founding the agency (its name, where its strength lies, its first chief), or,
## after a dismissal, choosing the next chief from three candidates.

const DESK := Color("#0f1216")
const DESK_LIGHT := Color("#c9ccd1")

var _succession := false
var _agency: AgencySystem
var _session: GameSession
var _candidates: Array[String] = []
var _selected := 0
var _points := {}
var _name_edit: LineEdit
var _points_label: Label
var _level_labels := {}
var _chief_buttons: Array[Button] = []
var _view: DocumentView


func _ready() -> void:
	theme = Typewriter.theme()
	_succession = PhaseManager.agency_mode == "succession"
	if _succession:
		_agency = GameState.agency
		_session = GameState.session
		_candidates = _session.agency.candidates.duplicate()
	else:
		_candidates = GameState.prepare_agency()
		_agency = GameState.prepared_agency()
		_session = GameState.prepared_session()

	var background := ColorRect.new()
	background.color = DESK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 16)
	add_child(root)
	var margin := MarginContainer.new()
	for edge in ["left", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	root.add_child(margin)
	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(430, 0)
	side.add_theme_constant_override("separation", 8)
	margin.add_child(side)

	if _succession:
		side.add_child(_label("A NEW DIRECTOR", 26, Palette.ACCENT))
		side.add_child(_label(PhaseManager.succession_reason, 15, DESK_LIGHT))
		side.add_child(_label("The %s needs a new Director. The government offers three names." % _session.agency.name, 15, DESK_LIGHT))
	else:
		side.add_child(_label("FOUNDING THE AGENCY", 26, Palette.ACCENT))
		side.add_child(_label("Name", 15, DESK_LIGHT))
		_name_edit = LineEdit.new()
		_name_edit.text = _agency.default_name()
		side.add_child(_name_edit)
		_points_label = _label("", 15, DESK_LIGHT)
		side.add_child(_points_label)
		for d in Data.get_all("directorates"):
			var id := str(d["id"])
			_points[id] = 0
			var row := HBoxContainer.new()
			var name_label := _label(str(d["name"]), 15, DESK_LIGHT)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_label.tooltip_text = str(d["description"])
			name_label.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(name_label)
			var minus := Button.new()
			minus.text = " - "
			minus.pressed.connect(_change.bind(id, -1))
			row.add_child(minus)
			var level := _label("", 15, DESK_LIGHT)
			level.custom_minimum_size = Vector2(90, 0)
			level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_level_labels[id] = level
			row.add_child(level)
			var plus := Button.new()
			plus.text = " + "
			plus.pressed.connect(_change.bind(id, 1))
			row.add_child(plus)
			side.add_child(row)
		_refresh_points()

	side.add_child(HSeparator.new())
	side.add_child(_label("CANDIDATES FOR DIRECTOR", 15, Palette.ACCENT))
	for i in _candidates.size():
		var c := _session.world.get_character(_candidates[i])
		var bg := Data.get_entry("chief_backgrounds", _agency.background_of(c.id))
		var b := Button.new()
		b.toggle_mode = true
		b.text = "%s\n%s" % [c.full_name(), bg.get("name", "")]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 52)
		b.pressed.connect(_select.bind(i))
		side.add_child(b)
		_chief_buttons.append(b)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(spacer)
	var go := Button.new()
	go.text = "Appoint" if _succession else "Found the agency"
	go.custom_minimum_size = Vector2(0, 48)
	go.pressed.connect(_confirm)
	side.add_child(go)
	if not _succession:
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


func _spent() -> int:
	var total := 0
	for id in _points:
		total += int(_points[id])
	return total


func _change(id: String, delta: int) -> void:
	var value := int(_points[id]) + delta
	if value < 0 or Agency.START_LEVEL + value > Agency.MAX_LEVEL or (delta > 0 and _spent() >= Agency.FOUNDING_POINTS):
		return
	_points[id] = value
	_refresh_points()


func _refresh_points() -> void:
	_points_label.text = "Directorates: %d point(s) left to give where the agency should be strong." % (Agency.FOUNDING_POINTS - _spent())
	var words := ["skeleton", "modest", "solid", "strong", "formidable"]
	for id in _level_labels:
		(_level_labels[id] as Label).text = words[Agency.START_LEVEL + int(_points[id])]


func _select(i: int) -> void:
	if _candidates.is_empty():
		return
	_selected = i
	for j in _chief_buttons.size():
		_chief_buttons[j].button_pressed = j == i
	_view.show_document(_agency.candidate_dossier(_candidates[i]))


func _confirm() -> void:
	if _candidates.is_empty():
		return
	var chief := _candidates[_selected]
	if _succession:
		PhaseManager.appoint_chief(chief)
	else:
		PhaseManager.found_agency(_name_edit.text, _points, chief)
