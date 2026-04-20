@tool
extends Node
class_name StageTemplatePreview

@export var stage_data: StageResource:
	set(value):
		stage_data = value
		_request_preview_refresh()

@export var background_target_path: NodePath = NodePath("../Environment/BattleBackground")
@export var enemy_anchor_root_path: NodePath = NodePath("../Actors/EnemyPreviewAnchors")
@export var preview_root_path: NodePath = NodePath("../Actors/PreviewMonsters")

var _background_target: TextureRect
var _enemy_anchor_root: Node2D
var _preview_root: Node2D
var _refresh_requested: bool = false


func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	_resolve_nodes()
	_request_preview_refresh()
	set_process(true)


func _process(_delta: float) -> void:
	if not Engine.is_editor_hint():
		return
	if not _refresh_requested:
		return
	_refresh_requested = false
	_refresh_preview()


func _resolve_nodes() -> void:
	_background_target = get_node_or_null(background_target_path) as TextureRect
	_enemy_anchor_root = get_node_or_null(enemy_anchor_root_path) as Node2D
	_preview_root = get_node_or_null(preview_root_path) as Node2D


func _refresh_preview() -> void:
	if not Engine.is_editor_hint():
		return
	if _preview_root == null:
		_resolve_nodes()
	if _preview_root != null:
		for c in _preview_root.get_children():
			c.queue_free()
	_render_background_preview()
	_render_enemy_preview()


func _request_preview_refresh() -> void:
	if not Engine.is_editor_hint():
		return
	_refresh_requested = true


func _render_background_preview() -> void:
	if _background_target == null:
		return
	if stage_data == null or stage_data.background_path.is_empty():
		return
	if not ResourceLoader.exists(stage_data.background_path):
		return
	var tex: Texture2D = load(stage_data.background_path) as Texture2D
	if tex != null:
		_background_target.texture = tex


func _render_enemy_preview() -> void:
	if stage_data == null or _preview_root == null or _enemy_anchor_root == null:
		return
	if stage_data.waves.is_empty():
		return
	var first_wave: Dictionary = stage_data.waves[0] as Dictionary
	var monsters: Array = first_wave.get("monsters", [])
	if monsters.is_empty():
		return
	var anchors: Array[Node2D] = []
	for c in _enemy_anchor_root.get_children():
		if c is Node2D:
			anchors.append(c as Node2D)
	if anchors.is_empty():
		return
	for i in range(mini(monsters.size(), anchors.size())):
		var marker: Node2D = anchors[i]
		var monster_id: String = String((monsters[i] as Dictionary).get("monster_id", "monster"))
		var lbl := Label.new()
		lbl.text = "PREVIEW %s" % monster_id
		lbl.position = marker.position + Vector2(-48, -14)
		lbl.add_theme_font_size_override("font_size", 12)
		_preview_root.add_child(lbl)
