class_name DocumentView
extends ScrollContainer
## One document on a flat dark card: a classification tag, file number and
## date, a title, To/From/Subject lines, the body, a signature and an optional
## status tag. Documents are plain dictionaries made by
## DocumentWriter:
##   classification, file, date, title, to, from, subject, body (BBCode),
##   signature, stamp, stamp_color (Color, optional)

const PAPER := Palette.PANEL
const PAPER_EDGE := Palette.LINE
const INK := Palette.TEXT
const INK_FADED := Palette.TEXT_DIM
const RED := Palette.ACCENT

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
	style.border_width_top = 3
	style.set_corner_radius_all(4)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 20
	style.content_margin_bottom = 24
	paper.add_theme_stylebox_override("panel", style)
	margin.add_child(paper)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	paper.add_child(column)

	var top := HBoxContainer.new()
	column.add_child(top)
	_classification = _label(Typewriter.bold(), 11, RED)
	_classification.add_theme_stylebox_override("normal", _tag_style(RED))
	_classification.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top.add_child(_classification)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(gap)
	_file_label = _label(Typewriter.regular(), 12, INK_FADED)
	_file_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_file_label)

	var title_row := HBoxContainer.new()
	column.add_child(title_row)
	_title = _label(Typewriter.bold(), 21, INK)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_title)

	_header = _rich(13)
	_header.add_theme_color_override("default_color", INK_FADED)
	column.add_child(_header)
	var rule := HSeparator.new()
	var rule_style := StyleBoxLine.new()
	rule_style.color = PAPER_EDGE
	rule_style.thickness = 1
	rule.add_theme_stylebox_override("separator", rule_style)
	column.add_child(rule)

	_body = _rich(15)
	_body.meta_underlined = false
	_body.meta_clicked.connect(_on_meta)
	column.add_child(_body)

	_signature = _label(Typewriter.italic(), 12, INK_FADED)
	_signature.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	column.add_child(_signature)

	# A status tag at the end of the title row.
	_stamp = _label(Typewriter.bold(), 12, RED)
	_stamp.add_theme_stylebox_override("normal", _tag_style(RED))
	_stamp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_stamp)

	show_document({})


func show_document(doc: Dictionary) -> void:
	_classification.text = str(doc.get("classification", "")).to_upper()
	_classification.visible = _classification.text != ""
	var file_line: Array[String] = []
	for key in ["file", "date"]:
		if str(doc.get(key, "")) != "":
			file_line.append(str(doc[key]))
	_file_label.text = "  ·  ".join(file_line)
	_title.text = _sentence(str(doc.get("title", "")))
	var header: Array[String] = []
	for key in ["to", "from", "subject"]:
		if str(doc.get(key, "")) != "":
			header.append("%s  [color=#e3e1db]%s[/color]" % [key.capitalize(), doc[key]])
	_header.text = "\n".join(header)
	_header.visible = not header.is_empty()
	_doc = doc
	_sections = _split(str(doc.get("body", "")))
	_render_body()
	_signature.text = str(doc.get("signature", ""))
	_stamp.text = str(doc.get("stamp", ""))
	_stamp.visible = _stamp.text != ""
	var stamp_color: Color = doc.get("stamp_color", RED)
	stamp_color = _on_dark(stamp_color)
	_stamp.add_theme_color_override("font_color", stamp_color)
	_stamp.add_theme_stylebox_override("normal", _tag_style(stamp_color))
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


## Short documents never fold.
const FOLD_LINES := 16


func _folds() -> bool:
	if _sections.size() <= 3:
		return false
	var lines := 0
	for sec: Dictionary in _sections:
		lines += (sec["lines"] as Array).size() + 1
	return lines > FOLD_LINES


func _is_open(index: int) -> bool:
	if index == 0 or not _folds():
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
		if not _folds():
			out.append(_heading(sec["heading"]))
			out.append_array(lines)
			out.append("")
			continue
		var open := _is_open(i)
		var count := lines.filter(func(l: Variant) -> bool: return str(l).strip_edges() != "").size()
		out.append("[url=%d][color=#e3e1db]%s %s[/color][/url]%s" % [i, "▾" if open else "▸", _heading(sec["heading"]),
				"" if open or count == 0 else "  [color=#8b919a][i](%d)[/i][/color]" % count])
		if open:
			out.append_array(lines)
			out.append("")
	_body.text = "\n".join(out).strip_edges()


## A body heading as a small accent-coloured caption.
static func _heading(line: String) -> String:
	return "[font_size=12][color=#d9573f]%s[/color][/font_size]" % line


## Titles were typed in capitals; shown now in sentence case.
static func _sentence(text: String) -> String:
	if text == "" or text != text.to_upper():
		return text
	var low := text.to_lower()
	return low.left(1).to_upper() + low.substr(1)


## Stamp colours were chosen for paper; brighten dark ones for the dark card.
static func _on_dark(c: Color) -> Color:
	return c if c.get_luminance() > 0.35 else c.lightened(0.45)


static func _tag_style(color: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(color, 0.12)
	s.border_color = Color(color, 0.7)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 8
	s.content_margin_right = 8
	s.content_margin_top = 2
	s.content_margin_bottom = 2
	return s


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
	rich.add_theme_constant_override("line_separation", 3)
	return rich
