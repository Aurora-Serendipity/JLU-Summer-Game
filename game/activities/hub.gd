extends Control
## Unified Phase 1 Activities Hub (K key): Racing, Fish Compendium & Swans,
## Cinematic Auto-Tour & Archival Photo Comparison.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const SCRIPT := preload("res://ui/yellowtail.ttf")
const Mail := preload("res://ui/folio/letters.gd")
const Races := preload("res://activities/races.gd")
const Tour := preload("res://activities/tour.gd")
const Lake := preload("res://activities/lake_life.gd")
const Court := preload("res://activities/court_game.gd")
const Air := preload("res://activities/air_sports.gd")
const Pets := preload("res://activities/pets.gd")
const Vehicles := preload("res://activities/vehicles.gd")
const Doors := preload("res://interiors/doors.gd")

const PAPER := Color("fffaf0")
const GOLD := Color("ffcc73")
const MINT := Color("71e5cf")
const INK := Color("0f1d22")
const DIM := Color("9bb0b2")
const GLASS := Color(0.032, 0.068, 0.088, 0.94)
const CARD := Color(0.065, 0.125, 0.155, 0.92)
const CARD_HOT := Color(0.11, 0.21, 0.24, 0.96)
const FRAME := Vector2(1920, 1080)
const TABS := ["竞速挑战", "鱼类图鉴", "球场与滑翔", "萌宠与载具", "巡礼与旧照"]

var game
var manager
var tab := 0
var focus_idx := 0
var hover_id := ""
var _hits: Dictionary = {}
var _sb := StyleBoxFlat.new()
var _prev_mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()


func _ratio() -> float:
	return minf(size.x / FRAME.x, size.y / FRAME.y)


func _origin() -> Vector2:
	return (size - FRAME * _ratio()) * 0.5


func open(initial_tab := -1) -> void:
	if visible:
		return
	if game.flight.active:
		game.flight.hover()
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if initial_tab >= 0:
		tab = posmod(initial_tab, TABS.size())
	focus_idx = 0
	hover_id = ""
	show()
	queue_redraw()


func close(restore_mouse := true) -> void:
	if not visible:
		return
	hide()
	_hits.clear()
	hover_id = ""
	if restore_mouse and not game.headless_test and game.get_window().has_focus():
		Input.mouse_mode = _prev_mouse


func _item_count() -> int:
	if tab == 0:
		return Races.COURSES.size()
	if tab == 1:
		return Lake.SPOTS.size()
	if tab == 2:
		return Court.COURTS.size() + 1 + Air.GLIDER_SITES.size()
	if tab == 3:
		return Pets.PET_ORDER.size() + 1 + Vehicles.DOCKS.size() + 1
	return Tour.STOPS.size() + Mail.LETTERS.size()


func _activate(action: String) -> void:
	if action == "close":
		close()
		return
	if action.begins_with("tab_"):
		tab = int(action.substr(4))
		focus_idx = 0
		queue_redraw()
		return
	if action.begins_with("race_"):
		var id: String = action.substr(5)
		close(false)
		manager.races.start_course(id, true)
		return
	if action.begins_with("pier_"):
		var idx: int = int(action.substr(5))
		var spot: Dictionary = Lake.SPOTS[idx]
		close(false)
		if game.session:
			game.session.d.target = spot["stand"]
			game.session.d.destination = String(spot["name"])
			game.session.changed()
			game.inform("已在地图标路  ·  %s" % String(spot["name"]))
		else:
			var stand: Vector2 = spot["stand"]
			var water: Vector2 = spot["water"]
			var yaw: float = atan2(-(water.x - stand.x), -(stand.y - water.y))
			game.travel_to(stand, yaw)
			game.inform("已到达  ·  %s（按 E 开始垂钓）" % String(spot["name"]))
		if not game.headless_test and game.get_window().has_focus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if action.begins_with("tour_"):
		var start_idx: int = int(action.substr(5))
		close(false)
		manager.tour.start(start_idx)
		return
	if action.begins_with("court_"):
		var c_idx: int = int(action.substr(6))
		var ct: Dictionary = Court.COURTS[c_idx]
		close(false)
		if not game.session:
			var s2: Vector2 = ct["stand"]
			var h2: Vector2 = ct["hoop"]
			game.travel_to(s2, atan2(-(h2.x - s2.x), -(s2.y - h2.y)))
		manager.court_game.start_game(c_idx)
		return
	if action == "paper_plane":
		close(false)
		if not game.headless_test and game.get_window().has_focus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		manager.air_sports.throw_paper_plane()
		return
	if action.begins_with("glider_"):
		var g_idx: int = int(action.substr(7))
		close(false)
		manager.air_sports.start_glider(g_idx)
		return
	if action.begins_with("pet_toggle_"):
		var pk: String = action.substr(11)
		var cur_act: String = manager.store.active_pet()
		manager.pets.summon_pet("" if cur_act == pk else pk)
		queue_redraw()
		return
	if action.begins_with("pet_treat_"):
		var pk: String = action.substr(10)
		if manager.store.active_pet() != pk:
			manager.pets.summon_pet(pk)
		manager.pets.interact_pet(pk, true)
		queue_redraw()
		return
	if action == "vehicle_scooter":
		close(false)
		if not game.headless_test and game.get_window().has_focus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		manager.vehicles.toggle_scooter()
		return
	if action.begins_with("vehicle_boat_"):
		var b_idx: int = int(action.substr(13))
		close(false)
		if not game.headless_test and game.get_window().has_focus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		manager.vehicles.start_boat(b_idx)
		return
	if action == "vehicle_skate":
		close(false)
		if not game.headless_test and game.get_window().has_focus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		manager.vehicles.start_skating(0, true)
		return
	if action.begins_with("door_"):
		var title: String = action.substr(5)
		close(false)
		var site: Array = Doors.SITES[title]
		if game.session:
			game.session.d.target = Doors.threshold(site)
			game.session.d.destination = title
			game.session.changed()
			game.inform("已在地图标路  ·  " + title)
		else:
			game.travel_to(Doors.threshold(site), deg_to_rad(float(site[4])))
			game.inform("已到达%s门前（按 E 进入）" % title)
		if not game.headless_test and game.get_window().has_focus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if action.begins_with("cmp_"):
		var letter_idx: int = int(action.substr(4))
		close(false)
		game.photo.open_compare(letter_idx, true)
		return


func handle_input(e: InputEvent) -> bool:
	if not visible:
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if k == KEY_ESCAPE or k == KEY_K:
			close()
			return true
		if k == KEY_TAB:
			tab = posmod(tab + (-1 if e.shift_pressed else 1), TABS.size())
			focus_idx = 0
			queue_redraw()
			return true
		if k == KEY_UP or k == KEY_DOWN:
			var n: int = _item_count()
			if n > 0:
				focus_idx = posmod(focus_idx + (1 if k == KEY_DOWN else -1), n)
				queue_redraw()
			return true
		if k == KEY_ENTER or k == KEY_KP_ENTER:
			if tab == 0:
				_activate("race_" + String(Races.COURSES[focus_idx]["id"]))
			elif tab == 1:
				_activate("pier_%d" % focus_idx)
			elif tab == 2:
				if focus_idx < Court.COURTS.size():
					_activate("court_%d" % focus_idx)
				elif focus_idx == Court.COURTS.size():
					_activate("paper_plane")
				else:
					_activate("glider_%d" % (focus_idx - Court.COURTS.size() - 1))
			elif tab == 3:
				if focus_idx < Pets.PET_ORDER.size():
					_activate("pet_toggle_" + String(Pets.PET_ORDER[focus_idx]))
				elif focus_idx == Pets.PET_ORDER.size():
					_activate("vehicle_scooter")
				elif focus_idx < Pets.PET_ORDER.size() + 1 + Vehicles.DOCKS.size():
					_activate("vehicle_boat_%d" % (focus_idx - Pets.PET_ORDER.size() - 1))
				else:
					_activate("vehicle_skate")
			else:
				if focus_idx < Tour.STOPS.size():
					_activate("tour_%d" % focus_idx)
				else:
					_activate("cmp_%d" % (focus_idx - Tour.STOPS.size()))
			return true
		return true
	if e is InputEventMouse:
		var local: Vector2 = (e.position - _origin()) / _ratio()
		hover_id = ""
		for id in _hits:
			if (_hits[id] as Rect2).has_point(local):
				hover_id = id
				break
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and hover_id != "":
			_activate(hover_id)
		queue_redraw()
		return true
	return false


func _box(r: Rect2, fill: Color, border := Color.TRANSPARENT, radius := 12) -> void:
	_sb.bg_color = fill
	_sb.set_corner_radius_all(radius)
	_sb.border_color = border
	_sb.set_border_width_all(2 if border.a > 0.01 else 0)
	draw_style_box(_sb, r)


func _txt(pos: Vector2, text: String, px: int, col: Color, font: Font = CN, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(font, pos, text, align, width, px, col)


func _draw() -> void:
	if not visible:
		return
	_hits.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.05, 0.065, 0.78))
	draw_set_transform(_origin(), 0.0, Vector2.ONE * _ratio())

	var shell := Rect2(120, 76, 1680, 928)
	_box(shell, GLASS, Color(MINT, 0.25), 22)

	# Header
	_txt(Vector2(168, 152), "JLU", 50, GOLD, NUM)
	_txt(Vector2(246, 152), "Activities", 48, PAPER, SCRIPT)
	_txt(Vector2(464, 148), "校园活动中心", 26, PAPER)

	for i in TABS.size():
		var tr := Rect2(656 + i * 184, 106, 174, 56)
		var id := "tab_%d" % i
		_hits[id] = tr
		var active := tab == i
		var hot := hover_id == id
		_box(tr, GOLD if active else (CARD_HOT if hot else CARD), Color.TRANSPARENT, 12)
		_txt(Vector2(tr.position.x, tr.position.y + 37), TABS[i], 21, INK if active else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)

	var close_r := Rect2(1590, 106, 156, 56)
	_hits["close"] = close_r
	_box(close_r, CARD_HOT if hover_id == "close" else CARD, Color(PAPER, 0.22), 12)
	_txt(Vector2(close_r.position.x, close_r.position.y + 37), "K / Esc  关闭", 20, PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, close_r.size.x)

	draw_line(Vector2(170, 186), Vector2(1750, 186), Color(PAPER, 0.14), 1.5)

	match tab:
		0: _draw_races()
		1: _draw_fish_and_swans()
		2: _draw_sports_and_campus()
		3: _draw_pets_and_vehicles()
		4: _draw_tour_and_compare()

	draw_line(Vector2(170, 928), Vector2(1750, 928), Color(PAPER, 0.12), 1.0)
	_txt(Vector2(176, 968), "Tab 切换分页    ·    ↑ ↓ 选择    ·    Enter 启动    ·    X 滑板车    ·    竞速中 R 重跑", 19, DIM)
	var act_pet: String = manager.store.active_pet()
	var pet_lbl := "无" if act_pet == "" else String(Pets.PET_SPECS[act_pet]["name"])
	var summary := "奖牌 %d/%d  ·  图鉴 %d/%d  ·  天鹅 %d 次  ·  同行萌宠：%s" % [
		manager.store.total_medals(), Races.COURSES.size(),
		manager.store.fish_species_count(), Lake.SPECIES.size(),
		manager.store.swan_fed(), pet_lbl
	]
	_txt(Vector2(1744, 968), summary, 19, MINT, CN, HORIZONTAL_ALIGNMENT_RIGHT, 860.0)


func _draw_races() -> void:
	for i in Races.COURSES.size():
		var c: Dictionary = Races.COURSES[i]
		var id: String = String(c["id"])
		var rec: Dictionary = manager.store.race_record(id)
		var medal: int = int(rec.get("medal", 0))
		var row := Rect2(172, 224 + i * 168, 1576, 146)
		var act_id := "race_" + id
		_hits[act_id] = row
		var hot := hover_id == act_id or focus_idx == i
		_box(row, CARD_HOT if hot else CARD, GOLD if hot else Color(MINT, 0.18), 16)

		var badge_r := Rect2(row.position.x + 28, row.position.y + 30, 92, 40)
		_box(badge_r, MINT if String(c["mode"]) == "drone" else GOLD, Color.TRANSPARENT, 8)
		_txt(Vector2(badge_r.position.x, badge_r.position.y + 28), String(c["mode_label"]), 21, INK, CN, HORIZONTAL_ALIGNMENT_CENTER, badge_r.size.x)

		_txt(Vector2(row.position.x + 142, row.position.y + 58), String(c["title"]), 31, PAPER)
		_txt(Vector2(row.position.x + 142, row.position.y + 100), String(c["desc"]), 20, DIM)

		var medals: Array = c["medals"]
		var targets := "金 %s   /   银 %s   /   铜 %s" % [
			Races.format_time(float(medals[0])),
			Races.format_time(float(medals[1])),
			Races.format_time(float(medals[2])),
		]
		_txt(Vector2(row.end.x - 620, row.position.y + 56), targets, 19, DIM)
		var pb_str := "个人最佳  %s  ·  %s" % [Races.format_time(float(rec["best"])), Races.medal_name(medal)] if rec.has("best") else "尚无纪录"
		_txt(Vector2(row.end.x - 620, row.position.y + 98), pb_str, 22, Races.medal_color(medal))

		var btn := Rect2(row.end.x - 216, row.position.y + 44, 182, 58)
		_box(btn, GOLD if hot else Color(MINT, 0.22), Color.TRANSPARENT, 12)
		_txt(Vector2(btn.position.x, btn.position.y + 38), "开始挑战", 23, INK if hot else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, btn.size.x)


func _draw_fish_and_swans() -> void:
	var header_text := "已收集图鉴  %d / %d      ·      清湖天鹅投喂  %d 次      ·      称号：%s" % [
		manager.store.fish_species_count(), Lake.SPECIES.size(),
		manager.store.swan_fed(), manager.store.swan_title()
	]
	_txt(Vector2(174, 228), header_text, 24, GOLD)
	_txt(Vector2(1744, 228), "靠近湖边天鹅按 F 投喂面包屑", 20, MINT, CN, HORIZONTAL_ALIGNMENT_RIGHT, 520.0)

	# 2x5 species grid
	var gap_x := 22.0
	var gap_y := 20.0
	var cw := (1576.0 - gap_x * 4.0) / 5.0
	var ch := 215.0
	for i in Lake.SPECIES.size():
		var sp: Dictionary = Lake.SPECIES[i]
		var rec: Dictionary = manager.store.fish_record(String(sp["id"]))
		var unlocked := not rec.is_empty()
		var col: int = i % 5
		var row_i: int = i / 5
		var r := Rect2(172 + col * (cw + gap_x), 262 + row_i * (ch + gap_y), cw, ch)
		var rcol: Color = Lake.rarity_color(int(sp["rarity"]))
		_box(r, CARD if unlocked else Color(0.04, 0.08, 0.10, 0.85), Color(rcol, 0.55 if unlocked else 0.18), 14)

		var badge_col := rcol if unlocked else Color("415559")
		_box(Rect2(r.position.x + 18, r.position.y + 18, 66, 28), badge_col, Color.TRANSPARENT, 6)
		_txt(Vector2(r.position.x + 18, r.position.y + 39), Lake.rarity_name(int(sp["rarity"])), 16, INK if unlocked else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, 66.0)

		if unlocked:
			_txt(Vector2(r.position.x + 18, r.position.y + 88), String(sp["name"]), 24, PAPER)
			_txt(Vector2(r.position.x + 18, r.position.y + 124), "最大 %.1f cm  ·  %d 次" % [float(rec["max_cm"]), int(rec["count"])], 18, GOLD)
			_txt(Vector2(r.position.x + 18, r.position.y + 162), String(sp["desc"]), 16, DIM, CN, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 36.0)
		else:
			_txt(Vector2(r.position.x + 18, r.position.y + 92), "未收录  ·  ???", 23, DIM)
			_txt(Vector2(r.position.x + 18, r.position.y + 138), String(sp["hint"]), 18, Color("768d91"))

	# Quick-go fishing piers bar
	_txt(Vector2(174, 766), "前往垂钓栈桥（到达后按 E 开竿）", 23, PAPER)
	var pw := (1576.0 - 24.0 * 3.0) / 4.0
	for i in Lake.SPOTS.size():
		var spot: Dictionary = Lake.SPOTS[i]
		var pr := Rect2(172 + i * (pw + 24.0), 792, pw, 98)
		var pid := "pier_%d" % i
		_hits[pid] = pr
		var hot := hover_id == pid or focus_idx == i
		_box(pr, CARD_HOT if hot else CARD, MINT if hot else Color(MINT, 0.28), 14)
		_txt(Vector2(pr.position.x + 22, pr.position.y + 42), String(spot["name"]), 24, PAPER)
		_txt(Vector2(pr.position.x + 22, pr.position.y + 74), "地图标路" if game.session else "直接前往", 18, MINT)


func _draw_sports_and_campus() -> void:
	var ct_data: Dictionary = manager.store.data["court"]
	var air_data: Dictionary = manager.store.data["air"]
	var ind_data: Dictionary = manager.store.data["indoor"]

	# Left column: Basketball Shootout + Paper Plane & Hang-Glider
	_txt(Vector2(174, 232), "篮球场定点投篮  ·  最佳 %d 分（累计 %d 球）" % [int(ct_data.get("best", 0)), int(ct_data.get("made", 0))], 23, GOLD)
	for i in Court.COURTS.size():
		var c: Dictionary = Court.COURTS[i]
		var r := Rect2(172 + i * 388, 256, 368, 106)
		var cid := "court_%d" % i
		_hits[cid] = r
		var hot := hover_id == cid or focus_idx == i
		_box(r, CARD_HOT if hot else CARD, GOLD if hot else Color(GOLD, 0.25), 14)
		_txt(Vector2(r.position.x + 22, r.position.y + 44), String(c["name"]), 24, PAPER)
		_txt(Vector2(r.position.x + 22, r.position.y + 80), "60 秒三分/罚球挑战", 18, GOLD)

	_txt(Vector2(174, 412), "空中运动  ·  纸飞机最佳 %.1f m  ·  滑翔翼最佳 %.0f m" % [float(air_data.get("paper_best", 0.0)), float(air_data.get("glider_best", 0.0))], 23, MINT)
	var paper_r := Rect2(172, 436, 756, 92)
	_hits["paper_plane"] = paper_r
	var ph := hover_id == "paper_plane" or focus_idx == Court.COURTS.size()
	_box(paper_r, CARD_HOT if ph else CARD, MINT if ph else Color(MINT, 0.28), 14)
	_txt(Vector2(paper_r.position.x + 24, paper_r.position.y + 40), "掷出一架纸飞机  （快捷键 G）", 24, PAPER)
	_txt(Vector2(paper_r.position.x + 24, paper_r.position.y + 72), "已投掷 %d 次  ·  飞行时按 Tab 切换跟飞镜头" % int(air_data.get("paper_throws", 0)), 18, DIM)

	for i in Air.GLIDER_SITES.size():
		var gs: Dictionary = Air.GLIDER_SITES[i]
		var gr := Rect2(172, 550 + i * 116, 756, 98)
		var gid := "glider_%d" % i
		_hits[gid] = gr
		var gh := hover_id == gid or focus_idx == Court.COURTS.size() + 1 + i
		_box(gr, CARD_HOT if gh else CARD, GOLD if gh else Color(PAPER, 0.16), 14)
		_txt(Vector2(gr.position.x + 24, gr.position.y + 42), String(gs["name"]), 24, PAPER)
		_txt(Vector2(gr.position.x + 24, gr.position.y + 74), "起飞高度 %d m  ·  快捷键 Z" % int(gs["agl"]), 18, GOLD)
		var btn := Rect2(gr.end.x - 166, gr.position.y + 24, 142, 50)
		_box(btn, GOLD if gh else Color(GOLD, 0.22), Color.TRANSPARENT, 10)
		_txt(Vector2(btn.position.x, btn.position.y + 33), "起飞滑翔", 20, INK if gh else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, btn.size.x)

	# Right column: Indoor Micro-interactions stats & quick travel
	_txt(Vector2(990, 232), "校园室内微互动记录", 24, PAPER)
	var stat_r := Rect2(990, 256, 758, 224)
	_box(stat_r, CARD, Color(MINT, 0.22), 16)
	var buff_rem: float = manager.store.buff_remaining()
	var buff_str := "当前增益：饱腹加速 +15%%（%02d:%02d）" % [int(buff_rem) / 60, int(buff_rem) % 60] if buff_rem > 0.0 else "当前增益：无（进食堂用餐可触发 +15% 移速）"
	_txt(Vector2(1022, 310), "食堂用餐  %d 次" % int(ind_data.get("meals", 0)), 24, GOLD)
	_txt(Vector2(1022, 350), buff_str, 19, MINT if buff_rem > 0.0 else DIM)
	_txt(Vector2(1022, 400), "图书馆自习  %d 分钟（%d 次）" % [int(ind_data.get("study_min", 0)), int(ind_data.get("study_count", 0))], 24, PAPER)
	_txt(Vector2(1022, 444), "校园钢琴  弹奏 %d 音  ·  完成 %d 首曲目" % [int(ind_data.get("piano_notes", 0)), int(ind_data.get("piano_songs", 0))], 22, GOLD)

	_txt(Vector2(990, 526), "快速前往室内互动点（进门后按 E 互动）", 23, PAPER)
	var indoor_links: Array = [
		["湖畔餐厅", "干饭回满体力 + 2 分钟饱腹加速"],
		["鼎新图书馆", "校园钢琴（可跟弹） · 开放学习桌自习"],
		["中心图书馆", "求真书苑钢琴 · 沉浸刷题自习"],
		["敬信楼", "阶梯教室钢琴自由演奏"],
	]
	for i in indoor_links.size():
		var item: Array = indoor_links[i]
		var title: String = String(item[0])
		var ir := Rect2(990, 550 + i * 88, 758, 74)
		var iid := "door_" + title
		_hits[iid] = ir
		var ih := hover_id == iid
		_box(ir, CARD_HOT if ih else CARD, MINT if ih else Color(PAPER, 0.14), 12)
		_txt(Vector2(ir.position.x + 22, ir.position.y + 34), title, 22, PAPER)
		_txt(Vector2(ir.position.x + 22, ir.position.y + 60), String(item[1]), 16, DIM)
		_txt(Vector2(ir.end.x - 140, ir.position.y + 44), "标路" if game.session else "前往门前", 18, MINT, CN, HORIZONTAL_ALIGNMENT_RIGHT, 118.0)


func _draw_pets_and_vehicles() -> void:
	var pt_data: Dictionary = manager.store.data["pets"]
	var vh_data: Dictionary = manager.store.data["vehicles"]
	var active_kind: String = manager.store.active_pet()

	# Left column: Campus Companion Pets
	_txt(Vector2(174, 232), "校园萌宠伙伴  ·  抚摸 %d 次  ·  零食 %d 次" % [int(pt_data.get("pets_count", 0)), int(pt_data.get("treats", 0))], 24, GOLD)
	for i in Pets.PET_ORDER.size():
		var kind: String = String(Pets.PET_ORDER[i])
		var spec: Dictionary = Pets.PET_SPECS[kind]
		var adopted: bool = manager.store.is_pet_adopted(kind)
		var is_act: bool = (active_kind == kind)
		var aff: int = manager.store.pet_affinity(kind)
		var lv: int = manager.store.pet_level(aff)
		var title: String = manager.store.pet_title(aff)
		var card := Rect2(172, 260 + i * 246, 756, 224)
		var hot_card := focus_idx == i
		_box(card, CARD_HOT if hot_card else CARD, GOLD if is_act else Color(MINT, 0.22), 16)

		var badge_r := Rect2(card.position.x + 26, card.position.y + 24, 118, 36)
		_box(badge_r, MINT if is_act else (GOLD if adopted else Color("415559")), Color.TRANSPARENT, 8)
		var badge_txt := "同行中" if is_act else ("已领养" if adopted else "待领养")
		_txt(Vector2(badge_r.position.x, badge_r.position.y + 25), badge_txt, 19, INK if (is_act or adopted) else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, badge_r.size.x)

		_txt(Vector2(card.position.x + 162, card.position.y + 52), "%s  ·  %s" % [String(spec["name"]), String(spec["species"])], 28, PAPER)
		_txt(Vector2(card.position.x + 28, card.position.y + 98), String(spec["desc"]), 19, DIM, CN, HORIZONTAL_ALIGNMENT_LEFT, card.size.x - 56.0)
		_txt(Vector2(card.position.x + 28, card.position.y + 136), "亲密度  %d   ·   Lv.%d  %s" % [aff, lv, title], 21, GOLD)

		var t_id := "pet_toggle_" + kind
		var tr_btn := Rect2(card.position.x + 28, card.end.y - 68, 220, 48)
		_hits[t_id] = tr_btn
		var th := hover_id == t_id or hot_card
		_box(tr_btn, GOLD if th else Color(MINT, 0.24), Color.TRANSPARENT, 10)
		_txt(Vector2(tr_btn.position.x, tr_btn.position.y + 32), "送回休息" if is_act else ("召唤同行" if adopted else "领养并召唤"), 20, INK if th else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, tr_btn.size.x)

		var f_id := "pet_treat_" + kind
		var fr_btn := Rect2(card.position.x + 266, card.end.y - 68, 210, 48)
		_hits[f_id] = fr_btn
		var fh := hover_id == f_id
		_box(fr_btn, MINT if fh else Color(GOLD, 0.22), Color.TRANSPARENT, 10)
		_txt(Vector2(fr_btn.position.x, fr_btn.position.y + 32), "喂零食 (+15 亲密)", 19, INK if fh else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, fr_btn.size.x)

	var tip_r := Rect2(172, 756, 756, 134)
	_box(tip_r, Color(0.045, 0.095, 0.12, 0.85), Color(MINT, 0.16), 14)
	_txt(Vector2(tip_r.position.x + 26, tip_r.position.y + 42), "小伙伴互动小贴士", 22, MINT)
	_txt(Vector2(tip_r.position.x + 26, tip_r.position.y + 78), "·  靠近按 E 抚摸，按 F 喂零食；雨天会自动贴近躲雨", 18, PAPER)
	_txt(Vector2(tip_r.position.x + 26, tip_r.position.y + 110), "·  在清湖划船或滑冰时，小伙伴会乖乖守在码头岸边等你", 18, DIM)

	# Right column: Campus Vehicles (Scooter, Rowing Boat, Ice Skating)
	_txt(Vector2(990, 232), "校园载具与湖畔活动  ·  滑板 %.0f m · 划船 %.0f m · 冰场 %.0f m" % [
		float(vh_data.get("scooter_m", 0.0)),
		float(vh_data.get("boat_m", 0.0)),
		float(vh_data.get("skate_m", 0.0)),
	], 21, MINT)

	var sc_idx: int = Pets.PET_ORDER.size()
	var sc_r := Rect2(990, 260, 758, 128)
	_hits["vehicle_scooter"] = sc_r
	var sc_hot := hover_id == "vehicle_scooter" or focus_idx == sc_idx
	_box(sc_r, CARD_HOT if sc_hot else CARD, GOLD if sc_hot else Color(GOLD, 0.28), 16)
	_txt(Vector2(sc_r.position.x + 26, sc_r.position.y + 46), "校园电动滑板车  （快捷键 X）", 26, PAPER)
	_txt(Vector2(sc_r.position.x + 26, sc_r.position.y + 84), "随时展开，最高约 45 km/h · 累计骑行 %.0f m（%d 次）" % [float(vh_data.get("scooter_m", 0.0)), int(vh_data.get("scooter_rides", 0))], 18, DIM)
	_txt(Vector2(sc_r.position.x + 26, sc_r.position.y + 110), "松开油门或步行时自动充电 · 当前电量 %d%%" % roundi(manager.vehicles.scooter_battery), 17, MINT)
	var sc_btn := Rect2(sc_r.end.x - 170, sc_r.position.y + 38, 144, 52)
	_box(sc_btn, GOLD if sc_hot else Color(GOLD, 0.24), Color.TRANSPARENT, 12)
	_txt(Vector2(sc_btn.position.x, sc_btn.position.y + 34), "展开 / 收起", 20, INK if sc_hot else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, sc_btn.size.x)

	_txt(Vector2(990, 428), "湖畔木船划行  （W/S 划桨 · A/D 转向 · E/Esc 上岸）", 21, PAPER)
	for i in Vehicles.DOCKS.size():
		var d: Dictionary = Vehicles.DOCKS[i]
		var b_id := "vehicle_boat_%d" % i
		var br := Rect2(990, 452 + i * 98, 758, 84)
		_hits[b_id] = br
		var b_hot := hover_id == b_id or focus_idx == sc_idx + 1 + i
		_box(br, CARD_HOT if b_hot else CARD, MINT if b_hot else Color(MINT, 0.18), 14)
		_txt(Vector2(br.position.x + 24, br.position.y + 38), String(d["name"]), 23, PAPER)
		_txt(Vector2(br.position.x + 24, br.position.y + 66), "从岸边码头下水划船  ·  累计划行 %d 次" % int(vh_data.get("boat_trips", 0)), 17, DIM)
		var bbtn := Rect2(br.end.x - 156, br.position.y + 18, 132, 48)
		_box(bbtn, MINT if b_hot else Color(MINT, 0.22), Color.TRANSPARENT, 10)
		_txt(Vector2(bbtn.position.x, bbtn.position.y + 32), "下水划船", 19, INK if b_hot else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, bbtn.size.x)

	var sk_idx: int = sc_idx + 1 + Vehicles.DOCKS.size()
	var sk_r := Rect2(990, 760, 758, 130)
	_hits["vehicle_skate"] = sk_r
	var sk_hot := hover_id == "vehicle_skate" or focus_idx == sk_idx
	_box(sk_r, CARD_HOT if sk_hot else CARD, Color("bde6ff") if sk_hot else Color("bde6ff", 0.3), 16)
	_txt(Vector2(sk_r.position.x + 26, sk_r.position.y + 46), "冬日清湖冰面溜冰  （季节预览）", 26, PAPER)
	_txt(Vector2(sk_r.position.x + 26, sk_r.position.y + 82), "低摩擦压刃滑行 · 按 空格 施展花样旋转！", 18, Color("bde6ff"))
	_txt(Vector2(sk_r.position.x + 26, sk_r.position.y + 110), "累计冰面滑行 %.0f m  ·  花样旋转 %d 次" % [float(vh_data.get("skate_m", 0.0)), int(vh_data.get("skate_tricks", 0))], 17, DIM)
	var sk_btn := Rect2(sk_r.end.x - 170, sk_r.position.y + 39, 144, 52)
	_box(sk_btn, Color("bde6ff") if sk_hot else Color("bde6ff", 0.25), Color.TRANSPARENT, 12)
	_txt(Vector2(sk_btn.position.x, sk_btn.position.y + 34), "上冰畅滑", 20, INK if sk_hot else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, sk_btn.size.x)


func _draw_tour_and_compare() -> void:
	# Left column: Cinematic Auto-Tour
	_txt(Vector2(174, 232), "校园电影级自动巡礼  （按 T 随时启停）", 25, GOLD)
	var main_btn := Rect2(172, 256, 756, 68)
	_hits["tour_0"] = main_btn
	var main_hot := hover_id == "tour_0" or focus_idx == 0
	_box(main_btn, GOLD if main_hot else Color(GOLD, 0.82), Color.TRANSPARENT, 14)
	_txt(Vector2(main_btn.position.x, main_btn.position.y + 44), "从西北门开始全校巡礼", 25, INK, CN, HORIZONTAL_ALIGNMENT_CENTER, main_btn.size.x)

	for i in Tour.STOPS.size():
		var stop: Dictionary = Tour.STOPS[i]
		var sr := Rect2(172, 344 + i * 68, 756, 56)
		var tid := "tour_%d" % i
		_hits[tid] = sr
		var hot := hover_id == tid or focus_idx == i
		_box(sr, CARD_HOT if hot else CARD, MINT if hot else Color(PAPER, 0.12), 10)
		_txt(Vector2(sr.position.x + 22, sr.position.y + 37), "%02d" % (i + 1), 21, GOLD, NUM)
		_txt(Vector2(sr.position.x + 68, sr.position.y + 37), String(stop["title"]), 22, PAPER)
		_txt(Vector2(sr.end.x - 160, sr.position.y + 36), "从这里观看", 17, MINT, CN, HORIZONTAL_ALIGNMENT_RIGHT, 136.0)

	# Right column: Old-photo real-time split comparison
	_txt(Vector2(990, 232), "老照片实景卷帘对比  （摄影模式按 C 切换）", 25, MINT)
	for i in Mail.LETTERS.size():
		var d: Array = Mail.LETTERS[i]
		var cr := Rect2(990, 256 + i * 158, 758, 140)
		var cid := "cmp_%d" % i
		_hits[cid] = cr
		var hot := hover_id == cid or focus_idx == Tour.STOPS.size() + i
		_box(cr, CARD_HOT if hot else CARD, MINT if hot else Color(PAPER, 0.16), 14)

		var tex: Texture2D = game.folio.negative(i)
		if tex:
			draw_texture_rect(tex, Rect2(cr.position.x + 16, cr.position.y + 16, 192, 108), false)

		_txt(Vector2(cr.position.x + 230, cr.position.y + 49), String(d[0]), 27, PAPER)
		_txt(Vector2(cr.position.x + 230, cr.position.y + 84), Mail.when(i), 18, DIM)
		_txt(Vector2(cr.position.x + 230, cr.position.y + 114), "拖动中线实时对比旧照与当前 3D 校园", 17, MINT)

		var btn := Rect2(cr.end.x - 178, cr.position.y + 44, 154, 52)
		_box(btn, MINT if hot else Color(MINT, 0.22), Color.TRANSPARENT, 10)
		_txt(Vector2(btn.position.x, btn.position.y + 34), "打开对比", 20, INK if hot else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, btn.size.x)
