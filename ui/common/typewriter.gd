class_name Typewriter
extends RefCounted
## The game's document fonts: Courier Prime (typed text) and Special Elite
## (stamps and markings). Both are free fonts; licences in assets/fonts/.
## Each font has a Latin-Extended fallback for names such as "Popescu-Eşti".

static var _cache: Dictionary = {}


static func regular() -> Font:
	return _load("courier-prime-latin-400-normal", "courier-prime-latin-ext-400-normal")


static func bold() -> Font:
	return _load("courier-prime-latin-700-normal", "courier-prime-latin-ext-700-normal")


static func italic() -> Font:
	return _load("courier-prime-latin-400-italic", "courier-prime-latin-ext-400-italic")


static func stamp() -> Font:
	return _load("special-elite-latin-400-normal", "special-elite-latin-ext-400-normal")


static func _load(main: String, extended: String) -> Font:
	if not _cache.has(main):
		var font: FontFile = load("res://assets/fonts/%s.woff2" % main)
		var ext: FontFile = load("res://assets/fonts/%s.woff2" % extended)
		var variation := FontVariation.new()
		variation.base_font = font
		variation.fallbacks = [ext]
		_cache[main] = variation
	return _cache[main]


## A theme for screens styled as a desk with papers: typewriter font everywhere.
static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = regular()
	t.default_font_size = 15
	return t
