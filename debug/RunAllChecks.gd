extends SceneTree

const TYPE_SCAN_SCRIPT := "res://debug/TypeStrictScan.gd"
const INTEGRITY_SCRIPT := "res://debug/IntegrityTest.gd"
const SCENE_SMOKE_SCRIPT := "res://debug/SceneSmokeTest.gd"


func _resolve_godot_exe_path() -> String:
	var from_env: String = OS.get_environment("GODOT_EXE_PATH")
	if not from_env.is_empty() and FileAccess.file_exists(from_env):
		return from_env
	var running: String = OS.get_executable_path()
	if not running.is_empty() and FileAccess.file_exists(running):
		return running
	return "D:/Godot/godot.exe"

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[RunAllChecks] START")

	var type_scan_ok := _run_check("TypeStrictScan", [TYPE_SCAN_SCRIPT, "--strict"])
	var integrity_ok := _run_check("IntegrityTest", [INTEGRITY_SCRIPT])
	var scene_smoke_ok := _run_check("SceneSmokeTest", [SCENE_SMOKE_SCRIPT])

	if type_scan_ok and integrity_ok and scene_smoke_ok:
		print("[RunAllChecks] SUCCESS")
		quit(0)
		return

	print("[RunAllChecks] FAIL")
	quit(1)

func _run_check(check_name: String, args: Array[String]) -> bool:
	var all_args: Array[String] = ["--path", ProjectSettings.globalize_path("res://"), "--headless", "-s"]
	all_args.append_array(args)
	var godot_exe: String = _resolve_godot_exe_path()
	print("[RunAllChecks] RUN %s -> %s %s" % [check_name, godot_exe, " ".join(all_args)])
	var output: Array = []
	var exit_code := OS.execute(godot_exe, all_args, output, true)
	for line in output:
		print("[RunAllChecks][%s] %s" % [check_name, String(line)])
	var ok := exit_code == 0
	print("[RunAllChecks] %s %s" % [check_name, "SUCCESS" if ok else "FAIL"])
	return ok
