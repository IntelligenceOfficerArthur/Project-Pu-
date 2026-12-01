extends Node
## Minimal test runner, no plugins needed. Runs as a scene (run_tests.tscn) so
## that the autoloads exist, like in the real game.
##
## Run from the project folder:
##   godot --headless --import            (once, builds the class cache)
##   godot --headless res://tests/run_tests.tscn
## Exit code is 0 when all tests pass, 1 otherwise.

const TEST_DIR := "res://tests/unit"


func _ready() -> void:
	var total := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at(TEST_DIR))
	files.sort()
	for file_name: String in files:
		if not (file_name.begins_with("test_") and file_name.ends_with(".gd")):
			continue
		var script: GDScript = load(TEST_DIR.path_join(file_name))
		if script == null:
			printerr("FAIL  could not load %s" % file_name)
			failed += 1
			continue
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if not method_name.begins_with("test_"):
				continue
			total += 1
			var test: Variant = script.new()
			test.call(method_name)
			if test.failures.is_empty():
				print("PASS  %s :: %s" % [file_name, method_name])
			else:
				failed += 1
				printerr("FAIL  %s :: %s" % [file_name, method_name])
				for failure in test.failures:
					printerr("        " + failure)
	print("\n%d tests, %d failed" % [total, failed])
	get_tree().quit(1 if failed > 0 or total == 0 else 0)
