extends Control
## The world map screen: a relief map on a tilted plane in 3D, with country
## colours, borders, hatching and labels drawn by world_map.gdshader.
##
## Controls: drag to pan, mouse wheel to zoom, click a country to select it,
## Space = pause/resume, 1-4 = speed. Map modes: political, blocs, stability.

const HEIGHTMAP := preload("res://assets/map/heightmap.png")
const COUNTRY_IDS := preload("res://assets/map/countries.png")
const SHADER := preload("res://ui/world_map/world_map.gdshader")

## World size of the map plane (2:1, like the images).
const PLANE_SIZE := Vector2(8.0, 4.0)
const CAMERA_PITCH_DEGREES := 58.0
const MIN_DISTANCE := 0.35
const MAX_DISTANCE := 7.5
const UNREST_STABILITY := 35
const LABEL_FONT_SIZE := 64
const LABEL_COLOR := Color(0.06, 0.06, 0.07, 0.78)

enum Mode { POLITICAL, BLOCS, STABILITY, PEOPLES }
## In the Peoples mode, provinces of a minority at or above this oppression are hatched.
const REPRESSED := 50.0

var _map: MapData
var _camera: Camera3D
var _material: ShaderMaterial
var _palette_image: Image
var _palette_texture: ImageTexture
var _id_image: Image
var _labels_root: Node3D
var _clock_label: Label
var _pause_button: Button
var _speed_buttons: Array[Button] = []
var _info: RichTextLabel
var _legend: Label
var _resources_label: Label
var _agenda_text: RichTextLabel
var _game_over_panel: PanelContainer

var _mode: int = Mode.POLITICAL
var _focus := Vector3(0.0, 0.0, 0.0)
var _distance := 6.0
var _country_by_index: Dictionary = {}   ## map region index -> Country owning it
## Each country gets a number 1..N; the shader uses it to tell countries apart
## (borders, selection) when a country holds several provinces.
var _owner_number: Dictionary = {}       ## country id -> 1..N
var _owners_image: Image
var _owners_texture: ImageTexture
var _hovered_index: int = 0
var _selected_index: int = 0
var _dragging := false
var _drag_moved := 0.0


func _ready() -> void:
	theme = Typewriter.theme()
	_map = MapData.load_from()
	_id_image = COUNTRY_IDS.get_image()
	var number := 1
	for c: Country in GameState.session.world.countries.values():
		var indices: Array[int] = c.map_indices if not c.map_indices.is_empty() else ([c.map_index] as Array[int])
		for i in indices:
			if i > 0:
				_country_by_index[i] = c
		_owner_number[c.id] = number
		number += 1

	var container := SubViewportContainer.new()
	container.stretch = true
	container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	container.gui_input.connect(_on_map_input)
	add_child(container)
	var viewport := SubViewport.new()
	viewport.msaa_3d = Viewport.MSAA_4X
	container.add_child(viewport)
	_build_world(viewport)
	_build_overlay()

	EventBus.time_advanced.connect(func(_tick: int) -> void: _refresh_clock())
	EventBus.speed_changed.connect(func(_speed: int, _paused: bool) -> void: _refresh_clock())
	EventBus.month_started.connect(func(_date: GameDate) -> void: _refresh_palette())
	for sig in [EventBus.resources_changed, EventBus.agenda_set, EventBus.review_completed,
			EventBus.report_received, EventBus.opportunities_changed, EventBus.threads_changed]:
		sig.connect(func(_a = null) -> void: _refresh_service())
	# Coups and crackdowns abroad change the map.
	EventBus.news.connect(func(_r: Dictionary) -> void: _refresh_palette())
	EventBus.dismissed.connect(func(_reason: String) -> void: _refresh_service())
	_refresh_service()
	_refresh_clock()
	_refresh_palette()
	_select(GameState.session.world.home_country().map_index)
	_focus_on(_selected_index)


# --- 3D scene ----------------------------------------------------------------

func _build_world(viewport: SubViewport) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.19, 0.215, 0.24)
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	viewport.add_child(world_env)

	_palette_image = Image.create(256, 1, false, Image.FORMAT_RGBA8)
	_palette_texture = ImageTexture.create_from_image(_palette_image)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("heightmap", HEIGHTMAP)
	_material.set_shader_parameter("country_ids", COUNTRY_IDS)
	_material.set_shader_parameter("palette", _palette_texture)
	_owners_image = Image.create(256, 1, false, Image.FORMAT_RGBA8)
	for index in _country_by_index:
		_owners_image.set_pixel(index, 0, Color(_owner_number[_country_by_index[index].id] / 255.0, 0, 0, 1))
	_owners_texture = ImageTexture.create_from_image(_owners_image)
	_material.set_shader_parameter("owners", _owners_texture)
	_material.set_shader_parameter("map_size", Vector2(_id_image.get_width(), _id_image.get_height()))

	var plane := PlaneMesh.new()
	plane.size = PLANE_SIZE
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.material_override = _material
	viewport.add_child(mesh)

	_camera = Camera3D.new()
	_camera.fov = 35.0
	viewport.add_child(_camera)
	_update_camera()

	_labels_root = Node3D.new()
	viewport.add_child(_labels_root)
	_build_labels()


func _build_labels() -> void:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.spacing_glyph = 14
	font.variation_embolden = 0.4
	var land_area := PLANE_SIZE.x * PLANE_SIZE.y * _map.land_fraction
	for country: Country in GameState.session.world.countries.values():
		# One label per country, on its largest province, sized by its total area.
		var region := {}
		var total_area := 0.0
		for i in _country_by_index:
			if _country_by_index[i] == country:
				var r := _map.region(i)
				total_area += float(r["area"])
				if region.is_empty() or float(r["area"]) > float(region["area"]):
					region = r
		if region.is_empty():
			continue
		var several := total_area > float(region["area"])
		var label := Label3D.new()
		label.text = country.name.to_upper()
		label.font = font
		label.font_size = LABEL_FONT_SIZE
		label.modulate = LABEL_COLOR
		label.outline_size = 0
		label.double_sided = false
		label.no_depth_test = true
		label.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
		# Size the label to the country: by its area, but no wider than the
		# room around the label point allows (label_radius from the map data).
		var by_area := sqrt(total_area * land_area) * 0.6
		var by_room := float(region.get("label_radius", 1.0)) * PLANE_SIZE.x * (3.4 if several else 2.6)
		var width := minf(by_area, by_room) if by_room > 0.0 else by_area
		var text_px := label.text.length() * (LABEL_FONT_SIZE * 0.62 + 14.0)
		label.pixel_size = clampf(width / text_px, 0.00015, 0.0016)
		# Small countries' names fade out when the camera is far away.
		label.visibility_range_end = maxf(width * 16.0, 1.0)
		label.visibility_range_end_margin = width * 4.0
		label.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		label.position = _uv_to_world(region["label"]) + Vector3(0.0, 0.002, 0.0)
		_labels_root.add_child(label)


func _uv_to_world(uv: Vector2) -> Vector3:
	return Vector3((uv.x - 0.5) * PLANE_SIZE.x, 0.0, (uv.y - 0.5) * PLANE_SIZE.y)


func _update_camera() -> void:
	var pitch := deg_to_rad(CAMERA_PITCH_DEGREES)
	_camera.position = _focus + Vector3(0.0, sin(pitch), cos(pitch)) * _distance
	_camera.look_at(_focus, Vector3.UP)


func _focus_on(index: int) -> void:
	var region := _map.region(index)
	var country: Country = _country_by_index.get(index)
	if country != null:   # the country's largest province
		for i in _country_by_index:
			if _country_by_index[i] == country and float(_map.region(i)["area"]) > float(region.get("area", 0.0)):
				region = _map.region(i)
	if not region.is_empty():
		_focus = _uv_to_world(region["label"])
		_distance = 2.2
		_update_camera()


# --- Colours -----------------------------------------------------------------

func _refresh_palette() -> void:
	var history: History = GameState.session.world.history
	for index in _country_by_index:
		var c: Country = _country_by_index[index]
		var col: Color
		if _mode == Mode.PEOPLES and history != null:
			col = _people_color(str(history.provinces[index]["people"]))
			col.a = 1.0 if _is_repressed(index) else 0.0
		else:
			col = _country_color(c)
			col.a = 1.0 if c.stability < UNREST_STABILITY else 0.0
		_palette_image.set_pixel(index, 0, col)
	_palette_texture.update(_palette_image)
	if _mode == Mode.PEOPLES:
		_legend.text = "Peoples: each colour a people  ·  Red hatching = a repressed minority"
	else:
		_legend.text = ["Political map", "Blocs: blue = Western, red = Eastern, grey = Non-aligned",
				"Stability: red = unstable, green = stable"][_mode] + "  ·  Red hatching = unrest"


## A minority province whose people are repressed by the state ruling it.
func _is_repressed(index: int) -> bool:
	var history: History = GameState.session.world.history
	var c: Country = _country_by_index.get(index)
	if history == null or c == null:
		return false
	var province: Dictionary = history.provinces[index]
	return province["people"] != history.polity(c.history_id).get("people", "") and float(province["oppression"]) >= REPRESSED


func _people_color(people_id: String) -> Color:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(people_id + str(GameState.session.seed_value))
	return Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.5), rng.randf_range(0.7, 0.85))


func _country_color(c: Country) -> Color:
	match _mode:
		Mode.BLOCS:
			var bloc_colors := {"western": Color(0.33, 0.47, 0.70), "eastern": Color(0.72, 0.30, 0.28), "non_aligned": Color(0.62, 0.60, 0.50)}
			var col: Color = bloc_colors.get(c.bloc, Color.GRAY)
			return col.darkened(0.25) if c.is_superpower else col
		Mode.STABILITY:
			return Color(0.75, 0.32, 0.27).lerp(Color(0.40, 0.62, 0.42), c.stability / 100.0)
		_:
			# A muted colour fixed per country and seed. Uses its own generator so
			# the map never consumes the game's random numbers.
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(c.id + str(GameState.session.seed_value))
			return Color.from_hsv(rng.randf(), rng.randf_range(0.28, 0.45), rng.randf_range(0.72, 0.86))


func _set_mode(mode: int) -> void:
	_mode = mode
	_refresh_palette()


# --- Input -------------------------------------------------------------------

func _on_map_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null:
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom(0.88)
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom(1.0 / 0.88)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
				if button.pressed:
					_dragging = true
					_drag_moved = 0.0
				else:
					_dragging = false
					if button.button_index == MOUSE_BUTTON_LEFT and _drag_moved < 6.0:
						_select(_index_at(button.position))
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _dragging:
			_drag_moved += motion.relative.length()
			var scale := _distance * 0.0012
			_focus.x = clampf(_focus.x - motion.relative.x * scale, -PLANE_SIZE.x / 2, PLANE_SIZE.x / 2)
			_focus.z = clampf(_focus.z - motion.relative.y * scale, -PLANE_SIZE.y / 2, PLANE_SIZE.y / 2)
			_update_camera()
		else:
			var index := _index_at(motion.position)
			if index != _hovered_index:
				_hovered_index = index
				_material.set_shader_parameter("hovered_owner", _owner_at(index))
				_refresh_info()


func _zoom(factor: float) -> void:
	_distance = clampf(_distance * factor, MIN_DISTANCE, MAX_DISTANCE)
	_update_camera()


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


## Map region index under a screen position (0 = sea or off the map).
func _index_at(screen_pos: Vector2) -> int:
	var origin := _camera.project_ray_origin(screen_pos)
	var direction := _camera.project_ray_normal(screen_pos)
	if absf(direction.y) < 0.0001:
		return 0
	var hit := origin + direction * (-origin.y / direction.y)
	var uv := Vector2(hit.x / PLANE_SIZE.x + 0.5, hit.z / PLANE_SIZE.y + 0.5)
	if uv.x < 0.0 or uv.x >= 1.0 or uv.y < 0.0 or uv.y >= 1.0:
		return 0
	var px := int(uv.x * _id_image.get_width())
	var py := int(uv.y * _id_image.get_height())
	return int(round(_id_image.get_pixel(px, py).r * 255.0))


func _owner_at(index: int) -> int:
	var c: Country = _country_by_index.get(index)
	return int(_owner_number[c.id]) if c != null else 0


func _select(index: int) -> void:
	_selected_index = index
	_material.set_shader_parameter("selected_owner", _owner_at(index))
	_refresh_info()


# --- Overlay UI --------------------------------------------------------------

func _build_overlay() -> void:
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.add_theme_stylebox_override("panel", _paper_style())
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	_clock_label = Label.new()
	_clock_label.custom_minimum_size = Vector2(290, 0)
	_clock_label.add_theme_font_size_override("font_size", 17)
	_clock_label.add_theme_color_override("font_color", Palette.INK)
	row.add_child(_clock_label)
	_pause_button = _make_button(row, "Pause", GameState.toggle_pause)
	for i in range(1, GameState.MAX_SPEED + 1):
		_speed_buttons.append(_make_button(row, ">".repeat(i), GameState.set_speed.bind(i)))
	_resources_label = Label.new()
	_resources_label.add_theme_color_override("font_color", Palette.INK)
	_resources_label.add_theme_font_size_override("font_size", 13)
	_resources_label.clip_text = true
	_resources_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resources_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_resources_label)
	_make_button(row, "Political", _set_mode.bind(Mode.POLITICAL))
	_make_button(row, "Blocs", _set_mode.bind(Mode.BLOCS))
	_make_button(row, "Stability", _set_mode.bind(Mode.STABILITY))
	_make_button(row, "Peoples", _set_mode.bind(Mode.PEOPLES))
	_make_button(row, "Desk", func() -> void: get_tree().change_scene_to_file(PhaseManager.DESK_SCENE))
	_make_button(row, "Save", func() -> void: GameState.save_game())
	_make_button(row, "Menu", PhaseManager.return_to_main_menu)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _paper_style())
	add_child(panel)
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 16
	panel.offset_right = 400
	panel.offset_top = -250
	panel.offset_bottom = -16
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	panel.add_child(box)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.custom_minimum_size = Vector2(360, 170)
	_info.add_theme_color_override("default_color", Palette.INK)
	box.add_child(_info)
	# The government's agenda, top right.
	var agenda_panel := PanelContainer.new()
	agenda_panel.add_theme_stylebox_override("panel", _paper_style())
	add_child(agenda_panel)
	agenda_panel.anchor_left = 1.0
	agenda_panel.anchor_right = 1.0
	agenda_panel.offset_left = -440
	agenda_panel.offset_right = -16
	agenda_panel.offset_top = 64
	agenda_panel.offset_bottom = 380
	_agenda_text = RichTextLabel.new()
	_agenda_text.bbcode_enabled = true
	_agenda_text.add_theme_color_override("default_color", Palette.INK)
	_agenda_text.add_theme_font_override("bold_font", Typewriter.bold())
	_agenda_text.add_theme_font_override("italics_font", Typewriter.italic())
	_agenda_text.add_theme_font_size_override("normal_font_size", 13)
	_agenda_text.add_theme_font_size_override("bold_font_size", 15)
	_agenda_text.add_theme_font_size_override("italics_font_size", 13)
	agenda_panel.add_child(_agenda_text)

	# Shown when the Director is dismissed.
	_game_over_panel = PanelContainer.new()
	_game_over_panel.add_theme_stylebox_override("panel", _paper_style())
	_game_over_panel.visible = false
	add_child(_game_over_panel)
	_game_over_panel.set_anchors_preset(Control.PRESET_CENTER)
	_game_over_panel.offset_left = -300
	_game_over_panel.offset_right = 300
	_game_over_panel.offset_top = -90
	_game_over_panel.offset_bottom = 90
	var over_label := Label.new()
	over_label.name = "Text"
	over_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	over_label.add_theme_font_size_override("font_size", 20)
	over_label.add_theme_color_override("font_color", Palette.ACCENT)
	_game_over_panel.add_child(over_label)

	_legend = Label.new()
	_legend.add_theme_font_size_override("font_size", 12)
	_legend.add_theme_color_override("font_color", Palette.INK_FADED)
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_legend)


func _paper_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.PAPER, 0.93)
	style.set_content_margin_all(10)
	style.border_color = Palette.INK_FADED
	style.set_border_width_all(1)
	return style


func _make_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _refresh_clock() -> void:
	var s: GameSession = GameState.session
	var weekday: String = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"][s.weekday()]
	_clock_label.text = "%s %s" % [weekday, s.format_datetime()]
	_pause_button.text = "Resume" if GameState.paused else "Pause"
	for i in _speed_buttons.size():
		_speed_buttons[i].disabled = (i + 1) == GameState.speed


func _refresh_service() -> void:
	_resources_label.text = ServiceText.resources_line()
	var pending := ServiceText.pending_bbcode()
	_agenda_text.text = (pending + "\n\n" if pending != "" else "") + ServiceText.agenda_bbcode()
	var reason: String = GameState.session.service.end_reason
	_game_over_panel.visible = reason != ""
	(_game_over_panel.get_node("Text") as Label).text = reason + "\n\nThe run is over."


func _refresh_info() -> void:
	var index := _hovered_index if _hovered_index > 0 else _selected_index
	var c: Country = _country_by_index.get(index)
	if c == null:
		_info.text = "[i]Open sea.[/i]"
		return
	var world: World = GameState.session.world
	var leader := world.get_character(c.leader_id)
	var tags := ""
	if c.id == world.home_country_id:
		tags = "  [color=#8b1a1a]HOME[/color]"
	elif c.is_superpower:
		tags = "  [color=#8b1a1a]SUPERPOWER[/color]"
	var history: History = world.history
	if _mode == Mode.PEOPLES and history != null:
		var province: Dictionary = history.provinces[index]
		var people: Dictionary = history.peoples[province["people"]]
		var ruling := str(history.polity(c.history_id).get("people", ""))
		var situation := "the ruling people of %s." % c.name if province["people"] == ruling else \
				"a minority in %s. They %s." % [c.name, History.oppression_words(float(province["oppression"]))]
		_info.text = "\n".join([
			"[b][font_size=22]%s[/font_size][/b]" % province["name"],
			"Province of %s%s" % [c.name, tags],
			"Inhabited by %s," % people["name"],
			situation,
		])
		return
	_info.text = "\n".join([
		"[b][font_size=22]%s[/font_size][/b]%s" % [c.name, tags],
		"Capital: %s" % c.capital,
		"%s · %s" % [Data.get_entry("regime_types", c.regime_type).get("name", ""), Data.get_entry("blocs", c.bloc).get("name", "")],
		"Leader: %s" % (leader.display_name() if leader != null else "unknown"),
		"Population: about %d million" % maxi(1, roundi(c.population_millions)),
		"The country is %s." % DocumentWriter.situation_words(c.stability),
	])
