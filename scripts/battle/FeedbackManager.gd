extends Node
class_name FeedbackManager

@export var battle_config: BattleConfigResource
@export var loot_target_path: NodePath

@onready var loot_target: Node2D = get_node_or_null(loot_target_path)

func play_critical_bounce(target: Node2D) -> void:
	if battle_config == null:
		return
	var duration = float(battle_config.battle_rules.get("crit_bounce_duration_sec", 0.0))
	var bounce_offset = Vector2(0.0, float(battle_config.feedback_settings.get("crit_bounce_offset_y", 0.0)))
	var start_position := target.global_position
	var tween := create_tween()
	tween.tween_property(target, "global_position", start_position + bounce_offset, duration)
	tween.tween_property(target, "global_position", start_position, duration)

func spawn_and_magnet_loot(origin: Vector2, item_id: String, amount: int, source: String) -> void:
	if battle_config == null:
		return
	var loot_node := Node2D.new()
	loot_node.global_position = origin
	add_child(loot_node)

	var lift_duration = float(battle_config.projectile_settings.get("travel_time_sec", 0.2))
	var lift_offset = Vector2(0.0, float(battle_config.feedback_settings.get("loot_lift_offset_y", 0.0)))
	var tween := create_tween()
	tween.tween_property(loot_node, "global_position", origin + lift_offset, lift_duration)
	if loot_target != null:
		tween.tween_property(loot_node, "global_position", loot_target.global_position, lift_duration)
	tween.finished.connect(loot_node.queue_free)

	if has_node("/root/EconomySignals"):
		get_node("/root/EconomySignals").emit_signal("item_granted", item_id, amount, source)
