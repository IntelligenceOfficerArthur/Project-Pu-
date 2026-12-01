class_name DataRegistry
extends RefCounted
## Loads game content from JSON files.
##
## Each file in the data directory is one category, named after the file
## (traits.json -> "traits"). A file contains an array of objects, each with a
## unique "id". Content can be added or changed without touching code.

var errors: Array[String] = []
var _tables: Dictionary = {}   # category -> { id -> entry }
var _order: Dictionary = {}    # category -> [id, ...] in file order


func load_directory(dir_path: String) -> void:
	var files := DirAccess.get_files_at(dir_path)
	if files.is_empty():
		errors.append("%s: no data files found" % dir_path)
		return
	for file_name in files:
		if file_name.get_extension() == "json":
			load_file(dir_path.path_join(file_name))


func load_file(path: String) -> void:
	var category := path.get_file().get_basename()
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		errors.append("%s: empty or unreadable" % path)
		return
	var json := JSON.new()
	if json.parse(text) != OK:
		errors.append("%s:%d: %s" % [path, json.get_error_line(), json.get_error_message()])
		return
	if typeof(json.data) != TYPE_ARRAY:
		errors.append("%s: top level must be an array" % path)
		return
	if not _tables.has(category):
		_tables[category] = {}
		_order[category] = []
	var table: Dictionary = _tables[category]
	var order: Array = _order[category]
	for entry in json.data:
		if typeof(entry) != TYPE_DICTIONARY or not entry.has("id"):
			errors.append("%s: entry without an id" % path)
			continue
		var id := str(entry["id"])
		if table.has(id):
			errors.append("%s: duplicate id '%s'" % [path, id])
			continue
		table[id] = entry
		order.append(id)


## Adds one entry at runtime (used by tests; could be used by mods).
func add_entry(category: String, entry: Dictionary) -> void:
	if not _tables.has(category):
		_tables[category] = {}
		_order[category] = []
	var id := str(entry["id"])
	if not _tables[category].has(id):
		_order[category].append(id)
	_tables[category][id] = entry


func has_category(category: String) -> bool:
	return _tables.has(category)


func categories() -> Array:
	return _tables.keys()


## Returns the entry, or an empty dictionary if it does not exist.
func get_entry(category: String, id: String) -> Dictionary:
	return _tables.get(category, {}).get(id, {})


## All entries of a category, in file order.
func get_all(category: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var table: Dictionary = _tables.get(category, {})
	for id in _order.get(category, []):
		result.append(table[id])
	return result
