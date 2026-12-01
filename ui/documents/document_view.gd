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
	_body.text = str(doc.get("body", ""))
	_signature.text = str(doc.get("signature", ""))
	_stamp.text = str(doc.get("stamp", ""))
	_stamp.visible = _stamp.text != ""
	var stamp_color: Color = doc.get("stamp_color", RED)
	_stamp.add_theme_color_override("font_color", stamp_color)
	(_stamp.get_theme_stylebox("normal") as StyleBoxFlat).border_color = stamp_color
	scroll_vertical = 0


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
