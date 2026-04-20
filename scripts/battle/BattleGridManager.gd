extends Node
class_name BattleGridManager

## 3×3 九格棋盤的座標權威來源與占位管理。
## 其他系統（BattleManager、BattleDragController、BattleTelegraphLayer）
## 均查此類取座標，不自行計算。
##
## **縮小／放大整塊九宮格**：在 Inspector 調 `cell_w`、`cell_h`（愈小格愈小；灰底格線會跟著變）。
## - 橫向置中（邏輯寬 360、三格等寬）：可設 `grid_origin_x = 180.0 - cell_w`。
## - 底列中心約在 y=473 時：可設 `grid_origin_y = 473.0 - 2.0 * cell_h`（最下排為 row=2）。

const COLS: int = 3
const ROWS: int = 3
const CELL_COUNT: int = 9

enum ActorSnapMode {
	## 角色根節點對齊格子中心（舊行為）
	CELL_CENTER,
	## 角色根節點對齊格子底邊中心（讓腳貼格底；腳下 LocalUI 條可自然垂到格外）
	CELL_BOTTOM_CENTER,
}

## 第一格（row0,col0）的中心 x 座標（世界坐標）
@export var grid_origin_x: float = 84.0
## 第一格（row0,col0）的中心 y 座標（世界坐標）
@export var grid_origin_y: float = 281.0
## 每格寬度（px）
@export var cell_w: float = 96.0
## 每格高度（px）
@export var cell_h: float = 96.0
## 可視化格位錨點根節點（預設讀 BattleGrid/Positions 下 Cell0~Cell8）
@export var grid_positions_root_path: NodePath = NodePath("../BattlefieldRoot/BattleGrid/Positions")
## 我方角色落點：預設貼格底，避免「腳下條」把角色視覺頂到格外。
@export var ally_actor_snap: ActorSnapMode = ActorSnapMode.CELL_BOTTOM_CENTER
## 額外微調（像素）：正值通常代表「再往下」一點（依美術錨點調整）
@export var ally_actor_snap_extra: Vector2 = Vector2.ZERO

## 長度 9，儲存每格中心世界座標
var _cell_positions: Array[Vector2] = []
## 長度 9，每格當前占用者（PetAnimController 或 null）
var _grid_actors: Array = []


func _ready() -> void:
	_rebuild_positions()


## 重新計算格位座標（export 值改變後呼叫）
func _rebuild_positions() -> void:
	_cell_positions.clear()
	_grid_actors.clear()
	for _i in range(CELL_COUNT):
		_grid_actors.append(null)
	if _load_positions_from_markers():
		return
	for row in range(ROWS):
		for col in range(COLS):
			_cell_positions.append(Vector2(
				grid_origin_x + col * cell_w,
				grid_origin_y + row * cell_h
			))


## 回傳 row*3+col 的格子索引
func cell_index(row: int, col: int) -> int:
	return row * COLS + col


## 回傳格子中心世界座標；索引超界回傳 Vector2.ZERO
func get_cell_position(idx: int) -> Vector2:
	if idx < 0 or idx >= CELL_COUNT:
		return Vector2.ZERO
	return _cell_positions[idx]


## 回傳全部 9 格中心座標（淺複製）
func get_all_cell_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p in _cell_positions:
		out.append(p)
	return out


## 回傳格子大小 Vector2(cell_w, cell_h)
func get_cell_size() -> Vector2:
	return Vector2(cell_w, cell_h)


## 九格外接矩形（世界座標），供拖曳熱區、UI 對齊用
func get_grid_bounding_rect() -> Rect2:
	var half_w: float = cell_w * 0.5
	var half_h: float = cell_h * 0.5
	var min_x: float = grid_origin_x - half_w
	var max_x: float = grid_origin_x + float(COLS - 1) * cell_w + half_w
	var min_y: float = grid_origin_y - half_h
	var max_y: float = grid_origin_y + float(ROWS - 1) * cell_h + half_h
	return Rect2(min_x, min_y, max_x - min_x, max_y - min_y)


## 回傳距離 world_pos 最近的格子索引
func nearest_cell(world_pos: Vector2) -> int:
	var best_idx: int = 0
	var best_dist: float = INF
	for i in range(CELL_COUNT):
		var d: float = world_pos.distance_to(_cell_positions[i])
		if d < best_dist:
			best_dist = d
			best_idx = i
	return best_idx


## 回傳格子 idx 的占用者（PetAnimController 或 null）
func actor_in_cell(idx: int) -> Variant:
	if idx < 0 or idx >= CELL_COUNT:
		return null
	return _grid_actors[idx]


## 反查 actor 在哪格；不在格內回傳 -1
func cell_of_actor(actor: Variant) -> int:
	for i in range(CELL_COUNT):
		if _grid_actors[i] == actor:
			return i
	return -1


## 初始放置：把 actor 登記到 idx 格，並更新其世界位置
func register_actor(actor: Variant, idx: int) -> void:
	if idx < 0 or idx >= CELL_COUNT:
		return
	# 清除 actor 舊格位
	var old_idx: int = cell_of_actor(actor)
	if old_idx >= 0:
		_grid_actors[old_idx] = null
	_grid_actors[idx] = actor
	if actor != null and actor.has_method("set_home_position"):
		actor.set_home_position(_actor_home_position(actor, idx))


## 角色死亡後釋放格子
func remove_actor(actor: Variant) -> void:
	for i in range(CELL_COUNT):
		if _grid_actors[i] == actor:
			_grid_actors[i] = null
			return


## 嘗試將 actor 移至 target_idx。
## 空格直接移入；有其他 actor 則交換；成功回傳 true。
func try_move_actor(actor: Variant, target_idx: int) -> bool:
	if actor == null:
		return false
	if target_idx < 0 or target_idx >= CELL_COUNT:
		return false

	var src_idx: int = cell_of_actor(actor)
	var occupant: Variant = _grid_actors[target_idx]

	if occupant == null or occupant == actor:
		# 移到空格
		if src_idx >= 0:
			_grid_actors[src_idx] = null
		_grid_actors[target_idx] = actor
		if actor.has_method("set_home_position"):
			actor.set_home_position(_actor_home_position(actor, target_idx))
		return true
	else:
		# 與 occupant 交換
		if src_idx >= 0:
			_grid_actors[src_idx] = occupant
			if occupant.has_method("set_home_position"):
				occupant.set_home_position(_actor_home_position(occupant, src_idx))
		_grid_actors[target_idx] = actor
		if actor.has_method("set_home_position"):
			actor.set_home_position(_actor_home_position(actor, target_idx))
		return true


func _actor_home_position(actor: Variant, cell_idx: int) -> Vector2:
	var base: Vector2 = _cell_positions[cell_idx]
	if actor == null:
		return base
	var snap: ActorSnapMode = ActorSnapMode.CELL_CENTER
	if "team" in actor and String(actor.get("team")) == "ally":
		snap = ally_actor_snap
	match snap:
		ActorSnapMode.CELL_BOTTOM_CENTER:
			return base + Vector2(0.0, cell_h * 0.5) + ally_actor_snap_extra
		_:
			return base + ally_actor_snap_extra


## 回傳所有有我方角色的格子索引；allies 為 BattleManager._allies
func get_occupied_cells_by(allies: Array) -> Array[int]:
	var result: Array[int] = []
	for i in range(CELL_COUNT):
		if _grid_actors[i] != null and _grid_actors[i] in allies:
			result.append(i)
	return result


## 重置所有格位占用（波次切換使用）
func clear_all_actors() -> void:
	for i in range(CELL_COUNT):
		_grid_actors[i] = null


func _load_positions_from_markers() -> bool:
	var positions_root: Node = get_node_or_null(grid_positions_root_path)
	if positions_root == null:
		return false
	var markers_by_idx: Dictionary = {}
	for c in positions_root.get_children():
		if c is not Marker2D:
			continue
		var marker := c as Marker2D
		var suffix: String = marker.name.trim_prefix("Cell")
		if not suffix.is_valid_int():
			continue
		var idx: int = int(suffix)
		if idx < 0 or idx >= CELL_COUNT:
			continue
		markers_by_idx[idx] = marker
	if markers_by_idx.size() != CELL_COUNT:
		return false
	for idx in range(CELL_COUNT):
		var marker: Marker2D = markers_by_idx[idx] as Marker2D
		_cell_positions.append(marker.global_position)
	_update_cell_size_from_positions()
	return true


func _update_cell_size_from_positions() -> void:
	if _cell_positions.size() < CELL_COUNT:
		return
	var row0_col0: Vector2 = _cell_positions[0]
	var row0_col1: Vector2 = _cell_positions[1]
	var row1_col0: Vector2 = _cell_positions[3]
	var w: float = row0_col0.distance_to(row0_col1)
	var h: float = row0_col0.distance_to(row1_col0)
	if w > 1.0:
		cell_w = w
	if h > 1.0:
		cell_h = h
	grid_origin_x = row0_col0.x
	grid_origin_y = row0_col0.y
