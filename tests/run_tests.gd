extends SceneTree
## Runs every test_* method of tests/unit/test_*.gd and tests/integration/test_*.gd.
## Usage: tools/test.sh [filter]. The filter matches "path::method".

const TEST_DIRS: Array[String] = ["res://tests/unit", "res://tests/integration"]
## Wall-clock limit per test, so that awaiting something that never happens
## fails that test instead of hanging the run.
const TEST_TIMEOUT_MSEC: int = 20_000

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	_run_all()


func _run_all() -> void:
	# Let the root window enter the tree before any test uses it.
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var filter: String = args[0] if args.size() > 0 else ""
	for path: String in _find_scripts():
		await _run_script(path, filter)
	if _passed + _failed == 0:
		print("No tests matched '%s'" % filter)
	var ok: bool = _failed == 0 and _passed > 0
	print("RESULT: %s (%d passed, %d failed)" % ["OK" if ok else "FAILED", _passed, _failed])
	quit(0 if ok else 1)


func _find_scripts() -> PackedStringArray:
	var paths: PackedStringArray = []
	for dir: String in TEST_DIRS:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for file: String in DirAccess.get_files_at(dir):
			if file.begins_with("test_") and file.ends_with(".gd"):
				paths.append(dir.path_join(file))
	return paths


func _run_script(path: String, filter: String) -> void:
	var script: GDScript = load(path) as GDScript
	if script == null or not script.can_instantiate():
		_report(path, ["script does not compile"])
		return
	var probe: TestCase = script.new() as TestCase
	if probe == null:
		_report(path, ["script does not extend TestCase"])
		return
	var found: int = 0
	for method: Dictionary in script.get_script_method_list():
		var method_name: String = method["name"]
		if not method_name.begins_with("test_"):
			continue
		found += 1
		var id: String = "%s::%s" % [path.trim_prefix("res://tests/"), method_name]
		if filter.is_empty() or id.contains(filter):
			await _run_test(script, method_name, id)
	if found == 0:
		_report(path, ["script has no test_* methods"])


func _run_test(script: GDScript, method_name: String, id: String) -> void:
	var test: TestCase = script.new()
	test.tree = self
	var state: Dictionary[String, bool] = {"done": false}
	var run: Callable = func() -> void:
		await test.call(method_name)
		state["done"] = true
	run.call()
	var deadline: int = Time.get_ticks_msec() + TEST_TIMEOUT_MSEC
	while not state["done"] and Time.get_ticks_msec() < deadline:
		await process_frame
	var problems: PackedStringArray = test.failures.duplicate()
	if not state["done"]:
		problems.append("did not finish within %d s" % (TEST_TIMEOUT_MSEC / 1000))
	elif test.checks == 0:
		problems.append("made no checks")
	_report(id, problems)


func _report(id: String, problems: PackedStringArray) -> void:
	if problems.is_empty():
		_passed += 1
		print("PASS  ", id)
		return
	_failed += 1
	print("FAIL  ", id)
	for problem: String in problems:
		print("      ", problem)
