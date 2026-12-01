extends "res://tests/test_case.gd"
## Loads every script in the project so parse errors in code that no other test
## touches (UI, autoloads) are caught too.

const ROOTS := ["res://core", "res://ui", "res://tests"]


func test_all_scripts_load() -> void:
	var paths: Array[String] = []
	for root in ROOTS:
		_collect(root, paths)
	assert_true(paths.size() > 10, "found only %d scripts" % paths.size())
	for path in paths:
		var script := load(path) as GDScript
		assert_true(script != null and script.can_instantiate(), "script does not compile: " + path)


func _collect(dir_path: String, out: Array[String]) -> void:
	for file_name in DirAccess.get_files_at(dir_path):
		if file_name.ends_with(".gd"):
			out.append(dir_path.path_join(file_name))
	for sub in DirAccess.get_directories_at(dir_path):
		_collect(dir_path.path_join(sub), out)
