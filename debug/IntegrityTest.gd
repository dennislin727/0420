extends SceneTree

const STAGE_ID := "stage_1_1"

var _signal_bus: Node
var _progression_signals: Node
var _stage_signals: Node
var _save_manager: Node
var _stamina_manager: Node
var _stage_flow: Node
var _stage_reward: Node
var _bgm_manager: Node

var _seen_stamina_spent := false
var _seen_save_requested := false
var _seen_save_completed := false
var _seen_pet_evolved_probe := false

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	print("[IntegrityTest] START")
	if not _resolve_autoloads():
		await _cleanup_before_exit()
		quit(1)
		return

	var contract_ok := _assert_progression_contract() and _assert_signalbus_no_pet_signals() and _assert_gameflow_signal_bus_bridge()
	_assert_log(contract_ok, "ProgressionSignals contract + SignalBus regression")
	if not contract_ok:
		print("[IntegrityTest] FAIL")
		await _cleanup_before_exit()
		quit(1)
		return

	_run_progression_emit_probe()
	await _idle_frames(1)
	_assert_log(_seen_pet_evolved_probe, "ProgressionSignals pet_evolved emit/connect")

	_connect_probes()
	_prepare_clean_state()

	var start_ok: bool = bool(_stage_flow.request_start_stage(STAGE_ID, false))
	await _idle_frames(2)
	_assert_log(start_ok and _seen_stamina_spent, "Signal A stamina_spent")

	if _stage_signals != null:
		_stage_signals.emit_signal("stage_cleared", STAGE_ID, 3, [])
	await _idle_frames(4)
	_assert_log(_seen_save_requested and _seen_save_completed, "Signal B save_requested/save_completed")

	var stars_ok := _verify_saved_stars()
	_assert_log(stars_ok, "Save stars_stage_1_1 == 3")

	var all_ok := (
		_seen_stamina_spent
		and _seen_save_requested
		and _seen_save_completed
		and stars_ok
		and _seen_pet_evolved_probe
	)
	if all_ok:
		print("[IntegrityTest] SUCCESS")
		await _cleanup_before_exit()
		quit(0)
	else:
		print("[IntegrityTest] FAIL")
		await _cleanup_before_exit()
		quit(1)

func _resolve_autoloads() -> bool:
	_signal_bus = root.get_node_or_null("/root/SignalBus")
	_progression_signals = root.get_node_or_null("/root/ProgressionSignals")
	_stage_signals = root.get_node_or_null("/root/StageSignals")
	_save_manager = root.get_node_or_null("/root/SaveManager")
	_stamina_manager = root.get_node_or_null("/root/StaminaManager")
	_stage_flow = root.get_node_or_null("/root/StageFlowService")
	_stage_reward = root.get_node_or_null("/root/StageRewardService")
	_bgm_manager = root.get_node_or_null("/root/BgmManager")

	var ok := true
	ok = _require_node(_signal_bus, "SignalBus") and ok
	ok = _require_node(_progression_signals, "ProgressionSignals") and ok
	ok = _require_node(root.get_node_or_null("/root/AnalyticsHub"), "AnalyticsHub") and ok
	ok = _require_node(_stage_signals, "StageSignals") and ok
	ok = _require_node(_save_manager, "SaveManager") and ok
	ok = _require_node(_stamina_manager, "StaminaManager") and ok
	ok = _require_node(_stage_flow, "StageFlowService") and ok
	ok = _require_node(_stage_reward, "StageRewardService") and ok
	_assert_log(ok, "Autoload access")
	return ok


func _assert_progression_contract() -> bool:
	if _progression_signals == null:
		return false
	var required: PackedStringArray = PackedStringArray([
		"pet_star_upgraded",
		"pet_level_changed",
		"pet_evolved",
		"homestead_pet_refresh_requested",
	])
	for sig_name in required:
		if not _progression_signals.has_signal(sig_name):
			print("[IntegrityTest] FAIL ProgressionSignals missing signal: %s" % sig_name)
			return false
	return true


func _assert_gameflow_signal_bus_bridge() -> bool:
	var bus: Node = root.get_node_or_null("/root/SignalBus")
	var game_flow: Node = root.get_node_or_null("/root/GameFlow")
	if bus == null or game_flow == null:
		print("[IntegrityTest] FAIL GameFlow signal bridge: missing autoload")
		return false
	var required_flow: PackedStringArray = PackedStringArray([
		"game_flow_shell_tab_requested",
		"game_flow_homestead_shop_requested",
		"game_flow_world_map_stage_focus_requested",
		"game_flow_pet_evolution_material_focus_requested",
	])
	for sig_name in required_flow:
		if not bus.has_signal(sig_name):
			print("[IntegrityTest] FAIL SignalBus missing signal: %s" % sig_name)
			return false

	bus.emit_signal("game_flow_shell_tab_requested", GameFlow.TAB_PET)
	var tab: int = int(game_flow.call("consume_shell_tab"))
	if tab != GameFlow.TAB_PET:
		print("[IntegrityTest] FAIL GameFlow consume_shell_tab expected TAB_PET got=%d" % tab)
		return false

	const PROBE_SHOP := "integrity_probe_homestead_shop"
	bus.emit_signal("game_flow_homestead_shop_requested", PROBE_SHOP)
	var shop: String = String(game_flow.call("consume_homestead_shop"))
	if shop != PROBE_SHOP:
		print("[IntegrityTest] FAIL GameFlow consume_homestead_shop got=%s" % shop)
		return false

	const PROBE_STAGE := "integrity_probe_stage_focus"
	bus.emit_signal("game_flow_world_map_stage_focus_requested", PROBE_STAGE)
	var stage_id: String = String(game_flow.call("consume_world_map_stage_focus"))
	if stage_id != PROBE_STAGE:
		print("[IntegrityTest] FAIL GameFlow consume_world_map_stage_focus got=%s" % stage_id)
		return false

	const PROBE_MAT := "integrity_probe_evolution_material"
	bus.emit_signal("game_flow_pet_evolution_material_focus_requested", PROBE_MAT)
	var mat: String = String(game_flow.call("consume_pet_evolution_focus"))
	if mat != PROBE_MAT:
		print("[IntegrityTest] FAIL GameFlow consume_pet_evolution_focus got=%s" % mat)
		return false

	return true


func _assert_signalbus_no_pet_signals() -> bool:
	if _signal_bus == null:
		return false
	var banned: PackedStringArray = PackedStringArray([
		"pet_star_upgraded",
		"pet_level_changed",
		"pet_evolved",
		"homestead_pet_refresh_requested",
	])
	for sig_name in banned:
		if _signal_bus.has_signal(sig_name):
			print("[IntegrityTest] FAIL SignalBus must not declare: %s" % sig_name)
			return false
	return true


func _run_progression_emit_probe() -> void:
	if _progression_signals == null or not _progression_signals.has_signal("pet_evolved"):
		return
	_progression_signals.pet_evolved.connect(_on_pet_evolved_probe, CONNECT_ONE_SHOT)
	_progression_signals.emit_signal("pet_evolved", "integrity_probe", "from_form", "to_form", false)


func _on_pet_evolved_probe(
	_instance_id: String,
	_from_form_id: String,
	_to_form_id: String,
	_is_special: bool
) -> void:
	if _instance_id == "integrity_probe":
		_seen_pet_evolved_probe = true


func _connect_probes() -> void:
	if _stage_signals != null and _stage_signals.has_signal("stamina_spent") and not _stage_signals.stamina_spent.is_connected(_on_stamina_spent):
		_stage_signals.stamina_spent.connect(_on_stamina_spent)
	if _signal_bus.has_signal("save_requested") and not _signal_bus.save_requested.is_connected(_on_save_requested):
		_signal_bus.save_requested.connect(_on_save_requested)
	if _signal_bus.has_signal("save_completed") and not _signal_bus.save_completed.is_connected(_on_save_completed):
		_signal_bus.save_completed.connect(_on_save_completed)

func _prepare_clean_state() -> void:
	if _bgm_manager != null and _bgm_manager.has_method("set_test_mode_silent"):
		_bgm_manager.call("set_test_mode_silent", true)
	if _save_manager.has_method("load_or_create"):
		_save_manager.load_or_create()
	if _stamina_manager != null and _stamina_manager.has_method("refill_to_full"):
		_stamina_manager.call("refill_to_full", "integrity_test_refill")
	if _save_manager.has_method("record_stage_result"):
		_save_manager.record_stage_result(STAGE_ID, 0, false)
	if _save_manager.has_method("save_now"):
		_save_manager.save_now("integrity_test_setup")

func _verify_saved_stars() -> bool:
	var cfg := ConfigFile.new()
	if cfg.load("user://save_data.cfg") != OK:
		print("[IntegrityTest] FAIL load user://save_data.cfg")
		return false
	var stars := int(cfg.get_value("stage_progress", "stars_" + STAGE_ID, 0))
	print("[IntegrityTest] stage stars from save = %d" % stars)
	return stars == 3

func _on_stamina_spent(_amount: int, _reason: String, stage_id: String) -> void:
	if stage_id == STAGE_ID:
		_seen_stamina_spent = true

func _on_save_requested(_reason: String) -> void:
	_seen_save_requested = true

func _on_save_completed(_reason: String, success: bool) -> void:
	if success:
		_seen_save_completed = true

func _require_node(node: Node, autoload_name: String) -> bool:
	if node == null:
		print("[IntegrityTest] FAIL missing autoload: %s" % autoload_name)
		return false
	print("[IntegrityTest] SUCCESS autoload: %s" % autoload_name)
	return true

func _assert_log(ok: bool, label: String) -> void:
	if ok:
		print("[IntegrityTest] SUCCESS %s" % label)
	else:
		print("[IntegrityTest] FAIL %s" % label)

func _idle_frames(count: int) -> void:
	for _i in range(maxi(count, 1)):
		await process_frame


func _cleanup_before_exit() -> void:
	if _stage_signals != null and _stage_signals.has_signal("stamina_spent") and _stage_signals.stamina_spent.is_connected(_on_stamina_spent):
		_stage_signals.stamina_spent.disconnect(_on_stamina_spent)
	if _signal_bus != null and _signal_bus.has_signal("save_requested") and _signal_bus.save_requested.is_connected(_on_save_requested):
		_signal_bus.save_requested.disconnect(_on_save_requested)
	if _signal_bus != null and _signal_bus.has_signal("save_completed") and _signal_bus.save_completed.is_connected(_on_save_completed):
		_signal_bus.save_completed.disconnect(_on_save_completed)
	if _bgm_manager != null and _bgm_manager.has_method("_release_players_for_shutdown"):
		_bgm_manager.call("_release_players_for_shutdown")
	if _bgm_manager != null and _bgm_manager.has_method("set_test_mode_silent"):
		_bgm_manager.call("set_test_mode_silent", false)
	await _cleanup_transient_root_nodes()


func _cleanup_transient_root_nodes() -> void:
	var autoload_cfg: Dictionary = ProjectSettings.get_setting("autoload", {})
	for child in root.get_children():
		if child == null:
			continue
		if autoload_cfg.has(child.name):
			continue
		child.queue_free()
	await _idle_frames(2)
