class_name DocumentView
extends ScrollContainer
## A sheet of paper showing one document: classification marking, file number
## and date, a title, To/From/Subject lines, the typed body, a signature and an
## optional rubber stamp. Documents are plain dictionaries made by
## DocumentWriter:
##   classification, file, date, title, to, from, subject, body (BBCode),
##   signature, stamp, stamp_color (Color, optional)

const PAPER := Color("#efe7d2")
const PAPER_EDGE := Color("#c9bc98")
const INK := Color("#22201c")
const INK_FADED := Color("#6b6456")
const RED := Color("#9b1c1c")

var _classification: Label
var _file_label: Label
var _title: Label
var _header: RichTextLabel
var _body: RichTextLabel
var _signature: Label
var _stamp: Label
## Collapsible sections: a body with several CAPITALISED bold headings shows
## its opening and first section; the rest fold into clickable headings.
var _doc: Dictionary = {}
var _sections: Array = []          ## [{heading: String, lines: Array[String]}]
static var _remembered: Dictionary = {}


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)

	var paper := PanelContainer.new()
	paper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = PAPER_EDGE
	style.set_border_width_all(1)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 10
	style.shadow_offset = Vector2(4, 6)
	style.content_margin_left = 44
	style.content_margin_right = 44
	style.content_margin_top = 28
	style.content_margin_bottom = 36
	paper.add_theme_stylebox_override("panel", style)
	margin.add_child(paper)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	paper.add_child(column)

	var top := HBoxContainer.new()
	column.add_child(top)
	_classification = _label(Typewriter.stamp(), 20, RED)
	_classification.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_classification)
	_file_label = _label(Typewriter.regular(), 13, INK_FADED)
	_file_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_file_label)

	var title_row := HBoxContainer.new()
	column.add_child(title_row)
	_title = _label(Typewriter.bold(), 22, INK)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_title)

	_header = _rich(14)
	column.add_child(_header)
	var rule := HSeparator.new()
	var rule_style := StyleBoxLine.new()
	rule_style.color = INK_FADED
	rule_style.thickness = 1
	rule.add_theme_stylebox_override("separator", rule_style)
	column.add_child(rule)

	_body = _rich(15)
	_body.meta_underlined = false
	_body.meta_clicked.connect(_on_meta)
	column.add_child(_body)

	_signature = _label(Typewriter.italic(), 14, INK_FADED)
	_signature.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_signature)

	# A rubber stamp at the end of the title row, slightly askew.
	_stamp = _label(Typewriter.stamp(), 22, RED)
	var stamp_style := StyleBoxFlat.new()
	stamp_style.bg_color = Color(0, 0, 0, 0)
	stamp_style.border_color = RED
	stamp_style.set_border_width_all(3)
	stamp_style.set_corner_radius_all(4)
	stamp_style.set_content_margin_all(6)
	_stamp.add_theme_stylebox_override("normal", stamp_style)
	_stamp.rotation = deg_to_rad(-7.0)
	_stamp.modulate.a = 0.8
	_stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_stamp)

	show_document({})


func show_document(doc: Dictionary) -> void:
	_classification.text = " ".join(str(doc.get("classification", "")).split(""))
	var file_line: Array[String] = []
	for key in ["file", "date"]:
		if str(doc.get(key, "")) != "":
			file_line.append(str(doc[key]))
	_file_label.text = "\n".join(file_line)
	_title.text = str(doc.get("title", "")).to_upper()
	var header: Array[String] = []
	for key in ["to", "from", "subject"]:
		if str(doc.get(key, "")) != "":
			header.append("[b]%s:[/b]  %s" % [key.to_upper(), doc[key]])
	_header.text = "\n".join(header)
	_header.visible = not header.is_empty()
	_doc = doc
	_sections = _split(str(doc.get("body", "")))
	_render_body()
	_signature.text = str(doc.get("signature", ""))
	_stamp.text = str(doc.get("stamp", ""))
	_stamp.visible = _stamp.text != ""
	var stamp_color: Color = doc.get("stamp_color", RED)
	_stamp.add_theme_color_override("font_color", stamp_color)
	(_stamp.get_theme_stylebox("normal") as StyleBoxFlat).border_color = stamp_color
	scroll_vertical = 0


## Splits a body at lines that start with a bold, capitalised heading.
static func _split(body: String) -> Array:
	var sections: Array = [{"heading": "", "lines": []}]
	var heading := RegEx.new()
	heading.compile("^\\[b\\]([A-Z0-9][A-Z0-9 ,'\\-:()&]{2,})\\[/b\\]")
	for line in body.split("\n"):
		var m := heading.search(line)
		if m != null and m.get_string(1).strip_edges() == m.get_string(1).strip_edges().to_upper() and m.get_string(1).length() >= 3:
			sections.append({"heading": line, "name": m.get_string(1).strip_edges(), "lines": []})
		else:
			sections[-1]["lines"].append(line)
	return sections


func _key(index: int) -> String:
	return "%s/%s" % [str(_doc.get("title", "")), str(_sections[index].get("name", index))]


func _is_open(index: int) -> bool:
	if index == 0 or _sections.size() <= 3:
		return true
	var key := _key(index)
	if _remembered.has(key):
		return bool(_remembered[key])
	return index == 1


func _render_body() -> void:
	var out: Array[String] = []
	for i in _sections.size():
		var sec: Dictionary = _sections[i]
		var lines: Array = sec["lines"]
		while not lines.is_empty() and str(lines[-1]).strip_edges() == "":
			lines = lines.slice(0, lines.size() - 1)
		if i == 0:
			out.append_array(lines)
			continue
		if _sections.size() <= 3:
			out.append(sec["heading"])
			out.append_array(lines)
			out.append("")
			continue
		var open := _is_open(i)
		var count := lines.filter(func(l: Variant) -> bool: return str(l).strip_edges() != "").size()
		out.append("[url=%d][color=#22201c]%s %s[/color][/url]%s" % [i, "▾" if open else "▸", sec["heading"],
				"" if open or count == 0 else "  [color=#6b6456][i](%d)[/i][/color]" % count])
		if open:
			out.append_array(lines)
			out.append("")
	_body.text = "\n".join(out).strip_edges()


func _on_meta(meta: Variant) -> void:
	var index := int(str(meta))
	if index <= 0 or index >= _sections.size():
		return
	_remembered[_key(index)] = not _is_open(index)
	var keep := scroll_vertical
	_render_body()
	await get_tree().process_frame
	scroll_vertical = keep


func _label(font: Font, size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _rich(size: int) -> RichTextLabel:
	var rich := RichTextLabel.new()
	rich.bbcode_enabled = true
	rich.fit_content = true
	rich.scroll_active = false
	rich.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rich.add_theme_font_override("normal_font", Typewriter.regular())
	rich.add_theme_font_override("bold_font", Typewriter.bold())
	rich.add_theme_font_override("italics_font", Typewriter.italic())
	for kind in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		rich.add_theme_font_size_override(kind, size)
	rich.add_theme_color_override("default_color", INK)
	return rich
