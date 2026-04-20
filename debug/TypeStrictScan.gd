extends SceneTree

const ROOT_DIR := "res://"
const OUTPUT_PATH := "user://type_strict_scan_report.txt"

var _gd_files: Array[String] = []
var _findings: Array[String] = []
var _strict_mode: bool = false

func _init() -> void:
	_strict_mode = "--strict" in OS.get_cmdline_args()
	call_deferred("_run")

func _run() -> void:
	_collect_gd_files(ROOT_DIR)
	_gd_files.sort()
	for path in _gd_files:
		_scan_file(path)
	_write_report()
	print("[TypeStrictScan] scanned files: %d" % _gd_files.size())
	print("[TypeStrictScan] findings: %d" % _findings.size())
	print("[TypeStrictScan] report: %s" % OUTPUT_PATH)
	if _strict_mode and not _findings.is_empty():
		print("[TypeStrictScan] STRICT_FAIL")
		quit(1)
		return
	print("[TypeStrictScan] SUCCESS")
	quit(0)

func _collect_gd_files(dir_path: String) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	while true:
		var entry_name := dir.get_next()
		if entry_name.is_empty():
			break
		if entry_name.begins_with("."):
			continue
		var child_path := dir_path.path_join(entry_name)
		if dir.current_is_dir():
			if entry_name == ".godot":
				continue
			_collect_gd_files(child_path)
		elif entry_name.ends_with(".gd"):
			_gd_files.append(child_path)
	dir.list_dir_end()

func _scan_file(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var line_no := 0
	while not f.eof_reached():
		line_no += 1
		var line := f.get_line()
		var t := line.strip_edges()
		if t.is_empty() or t.begins_with("#"):
			continue
		# High risk in warnings-as-errors mode:
		# 1) var x := something.get(...)
		if t.begins_with("var ") and ":=" in t and ".get(" in t:
			_findings.append("%s:%d [HIGH] := with .get(...) -> %s" % [path, line_no, t])
		# 2) var x := load(...)
		if t.begins_with("var ") and ":=" in t and "load(" in t:
			_findings.append("%s:%d [HIGH] := with load(...) -> %s" % [path, line_no, t])
		# 3) max()/min() generic with := can become Variant
		if t.begins_with("var ") and ":=" in t and ("max(" in t or "min(" in t):
			_findings.append("%s:%d [MED] := with max/min generic -> %s" % [path, line_no, t])
	f.close()

func _write_report() -> void:
	var out := FileAccess.open(OUTPUT_PATH, FileAccess.WRITE)
	if out == null:
		return
	out.store_line("Type Strict Scan Report")
	out.store_line("Total files: %d" % _gd_files.size())
	out.store_line("Total findings: %d" % _findings.size())
	out.store_line("")
	for row in _findings:
		out.store_line(row)
	out.close()
