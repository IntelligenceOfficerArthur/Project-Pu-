extends Control
## The start of a game: the world has been generated, and the player chooses
## which country's intelligence service to direct. Any country on the map can
## be chosen: click it to read its dossier (strengths and weaknesses,
## CountryProfile), then accept. A few countries are suggested as offers.

const DESK := Color("#0f1216")
const DESK_LIGHT := Color("#c9ccd1")
const COUNTRY_IDS := preload("res://assets/map/countries.png")
const TERRAIN := preload("res://assets/map/terrain.png")
const MAP_SHADER := preload("res://ui/country_choice/choice_map.gdshader")
const MAX_PROVINCES := 1024

var _world: World = null
var _country_by_index := {}
var _owner_number := {}
var _selected: Country = null
var _id_image: Image
var _view: DocumentView
var _status: Label
var _take: Button
var _offers: HBoxContainer
var _map: ColorRect
var _material: ShaderMaterial
var _hover_label: Label


func _ready() -> void:
	theme = Typewriter.theme()
	var background := ColorRect.new()
	background.color = DESK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	_id_image = COUNTRY_IDS.get_image()
	_id_image.convert(Image.FORMAT_RGB8)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 18)
	add_child(margin)
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	# Left: the world.
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.6
	left.add_theme_constant_override("separation", 8)
	root.add_child(left)
	left.add_child(_label("PUČ — %d" % GameSession.START_YEAR, 28, Palette.ACCENT))
	left.add_child(_label("Choose the country whose intelligence service you will direct. Click any country on the map to read its dossier.", 15, DESK_LIGHT))
	_offers = HBoxContainer.new()
	_offers.add_theme_constant_override("separation", 6)
	left.add_child(_offers)
	var frame := AspectRatioContainer.new()
	frame.ratio = 2.0
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(frame)
	_map = ColorRect.new()
	_map.mouse_filter = Control.MOUSE_FILTER_STOP
	_map.gui_input.connect(_on_map_input)
	_map.mouse_exited.connect(func() -> void:
		_hover_label.visible = false
		_material.set_shader_parameter("hovered_owner", 0))
	frame.add_child(_map)
	_material = ShaderMaterial.new()
	_material.shader = MAP_SHADER
	_material.set_shader_parameter("country_ids", COUNTRY_IDS)
	_material.set_shader_parameter("terrain_tex", TERRAIN)
	_material.set_shader_parameter("map_size", Vector2(_id_image.get_width(), _id_image.get_height()))
	_map.material = _material
	_hover_label = _label("", 13, Color.WHITE)
	_hover_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hover_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_hover_label.add_theme_constant_override("outline_size", 5)
	_hover_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_label.visible = false
	_map.add_child(_hover_label)
	_status = _label("Preparing the world: five hundred years of history...", 14, DESK_LIGHT)
	left.add_child(_status)

	# Right: the dossier and the decision.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	root.add_child(right)
	_view = DocumentView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_view)
	_take = Button.new()
	_take.text = "Accept the post"
	_take.custom_minimum_size = Vector2(0, 46)
	_take.disabled = true
	_take.pressed.connect(_accept)
	right.add_child(_take)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	right.add_child(row)
	var other := Button.new()
	other.text = "Try another world"
	other.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	other.pressed.connect(func() -> void: _prepare(-1))
	row.add_child(other)
	var back := Button.new()
	back.text = "Back"
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(PhaseManager.return_to_main_menu)
	row.add_child(back)
	_prepare(PhaseManager.pending_seed)


## Generates the world after the screen has been drawn, so the player sees
## that something is happening (it takes a moment).
func _prepare(seed_value: int) -> void:
	_take.disabled = true
	_world = null
	_selected = null
	for b in _offers.get_children():
		b.queue_free()
	_status.text = "Preparing the world: five hundred years of history..."
	_status.visible = true
	await get_tree().process_frame
	await get_tree().process_frame
	var offers := GameState.prepare_new_game(seed_value)
	var session := GameState.prepared_session()
	if session == null:
		_status.text = "The world could not be made. Try another world."
		return
	_world = session.world
	_build_map_colours(session.seed_value)
	_status.text = "Hover over a country for its name; click it for its dossier."
	var hint := _label("Offers:", 14, DESK_LIGHT)
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_offers.add_child(hint)
	for o in offers:
		var c: Country = o["country"]
		var b := Button.new()
		b.text = c.name
		b.tooltip_text = "%s · %s" % [Data.get_entry("regime_types", c.regime_type).get("name", c.regime_type),
				Data.get_entry("blocs", c.bloc).get("name", c.bloc)]
		b.pressed.connect(_select.bind(c))
		_offers.add_child(b)
	if not offers.is_empty():
		_select(offers[0]["country"])


func _build_map_colours(seed_value: int) -> void:
	_country_by_index.clear()
	_owner_number.clear()
	var palette := Image.create(MAX_PROVINCES, 1, false, Image.FORMAT_RGBA8)
	var owners := Image.create(MAX_PROVINCES, 1, false, Image.FORMAT_RGBA8)
	var number := 1
	for c: Country in _world.countries.values():
		_owner_number[c.id] = number
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(c.id + str(seed_value))
		var colour := Color.from_hsv(rng.randf(), rng.randf_range(0.42, 0.62), rng.randf_range(0.66, 0.86))
		var indices: Array[int] = c.map_indices if not c.map_indices.is_empty() else ([c.map_index] as Array[int])
		for i in indices:
			if i > 0 and i < MAX_PROVINCES:
				_country_by_index[i] = c
				palette.set_pixel(i, 0, colour)
				owners.set_pixel(i, 0, Color8(number % 256, number / 256, 0, 255))
		number += 1
	_material.set_shader_parameter("palette", ImageTexture.create_from_image(palette))
	_material.set_shader_parameter("owners", ImageTexture.create_from_image(owners))
	_material.set_shader_parameter("selected_owner", 0)
	_material.set_shader_parameter("hovered_owner", 0)


func _country_at(local: Vector2) -> Country:
	if _world == null or _map.size.x <= 0.0:
		return null
	var px := clampi(int(local.x / _map.size.x * _id_image.get_width()), 0, _id_image.get_width() - 1)
	var py := clampi(int(local.y / _map.size.y * _id_image.get_height()), 0, _id_image.get_height() - 1)
	var c := _id_image.get_pixel(px, py)
	var index := int(round(c.r * 255.0)) + 256 * int(round(c.g * 255.0))
	return _country_by_index.get(index)


func _on_map_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var c := _country_at(motion.position)
		_material.set_shader_parameter("hovered_owner", int(_owner_number.get(c.id, 0)) if c != null else 0)
		_hover_label.visible = c != null
		if c != null:
			_hover_label.text = c.name + ("  (superpower)" if c.is_superpower else "")
			_hover_label.size = _hover_label.get_combined_minimum_size()
			_hover_label.position = (motion.position + Vector2(14, -22)).clamp(Vector2.ZERO, _map.size - _hover_label.size)
		return
	var button := event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		var c := _country_at(button.position)
		if c != null:
			_select(c)


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _select(c: Country) -> void:
	if _world == null or c == null:
		return
	_selected = c
	_material.set_shader_parameter("selected_owner", int(_owner_number.get(c.id, 0)))
	_view.show_document(CountryProfile.dossier(c, _world, Data.registry))
	_take.disabled = false
	_take.text = "Accept the post in %s" % c.name


func _accept() -> void:
	if _selected == null:
		return
	PhaseManager.start_with_country(_selected.history_id)
