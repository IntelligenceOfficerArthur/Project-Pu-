extends "res://tests/test_case.gd"
## Consistency checks for character content: traits, attributes and factions.

const TRAIT_CATEGORIES := ["temperament", "character", "ability", "vice", "virtue", "background", "health"]
const FACTION_CATEGORIES := ["military", "security", "state", "elite", "society", "opposition", "underworld", "foreign"]

var registry := DataRegistry.new()


func _init() -> void:
	registry.load_directory("res://data")


func test_trait_modifiers_use_known_attributes() -> void:
	for t in registry.get_all("traits"):
		for key in t.get("modifiers", {}):
			assert_false(registry.get_entry("character_attributes", key).is_empty(),
				"trait '%s' modifies unknown attribute '%s'" % [t["id"], key])


func test_trait_opposites_exist_and_are_mutual() -> void:
	for t in registry.get_all("traits"):
		for other_id in t.get("opposites", []):
			var other := registry.get_entry("traits", other_id)
			assert_false(other.is_empty(), "trait '%s' lists unknown opposite '%s'" % [t["id"], other_id])
			if not other.is_empty():
				assert_true(other.get("opposites", []).has(t["id"]),
					"'%s' lists '%s' as opposite but not the other way round" % [t["id"], other_id])


func test_trait_categories_are_known() -> void:
	for t in registry.get_all("traits"):
		assert_true(TRAIT_CATEGORIES.has(t.get("category")), "trait '%s' has unknown category" % t["id"])


func test_faction_categories_are_known() -> void:
	assert_true(registry.get_all("factions").size() > 0, "no factions")
	for f in registry.get_all("factions"):
		assert_true(FACTION_CATEGORIES.has(f.get("category")), "faction '%s' has unknown category" % f["id"])


func test_attribute_ranges_are_valid() -> void:
	for a in registry.get_all("character_attributes"):
		assert_true(int(a["min"]) < int(a["max"]), "attribute '%s' has min >= max" % a["id"])
