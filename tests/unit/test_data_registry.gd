extends "res://tests/test_case.gd"


func test_project_data_loads_without_errors() -> void:
	var registry := DataRegistry.new()
	registry.load_directory("res://data")
	assert_eq(registry.errors.size(), 0, "errors: %s" % str(registry.errors))
	for category in ["traits", "regime_types", "blocs"]:
		assert_true(registry.has_category(category), "missing category " + category)
		assert_true(registry.get_all(category).size() > 0, "empty category " + category)


func test_every_entry_has_a_name() -> void:
	var registry := DataRegistry.new()
	registry.load_directory("res://data")
	for category in registry.categories():
		for entry in registry.get_all(category):
			assert_true(entry.has("name"), "%s/%s has no name" % [category, entry["id"]])


func test_get_entry() -> void:
	var registry := DataRegistry.new()
	registry.load_directory("res://data")
	assert_eq(registry.get_entry("traits", "brave").get("name"), "Brave")
	assert_eq(registry.get_entry("traits", "does_not_exist"), {})
	assert_eq(registry.get_entry("no_such_category", "brave"), {})


func test_missing_directory_reports_error() -> void:
	var registry := DataRegistry.new()
	registry.load_directory("res://no_such_directory")
	assert_eq(registry.errors.size(), 1)
