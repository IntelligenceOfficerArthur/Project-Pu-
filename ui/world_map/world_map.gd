extends Control
## The world map screen: a relief map on a tilted plane in 3D, with country
## colours, borders, hatching and labels drawn by world_map.gdshader.
##
## Controls: drag to pan, mouse wheel to zoom, click a country to select it,
## Space = pause/resume, 1-4 = speed. Map modes: political, blocs, stability.

const HEIGHTMAP := preload("res://assets/map/heightmap.png")
const COUNTRY_IDS := preload("res://assets/map/countries.png")
const TERRAIN := preload("res://assets/map/terrain.png")
const SHADER := preload("res://ui/world_map/world_map.gdshader")

## World size of the map plane (2:1, like the images).
const PLANE_SIZE := Vector2(8.0, 4.0)
## Province numbers are stored in two colour channels (red + 256 x green).
const MAX_PROVINCES := 1024
const CAMERA_PITCH_DEGREES := 58.0
const MIN_DISTANCE := 0.35
const MAX_DISTANCE := 7.5
const UNREST_STABILITY := 35
const LABEL_FONT_SIZE := 64
const LABEL_COLOR := Color(0.06, 0.06, 0.07, 0.78)

enum Mode { POLITICAL, BLOCS, STABILITY, PEOPLES, TERRAIN }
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
var _card: PanelContainer
var _legend: Label
var _resources_label: Label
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
	_build_marker_layer()
	_build_overlay()
	_build_actor_bar()
	_build_section_panel()

	EventBus.time_advanced.connect(func(_tick: int) -> void: _refresh_clock())
	EventBus.speed_changed.connect(func(_speed: int, _paused: bool) -> void: _refresh_clock())
	EventBus.month_started.connect(func(_date: GameDate) -> void: _refresh_palette())
	for sig in [EventBus.resources_changed, EventBus.agenda_set, EventBus.review_completed,
			EventBus.report_received, EventBus.opportunities_changed, EventBus.threads_changed]:
		sig.connect(func(_a = null) -> void: _refresh_service())
	# Coups and crackdowns abroad change the map.
	EventBus.news.connect(func(_r: Dictionary) -> void: _refresh_palette())
	EventBus.dismissed.connect(func(_reason: String) -> void: _refresh_service())
	EventBus.report_received.connect(func(_r: Dictionary) -> void: _rebuild_markers())
	EventBus.threads_changed.connect(_rebuild_markers)
	EventBus.threads_changed.connect(_refresh_section_panel)
	EventBus.day_started.connect(func(_d: GameDate) -> void: _refresh_section_panel())
	# A new directive, or a review, opens it in the dock.
	EventBus.agenda_set.connect(func(_a: Dictionary) -> void: _open_file({"kind": "agenda", "id": ""}))
	EventBus.review_completed.connect(func(_r: Dictionary) -> void: _open_file({"kind": "agenda", "id": ""}))
	EventBus.report_received.connect(func(r: Dictionary) -> void:
		var what := {"kind": "thread", "id": int(r["thread_id"])} if r.has("thread_id") else {"kind": "report", "id": int(r["id"])}
		_toast(str(r["title"]), what))
	EventBus.threads_changed.connect(func() -> void: _dossier.refresh_if(["stations", "country", "ci", "thread", "character"]))
	EventBus.opportunities_changed.connect(func() -> void: _dossier.refresh_if(["opportunity", "order"]))
	EventBus.day_started.connect(func(_d: GameDate) -> void: _rebuild_markers())
	_rebuild_markers()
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

	_palette_image = Image.create(MAX_PROVINCES, 1, false, Image.FORMAT_RGBA8)
	_palette_texture = ImageTexture.create_from_image(_palette_image)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("heightmap", HEIGHTMAP)
	_material.set_shader_parameter("country_ids", COUNTRY_IDS)
	_material.set_shader_parameter("terrain_tex", TERRAIN)
	_material.set_shader_parameter("palette", _palette_texture)
	_owners_image = Image.create(MAX_PROVINCES, 1, false, Image.FORMAT_RGBA8)
	for index in _country_by_index:
		var n: int = _owner_number[_country_by_index[index].id]
		_owners_image.set_pixel(index, 0, Color8(n % 256, n / 256, 0, 255))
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
		elif _mode == Mode.TERRAIN:
			col = Color(0, 0, 0, 0)
		else:
			col = _country_color(c)
			col.a = 1.0 if c.stability < UNREST_STABILITY else 0.0
		_palette_image.set_pixel(index, 0, col)
	_palette_texture.update(_palette_image)
	if _mode == Mode.PEOPLES:
		_legend.text = "Peoples: each colour a people  ·  Red hatching = a repressed minority"
	elif _mode == Mode.TERRAIN:
		_legend.text = "Terrain: lowlands green, hills brown, mountains grey and white"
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
			return Color.from_hsv(rng.randf(), rng.randf_range(0.42, 0.62), rng.randf_range(0.66, 0.86))


func _set_mode(mode: int) -> void:
	_mode = mode
	_material.set_shader_parameter("terrain_mode", mode == Mode.TERRAIN)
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
						var index := _index_at(button.position)
						_select(index)
						var picked: Country = _country_by_index.get(index)
						if picked != null and _selected_section < 0:
							_open_file({"kind": "country", "id": picked.id})
					elif button.button_index == MOUSE_BUTTON_RIGHT and _drag_moved < 6.0 and _selected_section >= 0:
						_order_section_to(_index_at(button.position))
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
		KEY_ESCAPE:
			if _selected_section >= 0:
				_select_section(-1)
			elif _dock.visible:
				_close_file()
			elif _drawer.visible:
				_drawer.visible = false
				_drawer_open = ""
			else:
				return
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
	var c := _id_image.get_pixel(px, py)
	return int(round(c.r * 255.0)) + 256 * int(round(c.g * 255.0))


func _owner_at(index: int) -> int:
	var c: Country = _country_by_index.get(index)
	return int(_owner_number[c.id]) if c != null else 0


func _select(index: int) -> void:
	_selected_index = index
	_material.set_shader_parameter("selected_owner", _owner_at(index))
	_refresh_info()
	_refresh_actor_bar()


# --- Overlay UI --------------------------------------------------------------

const BAR := Color("#13171c")
const BAR_TEXT := Color("#e3e1db")
const BAR_FADED := Color("#8b919a")
const DOCK_WIDTH := 0.4      ## of the window
const RAIL := [
	{"id": "inbox", "name": "Inbox: decisions, proposals and news", "icon": "rail_inbox"},
	{"id": "files", "name": "Case files", "icon": "rail_files"},
	{"id": "agency", "name": "The agency: directorates, the Director's position", "icon": "rail_agency"},
	{"id": "stations", "name": "Stations, sections, sources and operations", "icon": "rail_stations"},
	{"id": "ci", "name": "Counter-intelligence: threats, cases, prisoners", "icon": "rail_ci"},
	{"id": "powers", "name": "The great powers: the escalation ladder", "icon": "rail_powers"},
	{"id": "directive", "name": "The government's directive", "icon": "rail_directive"},
	{"id": "archives", "name": "Archives: history, peoples, who's who", "icon": "rail_archives"},
]

var _dossier: Dossier
var _dock: PanelContainer
var _rail_buttons := {}
var _drawer: PanelContainer
var _drawer_title: Label
var _drawer_list: ItemList
var _drawer_entries: Array = []
var _drawer_open := ""
var _toasts: VBoxContainer
var _mode_button: OptionButton


func _dark_style(alpha: float = 0.94) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(BAR, alpha)
	style.set_content_margin_all(8)
	return style


func _build_overlay() -> void:
	# --- Top bar: time on the left, resources in the middle, view and menu on the right.
	var bar := PanelContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	var bar_style := _dark_style()
	bar_style.content_margin_top = 4
	bar_style.content_margin_bottom = 4
	bar_style.border_color = Color(Palette.ACCENT, 0.9)
	bar_style.border_width_bottom = 2
	bar.add_theme_stylebox_override("panel", bar_style)
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	bar.add_child(row)
	_clock_label = Label.new()
	_clock_label.custom_minimum_size = Vector2(250, 0)
	_clock_label.add_theme_font_size_override("font_size", 16)
	_clock_label.add_theme_color_override("font_color", BAR_TEXT)
	row.add_child(_clock_label)
	_pause_button = _bar_button(row, "Pause", GameState.toggle_pause, "Space")
	for i in range(1, GameState.MAX_SPEED + 1):
		_speed_buttons.append(_bar_button(row, ">".repeat(i), GameState.set_speed.bind(i), "Speed %d (key %d)" % [i, i]))
	_resources_label = Label.new()
	_resources_label.add_theme_color_override("font_color", BAR_TEXT)
	_resources_label.add_theme_font_size_override("font_size", 13)
	_resources_label.clip_text = true
	_resources_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_resources_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_resources_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_resources_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(_resources_label)
	_mode_button = OptionButton.new()
	for m in [["Political map", Mode.POLITICAL], ["Blocs", Mode.BLOCS], ["Stability", Mode.STABILITY], ["Peoples", Mode.PEOPLES], ["Terrain", Mode.TERRAIN]]:
		_mode_button.add_item(m[0], m[1])
	_mode_button.add_theme_font_size_override("font_size", 13)
	_mode_button.item_selected.connect(func(i: int) -> void: _set_mode(_mode_button.get_item_id(i)))
	row.add_child(_mode_button)
	var menu := MenuButton.new()
	menu.text = "Menu  ▾"
	menu.flat = false
	menu.add_theme_font_size_override("font_size", 13)
	var popup := menu.get_popup()
	popup.add_item("Save", 0)
	popup.add_item("Desk view (all lists)", 1)
	popup.add_item("Main menu", 2)
	popup.id_pressed.connect(_on_menu)
	row.add_child(menu)

	# --- Left rail: one icon per kind of file.
	var rail := PanelContainer.new()
	rail.add_theme_stylebox_override("panel", _dark_style(0.9))
	add_child(rail)
	rail.anchor_bottom = 0.0
	rail.offset_left = 0
	rail.offset_top = 52
	var rail_box := VBoxContainer.new()
	rail_box.add_theme_constant_override("separation", 4)
	rail.add_child(rail_box)
	for item in RAIL:
		var b := Button.new()
		b.icon = load("res://assets/icons/%s.png" % item["icon"])
		b.expand_icon = true
		b.custom_minimum_size = Vector2(46, 46)
		b.tooltip_text = item["name"]
		b.flat = true
		b.add_theme_font_size_override("font_size", 15)
		b.add_theme_color_override("font_color", Palette.ACCENT)
		var id: String = item["id"]
		b.pressed.connect(_on_rail.bind(id))
		rail_box.add_child(b)
		_rail_buttons[id] = b
		# A small count in the corner (inbox) or "!" (powers).
		var badge := Label.new()
		badge.name = "Badge"
		badge.add_theme_font_size_override("font_size", 11)
		badge.add_theme_color_override("font_color", Color.WHITE)
		var badge_style := StyleBoxFlat.new()
		badge_style.bg_color = Palette.ACCENT
		badge_style.set_corner_radius_all(8)
		badge_style.content_margin_left = 5
		badge_style.content_margin_right = 5
		badge.add_theme_stylebox_override("normal", badge_style)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.visible = false
		b.add_child(badge)
		badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		badge.position = Vector2(30, 2)

	# --- The drawer that opens beside the rail (inbox, case files).
	_drawer = PanelContainer.new()
	var drawer_style := _dark_style(0.92)
	drawer_style.border_color = Color(BAR_FADED, 0.5)
	drawer_style.border_width_right = 1
	_drawer.add_theme_stylebox_override("panel", drawer_style)
	_drawer.visible = false
	add_child(_drawer)
	_drawer.anchor_bottom = 1.0
	_drawer.offset_left = 62
	_drawer.offset_right = 62 + 380
	_drawer.offset_top = 52
	_drawer.offset_bottom = -16
	var drawer_box := VBoxContainer.new()
	_drawer.add_child(drawer_box)
	_drawer_title = Label.new()
	_drawer_title.add_theme_color_override("font_color", BAR_TEXT)
	_drawer_title.add_theme_font_override("font", Typewriter.stamp())
	_drawer_title.add_theme_font_size_override("font_size", 16)
	drawer_box.add_child(_drawer_title)
	_drawer_list = ItemList.new()
	_drawer_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list_style := StyleBoxFlat.new()
	list_style.bg_color = Color(0, 0, 0, 0)
	_drawer_list.add_theme_stylebox_override("panel", list_style)
	_drawer_list.add_theme_color_override("font_color", BAR_TEXT)
	_drawer_list.add_theme_font_size_override("font_size", 13)
	_drawer_list.item_selected.connect(func(i: int) -> void:
		if i < _drawer_entries.size() and not (_drawer_entries[i] as Dictionary).is_empty():
			_open_file(_drawer_entries[i]))
	drawer_box.add_child(_drawer_list)

	# --- The open file, docked on the right.
	_dock = PanelContainer.new()
	var dock_style := _dark_style(0.96)
	dock_style.set_content_margin_all(10)
	_dock.add_theme_stylebox_override("panel", dock_style)
	_dock.clip_contents = true
	_dock.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_dock.visible = false
	add_child(_dock)
	_dock.anchor_left = 1.0 - DOCK_WIDTH
	_dock.anchor_right = 1.0
	_dock.anchor_bottom = 1.0
	_dock.offset_top = 44
	var dock_box := VBoxContainer.new()
	_dock.add_child(dock_box)
	var dock_top := HBoxContainer.new()
	dock_box.add_child(dock_top)
	var back := Button.new()
	back.text = "‹ Back"
	back.flat = true
	back.add_theme_color_override("font_color", BAR_TEXT)
	back.pressed.connect(_back)
	dock_top.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dock_top.add_child(spacer)
	var close := Button.new()
	close.text = "Close  ✕"
	close.flat = true
	close.add_theme_color_override("font_color", BAR_TEXT)
	close.pressed.connect(_close_file)
	dock_top.add_child(close)
	_dossier = Dossier.new()
	dock_box.add_child(_dossier)
	_dossier.changed.connect(func() -> void:
		_refresh_service()
		_rebuild_markers())
	_dossier.file_opened.connect(func(what: Dictionary) -> void:
		if _history.is_empty() or _history[-1] != what:
			_history.append(what)
		_place_section_panel())

	# --- New reports: a short note that fades (click to open).
	_toasts = VBoxContainer.new()
	_toasts.add_theme_constant_override("separation", 4)
	add_child(_toasts)
	_toasts.anchor_left = 0.5
	_toasts.anchor_right = 0.5
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toasts.offset_top = 52
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# --- Hover card: the country under the cursor, bottom left.
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _paper_style())
	add_child(panel)
	_card = panel
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 70
	panel.offset_right = 70 + 340
	panel.offset_bottom = -16
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var box := VBoxContainer.new()
	panel.add_child(box)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.custom_minimum_size = Vector2(320, 0)
	_info.add_theme_color_override("default_color", Palette.INK)
	_info.add_theme_font_size_override("normal_font_size", 13)
	_info.add_theme_font_size_override("bold_font_size", 13)
	box.add_child(_info)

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
	_legend.add_theme_font_size_override("font_size", 11)
	_legend.add_theme_color_override("font_color", Palette.INK_FADED)
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD
	box.add_child(_legend)


func _on_menu(id: int) -> void:
	match id:
		0:
			var err: Error = GameState.save_game()
			_toast("Saved." if err == OK else "Save failed.", {})
		1:
			get_tree().change_scene_to_file(PhaseManager.DESK_SCENE)
		2:
			PhaseManager.return_to_main_menu()


func _bar_button(parent: Node, text: String, callback: Callable, tip: String = "") -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tip
	button.flat = true
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", BAR_TEXT)
	button.add_theme_color_override("font_disabled_color", Palette.ACCENT.lightened(0.3))
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


# --- Files: the dock, the rail and the drawer ------------------------------------

var _history: Array = []


func _open_file(what: Dictionary) -> void:
	_dock.visible = true
	_dossier.show_file(what)
	_place_section_panel()


func _close_file() -> void:
	_dock.visible = false
	_history.clear()
	_place_section_panel()


func _back() -> void:
	if _history.size() >= 2:
		_history.pop_back()
		var previous: Dictionary = _history.pop_back()
		_open_file(previous)
	else:
		_close_file()


func _on_rail(id: String) -> void:
	match id:
		"inbox", "files":
			if _drawer_open == id:
				_drawer.visible = false
				_drawer_open = ""
			else:
				_drawer_open = id
				_fill_drawer()
				_drawer.visible = true
		"agency":
			_open_file({"kind": "agency", "id": ""})
		"stations":
			_open_file({"kind": "stations", "id": ""})
		"ci":
			_open_file({"kind": "ci", "id": ""})
		"directive":
			_open_file({"kind": "agenda", "id": ""})
		"archives":
			_open_file({"kind": "archives", "id": ""})
		"powers":
			var world: World = GameState.session.world
			var target := ""
			for c: Country in world.countries.values():
				if c.is_superpower and c.id != world.home_country_id:
					target = c.id
			if target != "":
				_open_file({"kind": "country", "id": target})


## The inbox: what waits for a decision first, then proposals, then news.
func _fill_drawer() -> void:
	if not _drawer.visible and _drawer_open == "":
		return
	var session: GameSession = GameState.session
	_drawer_list.clear()
	_drawer_entries.clear()
	var add := func(text: String, what: Dictionary, colour: Color = BAR_TEXT) -> void:
		var i := _drawer_list.add_item(text)
		_drawer_list.set_item_custom_fg_color(i, colour)
		_drawer_list.set_item_selectable(i, not what.is_empty())
		_drawer_entries.append(what)
	if _drawer_open == "files":
		_drawer_title.text = "CASE FILES"
		var ordered: Array = session.story.threads.values()
		ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if (a["status"] == "open") != (b["status"] == "open"):
				return a["status"] == "open"
			return int(a["last_activity"]) > int(b["last_activity"]))
		for t: Dictionary in ordered.slice(0, 60):
			var open: bool = t["status"] == "open"
			add.call(("● " if open and str(t["stage"]) != "" and int(t["busy_until"]) <= 0 else "   ") + str(t["title"]),
					{"kind": "thread", "id": int(t["id"])}, BAR_TEXT if open else BAR_FADED)
		if ordered.is_empty():
			add.call("No case files yet.", {}, BAR_FADED)
		return
	_drawer_title.text = "INBOX"
	var decide: Array = session.story.open_threads().filter(func(t: Dictionary) -> bool: return str(t["stage"]) != "" and int(t["busy_until"]) <= 0)
	var agency_due := not session.agency.downsizing.is_empty() or not session.agency.renewals.is_empty()
	if not decide.is_empty() or agency_due:
		add.call("TO DECIDE", {}, Palette.ACCENT.lightened(0.35))
		if not session.agency.downsizing.is_empty():
			add.call("● The government demands cuts", {"kind": "agency", "id": ""})
		for id in session.agency.renewals:
			add.call("● Needs money: %s" % Data.get_entry("capabilities", str(id)).get("name", id), {"kind": "agency", "id": ""})
		for t: Dictionary in decide:
			add.call("● " + str(t["title"]), {"kind": "thread", "id": int(t["id"])})
	var proposals: Array = session.opportunities.entries.values().filter(func(o: Dictionary) -> bool: return o["status"] == OpportunityBoard.OPEN)
	if not proposals.is_empty():
		add.call("PROPOSALS", {}, Palette.ACCENT.lightened(0.35))
		for o: Dictionary in proposals:
			add.call("   " + str(o["title"]), {"kind": "opportunity", "id": int(o["id"])})
	if not session.service.orders.is_empty() or not session.service.active_operations().is_empty():
		add.call("UNDER WAY", {}, Palette.ACCENT.lightened(0.35))
		for order in session.service.orders:
			var doc := DocumentWriter.order(order)
			add.call("   %s: %s" % [Data.get_entry("actions", order["action"]).get("name", ""), doc["subject"]], {"kind": "order", "id": int(order["id"])}, BAR_FADED)
		for op in session.service.active_operations():
			add.call("   %s (%s)" % [GameState.operations.type_name(str(op["type"])), GameState.operations._target_name(str(op["target_id"]))],
					{"kind": "stations", "id": ""}, BAR_FADED)
	add.call("REPORTS", {}, Palette.ACCENT.lightened(0.35))
	var reports := session.knowledge.reports
	for i in range(reports.size() - 1, maxi(-1, reports.size() - 41), -1):
		var r := reports[i]
		add.call("   %s  %s" % [session.date_at(int(r["tick"])).format_iso().substr(5), r["title"]], {"kind": "report", "id": int(r["id"])})


## The rail shows how much waits: decisions and proposals on the inbox.
func _refresh_rail() -> void:
	var session: GameSession = GameState.session
	var waiting := session.story.open_threads().filter(func(t: Dictionary) -> bool: return str(t["stage"]) != "" and int(t["busy_until"]) <= 0).size()
	waiting += session.opportunities.entries.values().filter(func(o: Dictionary) -> bool: return o["status"] == OpportunityBoard.OPEN).size()
	waiting += session.agency.renewals.size() + (0 if session.agency.downsizing.is_empty() else 1)
	_badge("inbox", str(waiting) if waiting > 0 else "")
	_badge("powers", "!" if GameState.escalation != null and not GameState.escalation.pending().is_empty() else "")


func _badge(id: String, text: String) -> void:
	var badge: Label = (_rail_buttons[id] as Button).get_node("Badge")
	badge.text = text
	badge.visible = text != ""


func _toast(text: String, what: Dictionary) -> void:
	var note := Button.new()
	note.text = text if text.length() <= 70 else text.left(68) + "…"
	note.add_theme_font_size_override("font_size", 13)
	var style := _dark_style(0.9)
	style.border_color = Palette.ACCENT
	style.border_width_left = 3
	style.set_content_margin_all(6)
	for state in ["normal", "hover", "pressed", "focus"]:
		note.add_theme_stylebox_override(state, style)
	note.add_theme_color_override("font_color", BAR_TEXT)
	note.add_theme_color_override("font_hover_color", Color.WHITE)
	if not what.is_empty():
		note.pressed.connect(func() -> void:
			_open_file(what)
			note.queue_free())
	_toasts.add_child(note)
	while _toasts.get_child_count() > 3:
		_toasts.get_child(0).free()
	var tween := note.create_tween()
	tween.tween_interval(6.0)
	tween.tween_property(note, "modulate:a", 0.0, 1.0)
	tween.tween_callback(note.queue_free)


func _paper_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Palette.PANEL, 0.95)
	style.set_content_margin_all(10)
	style.border_color = Palette.LINE
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func _make_button(parent: Node, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 13)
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
	_resources_label.tooltip_text = ServiceText.resources_tip()
	_resources_label.mouse_filter = Control.MOUSE_FILTER_PASS
	_refresh_rail()
	if _drawer.visible:
		_fill_drawer()
	_dossier.refresh_if(["agenda", "agency", "opportunity"])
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
		tags = "  [color=#d9573f]HOME[/color]"
	elif c.is_superpower:
		tags = "  [color=#d9573f]SUPERPOWER[/color]"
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
	var order_hint := ""
	var moving := GameState.sections.get_section(_selected_section) if GameState.sections != null else {}
	if not moving.is_empty() and _hovered_index > 0:
		var sections: SectionSystem = GameState.sections
		var days: int = sections.journey_days(moving, _hovered_index)
		var cover: String = sections.cover_for(moving, sections.country_of_region(_hovered_index))
		var centre: String = sections.centre_of_gravity(_hovered_index, str(moving["mission"]))
		order_hint = "\n[color=#6fbf73][b]Right-click: send the %s to %s (%d day%s%s).[/b]%s[/color]" % [moving["name"],
				sections.region_name(_hovered_index), days, "" if days == 1 else "s",
				", under %s, %s" % [SectionSystem.cover_words(cover), ServiceText.millions(int(SectionSystem.COVER_COST[cover]))] if cover != "" else "",
				"\nA centre of gravity: %s." % centre if centre != "" else ""]
	var ours := DocumentWriter.station_line(c) if GameState.stations != null else ""
	_info.text = order_hint.strip_edges() + ("\n" if order_hint != "" else "") + "\n".join([
		"[b][font_size=20]%s[/font_size][/b]%s" % [c.name, tags],
		"%s · %s" % [Data.get_entry("regime_types", c.regime_type).get("name", ""), leader.display_name() if leader != null else "leader unknown"],
		"[i]%s[/i]" % DocumentWriter.situation_words(c.stability).left(1).to_upper() + DocumentWriter.situation_words(c.stability).substr(1),
		ours if ours != "" else "[color=#8b919a]No station of ours.[/color]",
	])


# --- Event markers ------------------------------------------------------------
# A small note pinned where something happened (a bombing, a coup abroad...).
# Click it to open the case or the news report on the desk.

const MARKER_DAYS := 30
const MAX_MARKERS := 8
var _marker_layer: Control
## [{"control": Control, "dot": Control, "world": Vector3, "stack": int}]
var _markers: Array = []
var _section_markers: Array = []


func _build_marker_layer() -> void:
	_marker_layer = Control.new()
	_marker_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marker_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_marker_layer)


func _rebuild_markers() -> void:
	for m in _section_markers:
		for key in ["control", "line", "flag"]:
			if m.get(key) != null:
				(m[key] as Node).queue_free()
	for m in _markers:
		(m["control"] as Control).queue_free()
		(m["dot"] as Control).queue_free()
	_markers.clear()
	var session: GameSession = GameState.session
	var since := session.tick - MARKER_DAYS * GameSession.HOURS_PER_DAY
	var recent: Array = session.knowledge.reports.filter(func(r: Dictionary) -> bool:
		return int(r.get("map_index", 0)) > 0 and int(r["tick"]) >= since and (r.get("kind") == "news" or r.has("thread_id")))
	recent = recent.slice(maxi(0, recent.size() - MAX_MARKERS))
	var per_place := {}
	for r in recent:
		var index := int(r["map_index"])
		var region := _map.region(index)
		if region.is_empty():
			continue
		var stack := int(per_place.get(index, 0))
		per_place[index] = stack + 1
		var dot := ColorRect.new()
		dot.color = Palette.ACCENT
		dot.size = Vector2(10, 10)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_marker_layer.add_child(dot)
		var note := Button.new()
		var title := str(r["title"])
		note.text = title if title.length() <= 34 else title.substr(0, 32) + "..."
		note.tooltip_text = "%s\n%s\n(click to open)" % [session.date_at(int(r["tick"])).format_long(), r["title"]]
		note.add_theme_font_size_override("font_size", 12)
		note.add_theme_color_override("font_color", Palette.INK)
		note.add_theme_color_override("font_hover_color", Palette.ACCENT)
		var style := _paper_style()
		style.border_color = Palette.ACCENT
		style.set_border_width_all(2)
		style.set_content_margin_all(4)
		note.add_theme_stylebox_override("normal", style)
		note.add_theme_stylebox_override("hover", style)
		note.add_theme_stylebox_override("pressed", style)
		var focus := {"kind": "thread", "id": int(r["thread_id"])} if r.has("thread_id") else {"kind": "report", "id": int(r["id"])}
		note.pressed.connect(func() -> void: _open_file(focus))
		_marker_layer.add_child(note)
		_markers.append({"control": note, "dot": dot, "world": _uv_to_world(region["label"]), "stack": stack})
	# Our stations: a small dark-blue pin on each country's capital.
	if GameState.stations != null:
		for st: Dictionary in GameState.stations.all_stations():
			var country: Country = session.world.get_country(st["country_id"])
			var region := _map.region(country.map_index) if country != null else {}
			if region.is_empty():
				continue
			var pin := StationPin.new()
			pin.size_level = int(st["size"])
			pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_marker_layer.add_child(pin)
			var tag := Button.new()
			tag.text = "STATION %s" % country.name.to_upper()
			tag.tooltip_text = "%s station in %s: network %s, aggressiveness %d of 10. Click to open the stations page." % [
					StationSystem.size_words(int(st["size"])).capitalize(), country.name,
					StationSystem.network_words(float(st["network"])), int(st["aggression"])]
			tag.add_theme_font_size_override("font_size", 11)
			var tag_style := StyleBoxFlat.new()
			tag_style.bg_color = Color(0.93, 0.90, 0.82, 0.92)
			tag_style.border_color = StationPin.COLOUR
			tag_style.set_border_width_all(1)
			tag_style.set_content_margin_all(3)
			for state in ["normal", "hover", "pressed", "focus"]:
				tag.add_theme_stylebox_override(state, tag_style)
			for colour in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				tag.add_theme_color_override(colour, StationPin.COLOUR)
			tag.pressed.connect(func() -> void: _open_file({"kind": "stations", "id": ""}))
			_marker_layer.add_child(tag)
			_markers.append({"control": tag, "dot": pin, "world": _uv_to_world(region["label"]), "stack": -1})
	# Our sections: a counter on the province where each one is.
	_section_markers.clear()
	if GameState.sections != null:
		var at_place := {}
		for sec: Dictionary in GameState.sections.all_sections():
			var region := _map.region(int(sec["region"]))
			if region.is_empty():
				continue
			var stack := int(at_place.get(int(sec["region"]), 0))
			at_place[int(sec["region"])] = stack + 1
			var counter := _section_counter(sec)
			_marker_layer.add_child(counter)
			var entry := {"control": counter, "world": _uv_to_world(region["label"]), "stack": stack, "line": null}
			if GameState.sections.travelling(sec):
				var dest := _map.region(int(sec["destination"]))
				var line := TravelLine.new()
				line.mouse_filter = Control.MOUSE_FILTER_IGNORE
				line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				_marker_layer.add_child(line)
				var flag := Label.new()
				var days := ceili(float(int(sec["arrives"]) - GameState.session.tick) / GameSession.HOURS_PER_DAY)
				flag.text = "%s: %d day%s" % [dest.get("name", "?"), days, "" if days == 1 else "s"]
				flag.add_theme_font_size_override("font_size", 11)
				flag.add_theme_color_override("font_color", SECTION_COLOUR)
				flag.add_theme_color_override("font_outline_color", Color(0.95, 0.92, 0.85))
				flag.add_theme_constant_override("outline_size", 4)
				flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_marker_layer.add_child(flag)
				entry["line"] = line
				entry["flag"] = flag
				entry["to"] = _uv_to_world(dest["label"])
			_section_markers.append(entry)
	_place_markers()


func _process(_delta: float) -> void:
	_place_markers()
	# The drawer covers the hover card's corner.
	if _card != null:
		_card.visible = not _drawer.visible
	# With a file open, the actor bar moves to the dock's edge.
	if _actor_panel != null:
		var x: float = 1.0 - DOCK_WIDTH if _dock.visible else 0.5
		_actor_panel.anchor_left = x
		_actor_panel.anchor_right = x
		_actor_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if _dock.visible else Control.GROW_DIRECTION_BOTH
		_actor_panel.offset_left = 0.0
		_actor_panel.offset_right = -12.0 if _dock.visible else 0.0


func _place_markers() -> void:
	if _camera == null:
		return
	for m in _section_markers:
		var counter: Control = m["control"]
		var world: Vector3 = m["world"]
		counter.visible = not _camera.is_position_behind(world)
		var p := _camera.unproject_position(world)
		var counter_size := counter.get_combined_minimum_size()
		counter.size = counter_size
		# Below the province's point (a station pin stands above it), stacked.
		counter.position = p + Vector2(-counter_size.x / 2.0, 6 + int(m["stack"]) * (counter_size.y + 3))
		if m["line"] != null:
			var to := _camera.unproject_position(m["to"])
			var line: TravelLine = m["line"]
			line.from = p + Vector2(0, 6 + counter_size.y / 2.0)
			line.to = to
			line.queue_redraw()
			var flag: Label = m["flag"]
			flag.size = flag.get_combined_minimum_size()
			flag.position = to + Vector2(-flag.size.x / 2.0, -flag.size.y - 4)
	for m in _markers:
		var note: Control = m["control"]
		var dot: Control = m["dot"]
		var world: Vector3 = m["world"]
		var on_screen := not _camera.is_position_behind(world)
		note.visible = on_screen
		dot.visible = on_screen
		if not on_screen:
			continue
		var p := _camera.unproject_position(world)
		var note_size := note.get_combined_minimum_size()
		note.size = note_size
		if int(m["stack"]) < 0:   # a station pin: its point on the capital, the tag to the right
			dot.position = p - Vector2(StationPin.WIDTH / 2.0, StationPin.HEIGHT)
			note.position = p + Vector2(StationPin.WIDTH / 2.0 + 4, -StationPin.HEIGHT - 2)
			continue
		dot.position = p - Vector2(5, 5)
		note.position = p - Vector2(note_size.x / 2.0, note_size.y + 10 + int(m["stack"]) * (note_size.y + 4))


# --- Who matters in the selected country --------------------------------------
# A row of icons at the bottom centre: government, military, security,
# companies and people. Click one to list its people; click a name to open
# the person's file on the desk.

const ACTOR_CATEGORIES := [
	{"id": "government", "name": "Government", "roles": ["head_of_state", "minister"]},
	{"id": "military", "name": "Military", "roles": ["general", "military_intelligence_chief"]},
	{"id": "security", "name": "Security", "roles": ["police_chief", "intelligence_chief", "intelligence_officer", "foreign_intelligence_chief"]},
	{"id": "companies", "name": "Companies", "roles": ["industrialist"]},
	{"id": "people", "name": "People", "roles": ["union_leader", "journalist", "opposition_leader", "cleric"]},
]
var _actor_bar: HBoxContainer
var _actor_panel: PanelContainer
var _actor_list: PanelContainer
var _actor_list_box: VBoxContainer
var _actor_open: String = ""


func _build_actor_bar() -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _paper_style())
	add_child(panel)
	_actor_panel = panel
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -16
	_actor_bar = HBoxContainer.new()
	_actor_bar.add_theme_constant_override("separation", 6)
	panel.add_child(_actor_bar)
	_actor_list = PanelContainer.new()
	_actor_list.add_theme_stylebox_override("panel", _paper_style())
	_actor_list.visible = false
	add_child(_actor_list)
	_actor_list.anchor_left = 0.5
	_actor_list.anchor_right = 0.5
	_actor_list.anchor_top = 1.0
	_actor_list.anchor_bottom = 1.0
	_actor_list.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_actor_list.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_actor_list.offset_bottom = -96
	_actor_list_box = VBoxContainer.new()
	_actor_list.add_child(_actor_list_box)
	_refresh_actor_bar()


func _people_in(country: Country, roles: Array) -> Array:
	var world: World = GameState.session.world
	return world.characters_in(country.id).filter(func(c: Character) -> bool:
		return c.status == "active" and roles.has(c.role))


func _refresh_actor_bar() -> void:
	if _actor_bar == null:
		return
	for child in _actor_bar.get_children():
		child.queue_free()
	_actor_list.visible = false
	_actor_open = ""
	var country: Country = _country_by_index.get(_selected_index)
	_actor_bar.get_parent().visible = country != null
	if country == null:
		return
	for cat in ACTOR_CATEGORIES:
		var people := _people_in(country, cat["roles"])
		var b := Button.new()
		b.icon = load("res://assets/icons/%s.png" % cat["id"])
		b.expand_icon = true
		b.custom_minimum_size = Vector2(64, 56)
		b.text = str(people.size())
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.add_theme_color_override("font_color", Palette.TEXT)
		b.add_theme_font_size_override("font_size", 12)
		b.tooltip_text = "%s of %s: %d known" % [cat["name"], country.name, people.size()]
		b.disabled = people.is_empty()
		b.pressed.connect(_toggle_actor_list.bind(str(cat["id"]), country))
		_actor_bar.add_child(b)


func _toggle_actor_list(category_id: String, country: Country) -> void:
	if _actor_open == category_id:
		_actor_list.visible = false
		_actor_open = ""
		return
	_actor_open = category_id
	for child in _actor_list_box.get_children():
		child.queue_free()
	var cat: Dictionary = {}
	for c in ACTOR_CATEGORIES:
		if c["id"] == category_id:
			cat = c
	var heading := Label.new()
	heading.text = "%s: %s" % [cat["name"].to_upper(), country.name]
	heading.add_theme_color_override("font_color", Palette.ACCENT)
	_actor_list_box.add_child(heading)
	for person: Character in _people_in(country, cat["roles"]):
		var b := Button.new()
		var role := str(Data.get_entry("roles", person.role).get("name", person.role))
		b.text = "%s  (%s)" % [person.display_name(), role]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
		b.add_theme_color_override("font_color", Palette.INK)
		b.add_theme_color_override("font_hover_color", Palette.ACCENT)
		b.pressed.connect(func() -> void:
			_open_file({"kind": "character", "id": person.id})
			_actor_list.visible = false
			_actor_open = "")
		_actor_list_box.add_child(b)
	_actor_list.visible = true


## A map pin for one of our stations: a dark blue drop with a white eye, its
## point on the capital, and one to three dots below for the station's size.
class StationPin extends Control:
	const COLOUR := Color("#1d3f6e")
	const WIDTH := 18.0
	const HEIGHT := 30.0
	var size_level := 1
	var deputy := false

	func _init() -> void:
		size = Vector2(WIDTH, HEIGHT + 8)

	func _draw() -> void:
		var r := WIDTH / 2.0
		var head := Vector2(r, r)
		var colour := COLOUR if not deputy else COLOUR.lerp(Color(0.5, 0.5, 0.5), 0.5)
		# Shadow, outline, body: a circle with a point down to the capital.
		var body := PackedVector2Array([Vector2(r - r * 0.72, r + r * 0.65), Vector2(r, HEIGHT), Vector2(r + r * 0.72, r + r * 0.65)])
		draw_circle(head + Vector2(1.5, 1.5), r, Color(0, 0, 0, 0.35))
		draw_colored_polygon(PackedVector2Array([body[0] + Vector2(1.5, 1.5), body[1] + Vector2(1.5, 0), body[2] + Vector2(1.5, 1.5)]), Color(0, 0, 0, 0.35))
		draw_circle(head, r + 1.5, Color.WHITE)
		draw_colored_polygon(PackedVector2Array([body[0] + Vector2(-1.5, 0), body[1] + Vector2(0, 1.5), body[2] + Vector2(1.5, 0)]), Color.WHITE)
		draw_circle(head, r, colour)
		draw_colored_polygon(body, colour)
		# The eye.
		draw_circle(head, r * 0.55, Color.WHITE)
		draw_circle(head, r * 0.28, colour)
		# Size: one to three dots under the point.
		for i in size_level:
			var x := r + (i - (size_level - 1) / 2.0) * 6.0
			draw_circle(Vector2(x, HEIGHT + 4), 2.2, colour)


# --- Intelligence sections ---------------------------------------------------
# Each section is a counter on its province. Click it to select it; then
# right-click any province to send it there (it arrives after some days), and
# choose its mission in the panel.

const SECTION_COLOUR := Color("#6fbf73")
var _selected_section := -1
var _section_panel: PanelContainer
var _section_body: VBoxContainer


func _section_counter(sec: Dictionary) -> Button:
	var b := Button.new()
	var selected := int(sec["id"]) == _selected_section
	var deputy := str(sec["chief_id"]) == ""
	b.text = "▣ %s%s" % [str(sec["name"]).trim_suffix(" Section"), " ›" if GameState.sections.travelling(sec) else ""]
	b.tooltip_text = "%s: %s.\nClick to select; then right-click a province to send it there." % [sec["name"], GameState.sections.status_line(sec)]
	b.add_theme_font_size_override("font_size", 11)
	var style := StyleBoxFlat.new()
	style.bg_color = SECTION_COLOUR if not deputy else SECTION_COLOUR.lerp(Color(0.45, 0.45, 0.45), 0.5)
	style.border_color = Color("#f2d16b") if selected else Color.WHITE
	style.set_border_width_all(2 if selected else 1)
	style.set_content_margin_all(2)
	style.content_margin_left = 5
	style.content_margin_right = 5
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 2
	for state in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, style)
	for colour in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(colour, Color.WHITE)
	var id := int(sec["id"])
	b.pressed.connect(func() -> void: _select_section(-1 if _selected_section == id else id))
	return b


func _select_section(id: int) -> void:
	_selected_section = id
	_rebuild_markers()
	_refresh_section_panel()
	_refresh_info()


func _order_section_to(index: int) -> void:
	if index <= 0:
		return
	var days: int = GameState.sections.order_move(_selected_section, index)
	if days < 0:
		return
	_rebuild_markers()
	_refresh_section_panel()


func _build_section_panel() -> void:
	_section_panel = PanelContainer.new()
	_section_panel.add_theme_stylebox_override("panel", _paper_style())
	_section_panel.custom_minimum_size = Vector2(360, 0)
	_section_panel.visible = false
	add_child(_section_panel)
	_section_body = VBoxContainer.new()
	_section_body.add_theme_constant_override("separation", 6)
	_section_panel.add_child(_section_body)


func _refresh_section_panel() -> void:
	if _section_panel == null:
		return
	for child in _section_body.get_children():
		child.queue_free()
	var sections: SectionSystem = GameState.sections
	var sec: Dictionary = sections.get_section(_selected_section) if sections != null else {}
	_section_panel.visible = not sec.is_empty()
	if sec.is_empty():
		return
	var world: World = GameState.session.world
	var chief := world.get_character(str(sec["chief_id"]))
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.custom_minimum_size = Vector2(340, 0)
	text.add_theme_color_override("default_color", Color("#e3e1db"))
	text.text = "\n".join([
		"[b][font_size=18]%s[/font_size][/b]" % sec["name"],
		"Section Chief: %s" % (chief.display_name() if chief != null else "[i]none; the deputy commands[/i]"),
		"Now: %s." % sections.status_line(sec),
		"[i]Right-click a province to send the section there.[/i]",
	])
	_section_body.add_child(text)
	var row := HBoxContainer.new()
	_section_body.add_child(row)
	for m in [["counter_intelligence", "Counter-intelligence"], ["investigation", "Investigate"], ["none", "Stand by"]]:
		var b := Button.new()
		b.text = m[1]
		b.toggle_mode = true
		b.button_pressed = str(sec["mission"]) == m[0] and (m[0] != "investigation" or str(sec["target_id"]) == "")
		b.tooltip_text = {
			"counter_intelligence": "Hunt for foreign agents and plotters. Signs are noticed more easily and false leads are harder to plant; abroad, it shields our station.",
			"investigation": "Work the country for leads and reports on its people. To focus on one person, open his file on the Desk.",
			"none": "Lie low: no work, no risk.",
		}[m[0]]
		var mission: String = m[0]
		var id := int(sec["id"])
		b.pressed.connect(func() -> void:
			sections.set_mission(id, mission)
			_refresh_section_panel())
		row.add_child(b)
	var cover_label := Label.new()
	cover_label.text = "Cover in hostile countries:"
	cover_label.add_theme_color_override("font_color", Color("#e3e1db"))
	_section_body.add_child(cover_label)
	var cover_row := HBoxContainer.new()
	_section_body.add_child(cover_row)
	for cv in SectionSystem.COVERS:
		var b := Button.new()
		var cover: String = cv
		b.text = cover.capitalize()
		b.toggle_mode = true
		b.button_pressed = str(sec.get("cover_choice", "diplomatic")) == cover
		b.tooltip_text = {
			"diplomatic": "Attached to our embassy: no delay and no cost, but embassies are watched closely. Needs our station in that country (otherwise commercial cover is used).",
			"commercial": "A trade delegation: 10 more days and 0.03M to arrange. Exposed: expelled.",
			"illegal": "False identities: 25 more days and 0.06M, and twice as hard to spot. Exposed: the chief is arrested and their service turns on us for a year.",
		}[cover]
		var sid := int(sec["id"])
		b.pressed.connect(func() -> void:
			sections.set_cover_choice(sid, cover)
			_refresh_section_panel()
			_refresh_info())
		cover_row.add_child(b)
	if sections.travelling(sec):
		var stop := Button.new()
		stop.text = "Stay where it is"
		var id := int(sec["id"])
		stop.pressed.connect(func() -> void:
			sections.cancel_move(id)
			_rebuild_markers()
			_refresh_section_panel())
		_section_body.add_child(stop)
	var close := Button.new()
	close.text = "Done (Esc)"
	close.pressed.connect(_select_section.bind(-1))
	_section_body.add_child(close)
	_place_section_panel.call_deferred()


## Bottom right, just as tall as its contents.
func _place_section_panel() -> void:
	if _section_panel == null:
		return
	_section_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_section_panel.size = _section_panel.get_combined_minimum_size()
	var right_edge := get_viewport_rect().size.x
	if _dock != null and _dock.visible:
		right_edge *= 1.0 - DOCK_WIDTH
	_section_panel.position = Vector2(right_edge, get_viewport_rect().size.y) - _section_panel.size - Vector2(16, 16)


## A dashed line from a travelling section to where it is going.
class TravelLine extends Control:
	var from := Vector2.ZERO
	var to := Vector2.ZERO

	func _draw() -> void:
		draw_dashed_line(from, to, Color(1, 1, 1, 0.8), 4.0, 9.0)
		draw_dashed_line(from, to, Color("#6fbf73"), 2.0, 9.0)
		draw_circle(to, 4.0, Color("#6fbf73"))
