class_name ActionBar
extends HFlowContainer
## The actions under an open file, kept short: buttons are collected with a
## group name, then laid out. A group with one action is a plain button; a group
## with several becomes one menu ("Operations ▾"). Ungrouped actions are the
## file's main choices and always show as buttons.

var _items: Array = []        ## [{button: Button, group: String}]
var _orphans: Array[Button] = []


func _init() -> void:
	add_theme_constant_override("h_separation", 6)
	add_theme_constant_override("v_separation", 6)


func clear_actions() -> void:
	for child in get_children():
		child.queue_free()
	for b in _orphans:
		b.queue_free()
	_orphans.clear()
	_items.clear()


## Collects a ready-made Button (text, disabled, tooltip and pressed connection
## already set).
func add_button(button: Button, group: String = "") -> void:
	_items.append({"button": button, "group": group})


func add(text: String, callback: Callable, disabled: bool = false, tip: String = "", group: String = "") -> void:
	var b := Button.new()
	b.text = text
	b.disabled = disabled
	b.tooltip_text = tip
	b.pressed.connect(callback)
	add_button(b, group)


## Lays the collected actions out.
func commit() -> void:
	var groups := {}
	var order: Array[String] = []
	for item in _items:
		var g: String = item["group"]
		if not groups.has(g):
			groups[g] = []
			order.append(g)
		groups[g].append(item["button"])
	# Main choices first.
	if groups.has(""):
		for b: Button in groups[""]:
			_style(b, true)
			add_child(b)
	for g in order:
		if g == "":
			continue
		var buttons: Array = groups[g]
		if buttons.size() == 1:
			_style(buttons[0], false)
			add_child(buttons[0])
			continue
		add_child(_menu(g, buttons))


func _menu(group: String, buttons: Array) -> MenuButton:
	var menu := MenuButton.new()
	menu.text = group + "  ▾"
	menu.flat = false
	_style(menu, false)
	var popup := menu.get_popup()
	var all_disabled := true
	for i in buttons.size():
		var b: Button = buttons[i]
		popup.add_item(b.text, i)
		popup.set_item_disabled(i, b.disabled)
		popup.set_item_tooltip(i, b.tooltip_text)
		all_disabled = all_disabled and b.disabled
		_orphans.append(b)
	menu.disabled = all_disabled
	popup.id_pressed.connect(func(id: int) -> void:
		var b: Button = buttons[id]
		if not b.disabled:
			b.pressed.emit())
	return menu


func _style(control: Control, primary: bool) -> void:
	control.add_theme_font_size_override("font_size", 13)
	control.add_theme_color_override("font_color", Color("#eef0f2") if primary else Color("#c9ccd1"))
	control.add_theme_color_override("font_hover_color", Color.WHITE)
	control.add_theme_color_override("font_disabled_color", Color("#8b919a"))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#3a2a22") if primary else Color("#2a2a2c")
		if state == "hover" or state == "pressed":
			box.bg_color = box.bg_color.lightened(0.15)
		elif state == "disabled":
			box.bg_color = Color("#222224")
		elif state == "focus":
			box.draw_center = false
		box.border_color = Color("#d9573f") if primary else Color("#4a4a4e")
		box.set_border_width_all(1)
		box.set_corner_radius_all(2)
		box.content_margin_left = 10
		box.content_margin_right = 10
		box.content_margin_top = 4
		box.content_margin_bottom = 4
		control.add_theme_stylebox_override(state, box)
