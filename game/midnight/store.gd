extends RefCounted
## Isolated persistence for Midnight Mystery Mode (user://Midnight/save.json).
## Redirects to qa/midnight/save-<pid>.json when --check is present.

const DEFAULT_PATH := "user://Midnight/save.json"

var path := ""
var data: Dictionary = _defaults()


static func _defaults() -> Dictionary:
	return {
		"version": 1,
		"started": false,
		"chapter": 1,
		"gentle_horror": false,
		"sanity": 100.0,
		"flashlight_mode": 1,
		"radio_freq": 88.5,
		"clues": [],
		"rules_found": [],
		"contradictions": [],
		"anomalies_captured": [],
		"frequencies_tuned": [],
		"rooms_visited": [],
		"anomalies_seen": [],
		"loop_cleared": false,
		"endings_unlocked": [],
		"encounters_cleared": [],
		"dawn_broken": false,
		"ending": "",
		"player_pos": [6.0, 248.0],
		"player_yaw": 0.0,
	}


func setup() -> void:
	if "--check" in OS.get_cmdline_user_args():
		path = ProjectSettings.globalize_path("res://../qa/midnight/save-%d.json" % OS.get_process_id())
	else:
		path = ProjectSettings.globalize_path(DEFAULT_PATH)
	load_data()


func load_data() -> void:
	data = _defaults()
	if path.is_empty():
		return
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var txt: String = FileAccess.get_file_as_string(candidate)
		var parsed: Variant = JSON.parse_string(txt)
		if parsed is Dictionary:
			_merge_valid(parsed)
			return


func _merge_valid(parsed: Dictionary) -> void:
	data["started"] = bool(parsed.get("started", false))
	data["chapter"] = clampi(int(parsed.get("chapter", 1)), 1, 4)
	data["gentle_horror"] = bool(parsed.get("gentle_horror", false))
	data["sanity"] = clampf(float(parsed.get("sanity", 100.0)), 0.0, 100.0)
	data["flashlight_mode"] = clampi(int(parsed.get("flashlight_mode", 1)), 0, 2)
	data["radio_freq"] = clampf(float(parsed.get("radio_freq", 88.5)), 87.5, 108.0)
	data["ending"] = String(parsed.get("ending", ""))
	data["player_yaw"] = float(parsed.get("player_yaw", 0.0))
	if parsed.get("player_pos") is Array and (parsed["player_pos"] as Array).size() >= 2:
		var pp: Array = parsed["player_pos"]
		data["player_pos"] = [float(pp[0]), float(pp[1])]
	for key in ["clues", "rules_found", "contradictions", "anomalies_captured", "frequencies_tuned", "rooms_visited", "anomalies_seen", "endings_unlocked", "encounters_cleared"]:
		if parsed.get(key) is Array:
			var arr: Array = []
			for item in parsed[key]:
				var s: String = String(item)
				if s != "" and not arr.has(s):
					arr.append(s)
			data[key] = arr
	data["loop_cleared"] = bool(parsed.get("loop_cleared", false))
	data["dawn_broken"] = bool(parsed.get("dawn_broken", false))


func has_save() -> bool:
	if path.is_empty():
		setup()
	return bool(data.get("started", false))


func start_new(gentle: bool) -> void:
	data = _defaults()
	data["started"] = true
	data["gentle_horror"] = gentle
	save()


func save() -> bool:
	if path.is_empty():
		return false
	var base_dir: String = path.get_base_dir()
	if DirAccess.make_dir_recursive_absolute(base_dir) != OK and not DirAccess.dir_exists_absolute(base_dir):
		return false
	var tmp: String = path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	if FileAccess.file_exists(path):
		var prev_txt: String = FileAccess.get_file_as_string(path)
		var bak := FileAccess.open(path + ".bak", FileAccess.WRITE)
		if bak:
			bak.store_string(prev_txt)
			bak.close()
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		DirAccess.remove_absolute(path)
		err = DirAccess.rename_absolute(tmp, path)
	return err == OK


func _add_unique(field: String, id: String) -> bool:
	var arr: Array = data.get(field, [])
	if arr.has(id):
		return false
	arr.append(id)
	data[field] = arr
	save()
	return true


func add_clue(id: String) -> bool:
	return _add_unique("clues", id)


func add_rule(id: String) -> bool:
	return _add_unique("rules_found", id)


func resolve_contradiction(pair_id: String) -> bool:
	return _add_unique("contradictions", pair_id)


func record_spectral(id: String) -> bool:
	return _add_unique("anomalies_captured", id)


func record_frequency(id: String) -> bool:
	return _add_unique("frequencies_tuned", id)


func set_gentle_horror(gentle: bool) -> void:
	data["gentle_horror"] = gentle
	save()


func set_sanity(val: float) -> void:
	var floor_val: float = 25.0 if bool(data.get("gentle_horror", false)) else 5.0
	data["sanity"] = clampf(val, floor_val, 100.0)


func save_position(pos: Vector3, yaw: float) -> void:
	data["player_pos"] = [pos.x, -pos.z]
	data["player_yaw"] = yaw
	save()


func mark_room_visited(id: String) -> bool:
	return _add_unique("rooms_visited", id)


func record_anomaly_seen(id: String) -> bool:
	return _add_unique("anomalies_seen", id)


func set_loop_cleared(ok: bool) -> void:
	data["loop_cleared"] = ok
	save()


func set_chapter(ch: int) -> bool:
	var target: int = clampi(ch, 1, 4)
	if target <= int(data.get("chapter", 1)):
		return false
	data["chapter"] = target
	save()
	return true


func record_encounter(id: String) -> bool:
	return _add_unique("encounters_cleared", id)


func unlock_ending(ending_id: String) -> bool:
	data["ending"] = ending_id
	var arr: Array = data.get("endings_unlocked", [])
	if ending_id != "" and not arr.has(ending_id):
		arr.append(ending_id)
	data["endings_unlocked"] = arr
	data["dawn_broken"] = (ending_id == "true_dawn")
	save()
	return true
