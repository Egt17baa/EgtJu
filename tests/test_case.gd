class_name TestCase
extends RefCounted
## Base class for tests. The runner creates one fresh instance per test method.

## Scene tree for integration tests; set by the runner before the test starts.
var tree: SceneTree
var checks: int = 0
var failures: PackedStringArray = []


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures.append(msg)


func check_eq(actual: Variant, expected: Variant, msg: String = "") -> void:
	var equal: bool = _comparable(actual, expected) and actual == expected
	check(equal, _describe(msg, "expected <%s>, got <%s>" % [expected, actual]))


func check_near(actual: float, expected: float, eps: float = 0.001, msg: String = "") -> void:
	check(absf(actual - expected) <= eps,
			_describe(msg, "expected <%s> +/- %s, got <%s>" % [expected, eps, actual]))


func _describe(msg: String, detail: String) -> String:
	return detail if msg.is_empty() else "%s: %s" % [msg, detail]


## Comparing unrelated Variant types with == is a script error, so rule it out first.
func _comparable(a: Variant, b: Variant) -> bool:
	if typeof(a) == typeof(b) or a == null or b == null:
		return true
	var numbers: Array[int] = [TYPE_INT, TYPE_FLOAT]
	var strings: Array[int] = [TYPE_STRING, TYPE_STRING_NAME]
	return (typeof(a) in numbers and typeof(b) in numbers) \
			or (typeof(a) in strings and typeof(b) in strings)
