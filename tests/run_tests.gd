extends SceneTree
## Runs every test_* method of tests/unit/test_*.gd and tests/integration/test_*.gd.
## First checks that every script in src compiles, even if nothing loads it yet.
## Usage: tools/test.sh [filter | --compile-only]. The filter matches "path::method".
## With --part=K/N it runs only one of every N tests, so that N processes share them.
## With --seed=N the global generator begins each test there. It is always the same one if nothing is said, so that a
## failure repeats, alone or with the others; --seed=random takes another one and says which.
## After each test everything goes back to how it was, and what it left is said below it: see Leftovers.

const SOURCE_DIR: String = "res://src"
const COMPILE_ONLY_ARG: String = "--compile-only"
const PART_ARG: String = "--part="
const SEED_ARG: String = "--seed="
const RANDOM_SEED: String = "random"
const DEFAULT_SEED: int = 1
const TEST_DIRS: Array[String] = ["res://tests/unit", "res://tests/integration"]
## Limit per test, so that awaiting something that never happens fails that test instead
## of hanging the run. In game time, which is the same however busy the machine is.
const MAX_TICKS: int = 100_000
## A test that only waits for something real, such as the audio, runs through its ticks in
## an instant: it has this long in any case.
const LEAST_MSEC: int = 20_000
## In case the game time itself stops.
const MAX_MSEC: int = 180_000

var _passed: int = 0
var _failed: int = 0
var _part: int = 0
var _parts: int = 1
var _found: int = 0
var _seed: int = DEFAULT_SEED
## A Leftovers. Without its type: it needs the autoloads, which are not there yet when this is compiled.
var _leftovers: RefCounted


func _initialize() -> void:
	_run_all()


func _run_all() -> void:
	# Let the root window enter the tree before any test uses it.
	await process_frame
	(load("res://src/game/endless_director.gd") as GDScript).set("starts_anywhere", false)
	_leftovers = (load("res://tests/leftovers.gd") as GDScript).new(self)
	var args: Dictionary = read_args(OS.get_cmdline_user_args())
	var filter: String = args["filter"]
	_part = args["part"]
	_parts = args["parts"]
	_seed = args["seed"]
	print("Seed: %d" % _seed)
	if _part == 0:
		_check_sources_compile(SOURCE_DIR)
	if filter == COMPILE_ONLY_ARG:
		print("RESULT: %s (compile check, %d failed)" % ["OK" if _failed == 0 else "FAILED", _failed])
		quit(0 if _failed == 0 else 1)
		return
	for path: String in _find_scripts():
		await _run_script(path, filter)
	if _passed + _failed == 0:
		print("No tests matched '%s'" % filter)
	var ok: bool = _failed == 0 and _passed > 0
	print("RESULT: %s (%d passed, %d failed)" % ["OK" if ok else "FAILED", _passed, _failed])
	# The audio thread has to let go of what the last test was playing, and it goes in real
	# time, unlike the frames here.
	var start: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < AppExit.SOUND_SECONDS * 1000.0:
		await process_frame
	# As the game does: with tasks in the queue, the engine may never end.
	await AppExit.drain(self)
	quit(0 if ok else 1)


static func read_args(args: PackedStringArray) -> Dictionary:
	var read: Dictionary = {"filter": "", "part": 0, "parts": 1, "seed": DEFAULT_SEED}
	for arg: String in args:
		if arg.begins_with(PART_ARG):
			read["part"] = arg.trim_prefix(PART_ARG).get_slice("/", 0).to_int()
			read["parts"] = arg.get_slice("/", 1).to_int()
		elif arg.begins_with(SEED_ARG):
			var wanted: String = arg.trim_prefix(SEED_ARG)
			read["seed"] = RandomNumberGenerator.new().randi() if wanted == RANDOM_SEED else wanted.to_int()
		else:
			read["filter"] = arg
	return read


func _check_sources_compile(dir: String) -> void:
	for file: String in DirAccess.get_files_at(dir):
		if not file.ends_with(".gd"):
			continue
		var path: String = dir.path_join(file)
		var script: GDScript = load(path) as GDScript
		# A valid abstract class cannot be instantiated either.
		if script == null or not (script.can_instantiate() or script.is_abstract()):
			_report(path, ["script does not compile"])
	for subdir: String in DirAccess.get_directories_at(dir):
		_check_sources_compile(dir.path_join(subdir))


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
		if not filter.is_empty() and not id.contains(filter):
			continue
		_found += 1
		if _found % _parts == _part:
			await _run_test(script, method_name, id)
	if found == 0:
		_report(path, ["script has no test_* methods"])


func _run_test(script: GDScript, method_name: String, id: String) -> void:
	var result: Dictionary = await try_test(script.new(), method_name)
	_report(id, result["problems"])
	for what: String in result["left"]:
		print("      left: ", what)


## Runs it and puts back what it touched. Returns its "problems", and what it "left".
func try_test(test: TestCase, method_name: String, max_ticks: int = MAX_TICKS, least_msec: int = LEAST_MSEC) -> Dictionary:
	test.tree = self
	seed(_seed)
	var state: Dictionary[String, bool] = {"done": false}
	var run: Callable = func() -> void:
		await test.call(method_name)
		state["done"] = true
	run.call()
	var first_tick: int = Engine.get_physics_frames()
	var start: int = Time.get_ticks_msec()
	while not state["done"]:
		var spent: int = Time.get_ticks_msec() - start
		var ticks: int = Engine.get_physics_frames() - first_tick
		if spent > MAX_MSEC or (spent > least_msec and ticks > max_ticks):
			break
		await process_frame
	var problems: PackedStringArray = test.failures.duplicate()
	if not state["done"]:
		problems.append("did not finish in %d ticks and %d s" % [
				Engine.get_physics_frames() - first_tick, (Time.get_ticks_msec() - start) / 1000])
		# It would go on behind the next ones: this way it breaks as soon as it wakes up, before all is put back.
		test.tree = null
		await physics_frame
		await process_frame
	elif test.checks == 0:
		problems.append("made no checks")
	return {"problems": problems, "left": await _leftovers.call("sweep")}


func _report(id: String, problems: PackedStringArray) -> void:
	if problems.is_empty():
		_passed += 1
		print("PASS  ", id)
		return
	_failed += 1
	print("FAIL  ", id)
	for problem: String in problems:
		print("      ", problem)
