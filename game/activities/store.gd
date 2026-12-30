extends RefCounted
## Persistent progress storage for Phase 1 outdoor activities.
## Isolated from user saves when --check is present.

const DEFAULT_PATH := "user://Activities/progress.json"

var path := ""
var data: Dictionary = _defaults()


static func _defaults() -> Dictionary:
	return {
		"version": 3,
		"races": {},
		"fish": {},
		"swans": {"fed": 0},
		"tour": {"visited": []},
		"indoor": {"meals": 0, "study_min": 0, "study_count": 0, "piano_notes": 0, "piano_songs": 0, "study_reward_day": -1},
		"court": {"best": 0, "made": 0, "games": 0},
		"air": {"paper_best": 0.0, "paper_throws": 0, "glider_best": 0.0, "glider_flights": 0},
		"buff": {"name": "", "until": 0.0},
		"pets": {"active": "", "adopted": [], "cat_affinity": 0, "dog_affinity": 0, "pets_count": 0, "treats": 0},
		"vehicles": {"boat_m": 0.0, "boat_trips": 0, "skate_m": 0.0, "skate_tricks": 0, "scooter_m": 0.0, "scooter_rides": 0},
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
	if parsed.get("indoor") is Dictionary:
		var ind: Dictionary = parsed["indoor"]
		data["indoor"] = {
			"meals": maxi(0, int(ind.get("meals", 0))),
			"study_min": maxi(0, int(ind.get("study_min", 0))),
			"study_count": maxi(0, int(ind.get("study_count", 0))),
			"piano_notes": maxi(0, int(ind.get("piano_notes", 0))),
			"piano_songs": maxi(0, int(ind.get("piano_songs", 0))),
			"study_reward_day": int(ind.get("study_reward_day", -1)),
		}
	if parsed.get("court") is Dictionary:
		var ct: Dictionary = parsed["court"]
		data["court"] = {
			"best": maxi(0, int(ct.get("best", 0))),
			"made": maxi(0, int(ct.get("made", 0))),
			"games": maxi(0, int(ct.get("games", 0))),
		}
	if parsed.get("air") is Dictionary:
		var ar: Dictionary = parsed["air"]
		data["air"] = {
			"paper_best": maxf(0.0, float(ar.get("paper_best", 0.0))),
			"paper_throws": maxi(0, int(ar.get("paper_throws", 0))),
			"glider_best": maxf(0.0, float(ar.get("glider_best", 0.0))),
			"glider_flights": maxi(0, int(ar.get("glider_flights", 0))),
		}
	if parsed.get("buff") is Dictionary:
		var bf: Dictionary = parsed["buff"]
		data["buff"] = {
			"name": String(bf.get("name", "")),
			"until": float(bf.get("until", 0.0)),
		}
	if parsed.get("pets") is Dictionary:
		var pt: Dictionary = parsed["pets"]
		var adopted: Array = []
		if pt.get("adopted") is Array:
			for raw_kind in pt["adopted"]:
				var k: String = String(raw_kind)
				if k in ["cat", "dog"] and not adopted.has(k):
					adopted.append(k)
		var act: String = String(pt.get("active", ""))
		if act != "" and act not in ["cat", "dog"]:
			act = ""
		if act != "" and not adopted.has(act):
			adopted.append(act)
		data["pets"] = {
			"active": act,
			"adopted": adopted,
			"cat_affinity": maxi(0, int(pt.get("cat_affinity", 0))),
			"dog_affinity": maxi(0, int(pt.get("dog_affinity", 0))),
			"pets_count": maxi(0, int(pt.get("pets_count", 0))),
			"treats": maxi(0, int(pt.get("treats", 0))),
		}
	if parsed.get("vehicles") is Dictionary:
		var vh: Dictionary = parsed["vehicles"]
		data["vehicles"] = {
			"boat_m": maxf(0.0, float(vh.get("boat_m", 0.0))),
			"boat_trips": maxi(0, int(vh.get("boat_trips", 0))),
			"skate_m": maxf(0.0, float(vh.get("skate_m", 0.0))),
			"skate_tricks": maxi(0, int(vh.get("skate_tricks", 0))),
			"scooter_m": maxf(0.0, float(vh.get("scooter_m", 0.0))),
			"scooter_rides": maxi(0, int(vh.get("scooter_rides", 0))),
		}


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


# --- Phase 2: Indoor buffs, study, piano, basketball & air sports ---

func set_meal_buff(dish_name: String, duration_sec := 120.0) -> void:
	var now: float = Time.get_unix_time_from_system()
	data["buff"] = {"name": dish_name, "until": now + duration_sec}
	save()


func buff_remaining() -> float:
	var bf: Dictionary = data.get("buff", {})
	var until: float = float(bf.get("until", 0.0))
	return maxf(0.0, until - Time.get_unix_time_from_system())


func buff_label() -> String:
	var bf: Dictionary = data.get("buff", {})
	return String(bf.get("name", ""))


func speed_multiplier() -> float:
	return 1.15 if buff_remaining() > 0.0 else 1.0


func record_meal(dish_name: String, duration_sec := 120.0) -> int:
	var ind: Dictionary = data["indoor"]
	var meals: int = int(ind.get("meals", 0)) + 1
	ind["meals"] = meals
	var now: float = Time.get_unix_time_from_system()
	data["buff"] = {"name": dish_name, "until": now + duration_sec}
	save()
	return meals


func record_study(minutes: int, campaign_day := -1) -> Dictionary:
	var ind: Dictionary = data["indoor"]
	ind["study_min"] = int(ind.get("study_min", 0)) + maxi(0, minutes)
	ind["study_count"] = int(ind.get("study_count", 0)) + 1
	var rewarded := false
	if campaign_day >= 0 and int(ind.get("study_reward_day", -1)) != campaign_day:
		ind["study_reward_day"] = campaign_day
		rewarded = true
	save()
	return {"total_min": int(ind["study_min"]), "count": int(ind["study_count"]), "rewarded": rewarded}


func record_piano_note() -> void:
	var ind: Dictionary = data["indoor"]
	ind["piano_notes"] = int(ind.get("piano_notes", 0)) + 1


func record_piano_song() -> void:
	var ind: Dictionary = data["indoor"]
	ind["piano_songs"] = int(ind.get("piano_songs", 0)) + 1
	save()


func record_hoops(score: int, made: int) -> Dictionary:
	var ct: Dictionary = data["court"]
	var prev_best: int = int(ct.get("best", 0))
	var is_pb: bool = score > prev_best
	ct["best"] = score if is_pb else prev_best
	ct["made"] = int(ct.get("made", 0)) + maxi(0, made)
	ct["games"] = int(ct.get("games", 0)) + 1
	save()
	return {"is_pb": is_pb, "best": int(ct["best"]), "games": int(ct["games"])}


func record_paper_flight(dist_m: float) -> Dictionary:
	var ar: Dictionary = data["air"]
	var prev_best: float = float(ar.get("paper_best", 0.0))
	var is_pb: bool = dist_m > prev_best
	ar["paper_best"] = dist_m if is_pb else prev_best
	ar["paper_throws"] = int(ar.get("paper_throws", 0)) + 1
	save()
	return {"is_pb": is_pb, "best": float(ar["paper_best"]), "throws": int(ar["paper_throws"])}


func record_glider_flight(dist_m: float) -> Dictionary:
	var ar: Dictionary = data["air"]
	var prev_best: float = float(ar.get("glider_best", 0.0))
	var is_pb: bool = dist_m > prev_best
	ar["glider_best"] = dist_m if is_pb else prev_best
	ar["glider_flights"] = int(ar.get("glider_flights", 0)) + 1
	save()
	return {"is_pb": is_pb, "best": float(ar["glider_best"]), "flights": int(ar["glider_flights"])}


# --- Phase 3: Campus companion pets & vehicles ---

func is_pet_adopted(kind: String) -> bool:
	var pt: Dictionary = data["pets"]
	var adopted: Array = pt.get("adopted", [])
	return adopted.has(kind)


func active_pet() -> String:
	var pt: Dictionary = data["pets"]
	return String(pt.get("active", ""))


func adopt_pet(kind: String) -> bool:
	if kind not in ["cat", "dog"]:
		return false
	var pt: Dictionary = data["pets"]
	var adopted: Array = pt.get("adopted", [])
	var is_new := false
	if not adopted.has(kind):
		adopted.append(kind)
		pt["adopted"] = adopted
		is_new = true
	pt["active"] = kind
	save()
	return is_new


func set_active_pet(kind: String) -> void:
	if kind != "" and kind not in ["cat", "dog"]:
		return
	var pt: Dictionary = data["pets"]
	if kind != "":
		var adopted: Array = pt.get("adopted", [])
		if not adopted.has(kind):
			adopted.append(kind)
			pt["adopted"] = adopted
	pt["active"] = kind
	save()


func pet_affinity(kind: String) -> int:
	var pt: Dictionary = data["pets"]
	return int(pt.get(kind + "_affinity", 0))


static func pet_level(affinity: int) -> int:
	return mini(5, 1 + maxi(0, affinity) / 25)


static func pet_title(affinity: int) -> String:
	if affinity >= 100:
		return "吉大挚友"
	if affinity >= 50:
		return "贴心跟班"
	if affinity >= 25:
		return "熟络伙伴"
	return "初次相识"


func record_pet_interaction(kind: String, treat := false) -> Dictionary:
	if kind not in ["cat", "dog"]:
		return {"affinity": 0, "level": 1, "title": "初次相识", "newly_adopted": false}
	var pt: Dictionary = data["pets"]
	var adopted: Array = pt.get("adopted", [])
	var newly_adopted := false
	if not adopted.has(kind):
		adopted.append(kind)
		pt["adopted"] = adopted
		newly_adopted = true
	var key_name: String = kind + "_affinity"
	var gain: int = 15 if treat else 10
	var next_aff: int = int(pt.get(key_name, 0)) + gain
	pt[key_name] = next_aff
	if treat:
		pt["treats"] = int(pt.get("treats", 0)) + 1
	else:
		pt["pets_count"] = int(pt.get("pets_count", 0)) + 1
	if newly_adopted:
		pt["active"] = kind
	save()
	return {
		"affinity": next_aff,
		"level": pet_level(next_aff),
		"title": pet_title(next_aff),
		"newly_adopted": newly_adopted,
	}


func record_boat_trip(dist_m: float) -> void:
	var vh: Dictionary = data["vehicles"]
	vh["boat_m"] = float(vh.get("boat_m", 0.0)) + maxf(0.0, dist_m)
	vh["boat_trips"] = int(vh.get("boat_trips", 0)) + 1
	save()


func record_skate_session(dist_m: float, tricks: int) -> void:
	var vh: Dictionary = data["vehicles"]
	vh["skate_m"] = float(vh.get("skate_m", 0.0)) + maxf(0.0, dist_m)
	vh["skate_tricks"] = int(vh.get("skate_tricks", 0)) + maxi(0, tricks)
	save()


func record_scooter_ride(dist_m: float) -> void:
	var vh: Dictionary = data["vehicles"]
	vh["scooter_m"] = float(vh.get("scooter_m", 0.0)) + maxf(0.0, dist_m)
	vh["scooter_rides"] = int(vh.get("scooter_rides", 0)) + 1
	save()
