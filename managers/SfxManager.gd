extends Node

const SETTINGS_SFX_KEY := "sfx"
const AUDIO_BUS_SFX := "SFX"
## Align loudness curve with `BgmManager` so BGM/SFX sliders feel consistent.
const GLOBAL_VOLUME_OFFSET_DB := -5.0


func _ready() -> void:
	_connect_signal_bus()
	_apply_sfx_setting_initial()


func _connect_signal_bus() -> void:
	var bus: Node = get_node_or_null("/root/SignalBus")
	if bus == null:
		return
	if bus.has_signal("settings_changed") and not bus.settings_changed.is_connected(_on_settings_changed):
		bus.settings_changed.connect(_on_settings_changed)


func _on_settings_changed(key: String, value: Variant) -> void:
	if key != SETTINGS_SFX_KEY:
		return
	_apply_volume_from_percent(float(value))


func _apply_sfx_setting_initial() -> void:
	var sm: Node = get_node_or_null("/root/SaveManager")
	if sm == null or not sm.has_method("get_setting"):
		_apply_volume_from_percent(80.0)
		return
	_apply_volume_from_percent(float(sm.call("get_setting", SETTINGS_SFX_KEY, 80)))


func _apply_volume_from_percent(percent_raw: float) -> void:
	var bus_idx := AudioServer.get_bus_index(AUDIO_BUS_SFX)
	if bus_idx < 0:
		return
	var percent: float = clampf(percent_raw, 0.0, 100.0)
	var volume_db: float
	if percent <= 0.0:
		volume_db = -80.0
	else:
		volume_db = linear_to_db(percent / 100.0) + GLOBAL_VOLUME_OFFSET_DB
	volume_db = clampf(volume_db, -80.0, 6.0)
	AudioServer.set_bus_volume_db(bus_idx, volume_db)
