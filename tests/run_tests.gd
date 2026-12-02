extends Node
## Minimal test runner, no plugins needed. Runs as a scene (run_tests.tscn) so
## that the autoloads exist, like in the real game.
##
## Run from the project folder:
##   godot --headless --import            (once, builds the class cache)
##   godot --headless res://tests/run_tests.tscn
##   godot --headless res://tests/run_tests.tscn -- --only=stations   (one file)
## Exit code is 0 when all tests pass, 1 otherwise.

const TEST_DIR := "res://tests/unit"


## Counts script errors (e.g. calling a method on null) so that a test which
## crashes part-way fails instead of silently passing.
class ErrorCounter extends Logger:
	var script_errors: Array[String] = []
	var _mutex := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_SCRIPT:
			_mutex.lock()
			script_errors.append("%s (%s:%d in %s)" % [rationale if rationale != "" else code, file, line, function])
			_mutex.unlock()

	func _log_message(_message: String, _error: bool) -> void:
		pass


## Optional: run only test files whose name contains this text
## (godot --headless res://tests/run_tests.tscn -- --only=investigations).
var _filter := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			_filter = arg.trim_prefix("--only=")
	var errors := ErrorCounter.new()
	OS.add_logger(errors)
	var total := 0
	var failed := 0
	var files := Array(DirAccess.get_files_at(TEST_DIR))
	files.sort()
	for file_name: String in files:
		if not (file_name.begins_with("test_") and file_name.ends_with(".gd")):
			continue
		if _filter != "" and not file_name.contains(_filter):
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
			errors.script_errors.clear()
			var test: Variant = script.new()
			test.call(method_name)
			for e in errors.script_errors:
				test.failures.append("script error: " + e)
			if test.failures.is_empty():
				print("PASS  %s :: %s" % [file_name, method_name])
			else:
				failed += 1
				printerr("FAIL  %s :: %s" % [file_name, method_name])
				for failure in test.failures:
					printerr("        " + failure)
	print("\n%d tests, %d failed" % [total, failed])
	get_tree().quit(1 if failed > 0 or total == 0 else 0)
