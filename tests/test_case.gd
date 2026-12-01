extends RefCounted
## Base class for tests. Test files live in tests/unit, are named test_*.gd,
## extend this script and define methods named test_*.

var failures: Array[String] = []


func assert_true(condition: bool, message: String = "expected true") -> void:
	if not condition:
		failures.append(message)


func assert_false(condition: bool, message: String = "expected false") -> void:
	if condition:
		failures.append(message)


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	if actual != expected:
		failures.append("%sexpected <%s> but got <%s>" % [_prefix(message), str(expected), str(actual)])


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	if actual == unexpected:
		failures.append("%sdid not expect <%s>" % [_prefix(message), str(unexpected)])


func _prefix(message: String) -> String:
	return "" if message.is_empty() else message + ": "
