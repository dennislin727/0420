extends Resource
class_name MonsterResource

@export var monster_id: String = ""
@export var display_name: String = ""
@export_enum("fire", "water", "wood", "neutral") var attribute: String = "neutral"

@export var base_stats: Dictionary = {
	"hp": 0,
	"atk": 0,
	"def": 0,
	"speed": 0,
	"crit_rate": 0.0,
	"crit_damage": 1.5
}

@export var skills: Array[Dictionary] = []

@export_file("*.tres") var sprite_frames_path: String = ""
@export var is_boss: bool = false

# is_boss=true 時由戰鬥系統決定啟用下列能力，不在 Resource 內硬寫行為。
@export var boss_flags: Dictionary = {
	"has_cut_in": true,
	"has_special_windup": true,
	"interruptible_by_cc_ultimate": true
}
