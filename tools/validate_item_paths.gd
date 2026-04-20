extends SceneTree

const _REQUIRED_ITEM_PATTERN := "\"required_item_id\"\\s*:\\s*\"([^\"]+)\""

var _refs_by_item: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("[validate_item_paths] START")
	_scan_stage_drop_items()
	_scan_recipe_items()
	_scan_farm_crop_items()
	_scan_pet_essence_items()
	_scan_special_evolution_required_items()
	_validate_referenced_items()


func _scan_stage_drop_items() -> void:
	for path in _collect_tres_paths_recursive("res://data/stages"):
		var res: Resource = load(path)
		if res is not StageResource:
			continue
		var stage: StageResource = res as StageResource
		for entry in stage.drop_table:
			if entry is not Dictionary:
				continue
			_add_ref(String((entry as Dictionary).get("item_id", "")), "%s drop_table" % path)


func _scan_recipe_items() -> void:
	for path in _collect_tres_paths_recursive("res://data/recipes"):
		var res: Resource = load(path)
		if res is not CraftRecipeResource:
			continue
		var recipe: CraftRecipeResource = res as CraftRecipeResource
		for input in recipe.input_items:
			if input is Dictionary:
				_add_ref(String((input as Dictionary).get("item_id", "")), "%s input_items" % path)
		for output in recipe.output_items:
			if output is Dictionary:
				_add_ref(String((output as Dictionary).get("item_id", "")), "%s output_items" % path)
		for unlock_item_id in recipe.unlock_item_ids:
			_add_ref(String(unlock_item_id), "%s unlock_item_ids" % path)


func _scan_farm_crop_items() -> void:
	for path in _collect_tres_paths_recursive("res://data/farm"):
		var res: Resource = load(path)
		if res is not FarmCropResource:
			continue
		var crop: FarmCropResource = res as FarmCropResource
		_add_ref(crop.seed_item_id, "%s seed_item_id" % path)
		_add_ref(crop.output_item_id, "%s output_item_id" % path)


func _scan_pet_essence_items() -> void:
	for path in _collect_tres_paths_recursive("res://data/pets"):
		var res: Resource = load(path)
		if res is not PetResource:
			continue
		var pet: PetResource = res as PetResource
		if not pet.star_essence_item_id.is_empty():
			_add_ref(pet.star_essence_item_id, "%s star_essence_item_id" % path)


func _scan_special_evolution_required_items() -> void:
	var regex := RegEx.new()
	var ok := regex.compile(_REQUIRED_ITEM_PATTERN)
	if ok != OK:
		push_warning("[validate_item_paths] regex compile failed for required_item_id")
		return
	for path in _collect_file_paths_recursive("res://scenes", ".tscn"):
		var text := _read_text_file(path)
		if text.is_empty():
			continue
		for result in regex.search_all(text):
			if result == null:
				continue
			var item_id: String = String(result.get_string(1))
			_add_ref(item_id, "%s special_evolution_rules" % path)


func _validate_referenced_items() -> void:
	var missing: Array[String] = []
	var item_ids: Array = _refs_by_item.keys()
	item_ids.sort()
	for id_variant in item_ids:
		var item_id: String = String(id_variant)
		var item_res: ItemResource = ItemDataHelper.load_item_by_id(item_id)
		if item_res == null:
			missing.append(item_id)

	if missing.is_empty():
		print("[validate_item_paths] SUCCESS referenced_item_count=%d" % item_ids.size())
		quit(0)
		return

	print("[validate_item_paths] FAIL missing_item_count=%d" % missing.size())
	for item_id in missing:
		print("  - missing item_id: %s" % item_id)
		var refs: Array = _refs_by_item.get(item_id, [])
		for ref in refs:
			print("      referenced at: %s" % String(ref))
	quit(1)


func _add_ref(item_id: String, source: String) -> void:
	var normalized: String = item_id.strip_edges()
	if normalized.is_empty() or normalized == "gold":
		return
	if not _refs_by_item.has(normalized):
		_refs_by_item[normalized] = []
	var refs: Array = _refs_by_item[normalized] as Array
	refs.append(source)


func _collect_tres_paths_recursive(root_dir: String) -> Array[String]:
	return _collect_file_paths_recursive(root_dir, ".tres")


func _collect_file_paths_recursive(root_dir: String, suffix: String) -> Array[String]:
	var out: Array[String] = []
	_collect_file_paths_recursive_impl(root_dir, suffix, out)
	out.sort()
	return out


func _collect_file_paths_recursive_impl(dir_path: String, suffix: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while not entry_name.is_empty():
		if entry_name.begins_with("."):
			entry_name = dir.get_next()
			continue
		var full_path := "%s/%s" % [dir_path, entry_name]
		if dir.current_is_dir():
			_collect_file_paths_recursive_impl(full_path, suffix, out)
		elif entry_name.ends_with(suffix):
			out.append(full_path)
		entry_name = dir.get_next()
	dir.list_dir_end()


func _read_text_file(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	return file.get_as_text()
