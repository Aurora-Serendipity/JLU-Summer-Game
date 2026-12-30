extends RefCounted
## Persistent progress storage for Phase 1 outdoor activities.
## Isolated from user saves when --check is present.

const DEFAULT_PATH := "user://Activities/progress.json"

var path := ""
var data: Dictionary = _defaults()


static func _defaults() -> Dictionary:
	return {
		"version": 1,
		"races": {},
		"fish": {},
		"swans": {"fed": 0},
		"tour": {"visited": []},
	}


func setup() -> void:
	if "--check" in OS.get_cmdline_user_args():
		path = ProjectSettings.globalize_path("res://../qa/activities/progress-%d.json" % OS.get_process_id())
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
	if parsed.get("races") is Dictionary:
		data["races"] = parsed["races"].duplicate(true)
	if parsed.get("fish") is Dictionary:
		data["fish"] = parsed["fish"].duplicate(true)
	if parsed.get("swans") is Dictionary:
		var fed_val: int = maxi(0, int(parsed["swans"].get("fed", 0)))
		data["swans"] = {"fed": fed_val}
	if parsed.get("tour") is Dictionary and parsed["tour"].get("visited") is Array:
		var visited: Array = []
		for item in parsed["tour"]["visited"]:
			var idx: int = int(item)
			if not visited.has(idx):
				visited.append(idx)
		data["tour"] = {"visited": visited}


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
		# Fallback on Windows if destination already exists during rename.
		DirAccess.remove_absolute(path)
		err = DirAccess.rename_absolute(tmp, path)
	return err == OK


func race_record(id: String) -> Dictionary:
	var races: Dictionary = data["races"]
	if races.has(id) and races[id] is Dictionary:
		return races[id]
	return {}


func record_race(id: String, sec: float, medal: int) -> Dictionary:
	var races: Dictionary = data["races"]
	var cur: Dictionary = race_record(id).duplicate(true)
	var prev_best: float = float(cur.get("best", INF))
	var is_pb: bool = sec < prev_best
	var prev_medal: int = int(cur.get("medal", 0))
	var best_val: float = sec if is_pb else prev_best
	var next_medal: int = maxi(prev_medal, medal)
	var runs: int = int(cur.get("runs", 0)) + 1
	races[id] = {"best": best_val, "medal": next_medal, "runs": runs}
	save()
	return {"is_pb": is_pb, "best": best_val, "medal": next_medal, "runs": runs, "new_medal": next_medal > prev_medal}


func fish_record(id: String) -> Dictionary:
	var fish: Dictionary = data["fish"]
	if fish.has(id) and fish[id] is Dictionary:
		return fish[id]
	return {}


func record_fish(id: String, cm: float) -> Dictionary:
	var fish: Dictionary = data["fish"]
	var cur: Dictionary = fish_record(id).duplicate(true)
	var is_new: bool = cur.is_empty()
	var prev_max: float = float(cur.get("max_cm", 0.0))
	var is_record: bool = cm > prev_max
	var count: int = int(cur.get("count", 0)) + 1
	var max_cm: float = cm if is_record else prev_max
	fish[id] = {"count": count, "max_cm": max_cm}
	save()
	return {"is_new": is_new, "is_record": is_record, "count": count, "max_cm": max_cm}


func record_swan_feed() -> int:
	var swans: Dictionary = data["swans"]
	var fed: int = int(swans.get("fed", 0)) + 1
	swans["fed"] = fed
	save()
	return fed


func swan_fed() -> int:
	var swans: Dictionary = data["swans"]
	return int(swans.get("fed", 0))


func swan_title() -> String:
	var fed: int = swan_fed()
	if fed >= 20:
		return "清湖知音"
	if fed >= 8:
		return "羽翼之友"
	if fed >= 3:
		return "岸边常客"
	if fed >= 1:
		return "初遇天鹅"
	return "初来乍到"


func mark_tour(idx: int) -> void:
	var tour: Dictionary = data["tour"]
	var visited: Array = tour.get("visited", [])
	if not visited.has(idx):
		visited.append(idx)
		tour["visited"] = visited
		save()


func fish_species_count() -> int:
	var fish: Dictionary = data["fish"]
	return fish.size()


func total_medals() -> int:
	var races: Dictionary = data["races"]
	var total: int = 0
	for id in races:
		if races[id] is Dictionary and int(races[id].get("medal", 0)) > 0:
			total += 1
	return total
