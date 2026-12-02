class_name Typewriter
extends RefCounted
## The game's fonts and theme. Despite the old name, the text is now IBM Plex
## Sans (free, SIL Open Font License; licence in assets/fonts/), set flat on
## dark panels. Each font has a Latin-Extended fallback for names such as
## "Popescu-Eşti".

static var _cache: Dictionary = {}


static func regular() -> Font:
	return _load("ibm-plex-sans-latin-400-normal", "ibm-plex-sans-latin-ext-400-normal")


static func bold() -> Font:
	return _load("ibm-plex-sans-latin-600-normal", "ibm-plex-sans-latin-ext-600-normal")


static func italic() -> Font:
	return _load("ibm-plex-sans-latin-400-italic", "ibm-plex-sans-latin-ext-400-italic")


## Markings and headings: the bold face, letter-spaced by callers.
static func stamp() -> Font:
	return bold()


static func _load(main: String, extended: String) -> Font:
	if not _cache.has(main):
		var font: FontFile = load("res://assets/fonts/%s.woff2" % main)
		var ext: FontFile = load("res://assets/fonts/%s.woff2" % extended)
		var variation := FontVariation.new()
		variation.base_font = font
		variation.fallbacks = [ext]
		_cache[main] = variation
	return _cache[main]


static func box(bg: Color, border: Color = Color(0, 0, 0, 0), margin: float = 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	if border.a > 0.0:
		s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = margin + 2
	s.content_margin_right = margin + 2
	s.content_margin_top = margin * 0.5
	s.content_margin_bottom = margin * 0.5
	return s


## The theme every screen uses: flat dark panels, light sans text, thin lines.
static func theme() -> Theme:
	if _cache.has("theme"):
		return _cache["theme"]
	var t := Theme.new()
	t.default_font = regular()
	t.default_font_size = 14
	t.set_color("font_color", "Label", Palette.TEXT)
	for kind in ["Button", "MenuButton", "OptionButton", "CheckBox", "CheckButton"]:
		t.set_color("font_color", kind, Palette.TEXT)
		t.set_color("font_hover_color", kind, Color.WHITE)
		t.set_color("font_pressed_color", kind, Color.WHITE)
		t.set_color("font_focus_color", kind, Palette.TEXT)
		t.set_color("font_disabled_color", kind, Color(Palette.TEXT_DIM, 0.6))
		t.set_stylebox("normal", kind, box(Palette.PANEL_RAISED, Palette.LINE))
		t.set_stylebox("hover", kind, box(Palette.PANEL_RAISED.lightened(0.08), Palette.LINE.lightened(0.2)))
		t.set_stylebox("pressed", kind, box(Palette.PANEL_RAISED.lightened(0.14), Palette.ACCENT))
		t.set_stylebox("disabled", kind, box(Palette.PANEL, Palette.LINE))
		var focus := box(Color(0, 0, 0, 0), Color(Palette.ACCENT, 0.6))
		focus.draw_center = false
		t.set_stylebox("focus", kind, focus)
	t.set_color("default_color", "RichTextLabel", Palette.TEXT)
	t.set_stylebox("panel", "PanelContainer", box(Palette.PANEL, Palette.LINE, 12))
	t.set_stylebox("panel", "Panel", box(Palette.PANEL, Palette.LINE))
	t.set_stylebox("panel", "ItemList", box(Palette.PANEL, Color(0, 0, 0, 0), 4))
	t.set_color("font_color", "ItemList", Palette.TEXT)
	t.set_color("font_selected_color", "ItemList", Color.WHITE)
	t.set_color("font_hovered_color", "ItemList", Color.WHITE)
	t.set_stylebox("selected", "ItemList", box(Palette.PANEL_RAISED, Palette.ACCENT, 4))
	t.set_stylebox("selected_focus", "ItemList", box(Palette.PANEL_RAISED, Palette.ACCENT, 4))
	t.set_stylebox("hovered", "ItemList", box(Palette.PANEL_RAISED, Color(0, 0, 0, 0), 4))
	var item_focus := box(Color(0, 0, 0, 0))
	item_focus.draw_center = false
	t.set_stylebox("focus", "ItemList", item_focus)
	t.set_color("guide_color", "ItemList", Color(Palette.LINE, 0.6))
	t.set_stylebox("panel", "PopupMenu", box(Palette.PANEL, Palette.LINE, 6))
	t.set_stylebox("hover", "PopupMenu", box(Palette.PANEL_RAISED, Color(0, 0, 0, 0), 6))
	t.set_color("font_color", "PopupMenu", Palette.TEXT)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_color("font_disabled_color", "PopupMenu", Color(Palette.TEXT_DIM, 0.6))
	t.set_stylebox("panel", "TooltipPanel", box(Palette.BG, Palette.LINE, 8))
	t.set_color("font_color", "TooltipLabel", Palette.TEXT)
	for kind in ["LineEdit", "TextEdit", "SpinBox"]:
		t.set_stylebox("normal", kind, box(Palette.BG, Palette.LINE))
		t.set_stylebox("focus", kind, box(Palette.BG, Palette.ACCENT))
		t.set_color("font_color", kind, Palette.TEXT)
	var rule := StyleBoxLine.new()
	rule.color = Palette.LINE
	rule.thickness = 1
	t.set_stylebox("separator", "HSeparator", rule)
	for bar in ["VScrollBar", "HScrollBar"]:
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0, 0, 0, 0)
		var grab := StyleBoxFlat.new()
		grab.bg_color = Palette.LINE
		grab.set_corner_radius_all(3)
		grab.content_margin_left = 3
		grab.content_margin_right = 3
		grab.content_margin_top = 3
		grab.content_margin_bottom = 3
		var grab_hover := grab.duplicate()
		grab_hover.bg_color = Palette.TEXT_DIM
		t.set_stylebox("scroll", bar, track)
		t.set_stylebox("grabber", bar, grab)
		t.set_stylebox("grabber_highlight", bar, grab_hover)
		t.set_stylebox("grabber_pressed", bar, grab_hover)
	_cache["theme"] = t
	return t
