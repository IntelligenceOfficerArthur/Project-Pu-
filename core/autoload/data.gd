extends Node
## Game content loaded from res://data at startup.
## NOTE: when exporting, add "*.json" to the export resource filter.

const DATA_DIR := "res://data"

var registry := DataRegistry.new()


func _ready() -> void:
	registry.load_directory(DATA_DIR)
	for error in registry.errors:
		push_error("Data: " + error)


func get_entry(category: String, id: String) -> Dictionary:
	return registry.get_entry(category, id)


func get_all(category: String) -> Array[Dictionary]:
	return registry.get_all(category)
