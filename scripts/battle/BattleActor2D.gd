extends PetAnimController
class_name BattleActor2D

@export var show_local_ui: bool = true

@onready var _local_ui_root: CanvasItem = get_node_or_null("LocalUI") as CanvasItem


func _ready() -> void:
	super._ready()
	_apply_local_ui_visibility()


func set_show_local_ui(value: bool) -> void:
	show_local_ui = value
	_apply_local_ui_visibility()


func _apply_local_ui_visibility() -> void:
	if _local_ui_root != null:
		_local_ui_root.visible = show_local_ui
