extends Node3D
## Indoor campus micro-interactions: Canteen meals (+15% speed buff),
## Library sit-and-study (advances clock & restores stamina), and Playable Piano.
## All 3D props are strictly visual (zero physics colliders).

const Store := preload("res://activities/store.gd")
const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const PAPER := Color("fffaf0")
const GOLD := Color("ffcc73")
const MINT := Color("71e5cf")
const INK := Color("0f1d22")
const DIM := Color("a2b7b9")
const GLASS := Color(0.032, 0.068, 0.088, 0.94)
const CARD := Color(0.07, 0.135, 0.165, 0.92)
const CARD_HOT := Color(0.12, 0.22, 0.25, 0.96)

const STATIONS := {
	"hupan": [
		{"kind": "canteen", "label": "食堂点餐", "title": "湖畔餐厅 · C 区取餐台", "pos": Vector3(-2.95, 0.0, 1.5), "radius": 3.8},
	],
	"shenzi": [
		{"kind": "canteen", "label": "食堂点餐", "title": "莘子园餐厅 · 二层档口", "pos": Vector3(-4.55, 0.0, 1.0), "radius": 3.8},
	],
	"dingxin": [
		{"kind": "piano", "label": "校园钢琴", "title": "鼎新楼 · 校园钢琴", "pos": Vector3(3.8, 0.0, 2.2), "yaw": 0.0, "radius": 2.8},
		{"kind": "study", "label": "坐下自习", "title": "鼎新楼 · 开放学习桌", "pos": Vector3(10.0, 0.0, -2.0), "radius": 3.2},
	],
	"central": [
		{"kind": "piano", "label": "校园钢琴", "title": "求真书苑 · 校园钢琴", "pos": Vector3(2.1, 0.0, 6.2), "yaw": -PI * 0.5, "radius": 2.8},
		{"kind": "study", "label": "坐下自习", "title": "求真书苑 · 自习席", "pos": Vector3(-1.1, 0.0, 0.5), "radius": 3.2},
	],
	"law": [
		{"kind": "study", "label": "坐下自习", "title": "法学阅览 · 自习席", "pos": Vector3(-2.0, 0.0, 0.0), "radius": 3.2},
	],
	"jingxin": [
		{"kind": "piano", "label": "校园钢琴", "title": "敬信楼 · 阶梯教室钢琴", "pos": Vector3(0.5, 0.0, -7.7), "yaw": 0.0, "radius": 2.8},
	],
}

const DISHES := [
	{"name": "锅包肉套餐", "price": 12, "desc": "外酥里嫩酸甜口，米饭免费续"},
	{"name": "东北酸菜白肉", "price": 10, "desc": "寒天热汤一碗下肚，元气拉满"},
	{"name": "红烧牛肉面", "price": 8, "desc": "大块牛肉配劲道手工面"},
	{"name": "延吉冷面烤肠", "price": 6, "desc": "清爽酸甜，吉大夏日人气款"},
]

const STUDY_OPTIONS := [
	{"label": "短时复习 · 30 分钟", "minutes": 30, "desc": "翻两章笔记，迅速找回状态"},
	{"label": "专注自习 · 60 分钟", "minutes": 60, "desc": "完成一套实验题，窗外天色渐移"},
	{"label": "沉浸刷题 · 120 分钟", "minutes": 120, "desc": "全身心投入两小时，精力满满"},
]

# 15 notes: C4..B4 chromatic (0..11) + C5, D5, E5 (12..14)
const NOTE_NAMES := ["C4", "C#4", "D4", "D#4", "E4", "F4", "F#4", "G4", "G#4", "A4", "A#4", "B4", "C5", "D5", "E5"]
const WHITE_IDXS := [0, 2, 4, 5, 7, 9, 11, 12, 13, 14]
const WHITE_KEYS := [KEY_A, KEY_S, KEY_D, KEY_F, KEY_G, KEY_H, KEY_J, KEY_K, KEY_L, KEY_SEMICOLON]
const WHITE_LABELS := ["A", "S", "D", "F", "G", "H", "J", "K", "L", ";"]
const BLACK_DEFS := [
	{"idx": 1, "after": 0, "key": KEY_W, "label": "W"},
	{"idx": 3, "after": 1, "key": KEY_E, "label": "E"},
	{"idx": 6, "after": 3, "key": KEY_T, "label": "T"},
	{"idx": 8, "after": 4, "key": KEY_Y, "label": "Y"},
	{"idx": 10, "after": 5, "key": KEY_U, "label": "U"},
]

const SONGS := [
	{
		"name": "小星星",
		"notes": [
			[0, 0.42], [0, 0.42], [7, 0.42], [7, 0.42], [9, 0.42], [9, 0.42], [7, 0.78],
			[5, 0.42], [5, 0.42], [4, 0.42], [4, 0.42], [2, 0.42], [2, 0.42], [0, 0.78],
		],
	},
	{
		"name": "送别",
		"notes": [
			[7, 0.52], [4, 0.30], [7, 0.30], [12, 0.90], [9, 0.48], [12, 0.48], [7, 0.85],
			[7, 0.48], [0, 0.30], [2, 0.30], [4, 0.48], [2, 0.30], [0, 0.30], [2, 0.92],
		],
	},
	{
		"name": "欢乐颂",
		"notes": [
			[4, 0.40], [4, 0.40], [5, 0.40], [7, 0.40], [7, 0.40], [5, 0.40], [4, 0.40], [2, 0.40],
			[0, 0.40], [0, 0.40], [2, 0.40], [4, 0.40], [4, 0.58], [2, 0.24], [2, 0.76],
		],
	},
]

var room
var store = Store.new()
var overlay := Control.new()
var stations: Array = []
var active_modal := ""  # "" | "canteen" | "study" | "piano"
var active_station: Dictionary = {}
var focus_idx := 0
var _hits: Dictionary = {}
var _sb := StyleBoxFlat.new()
var _prev_mouse := Input.MOUSE_MODE_VISIBLE

# Piano state
var _piano_players: Array[AudioStreamPlayer] = []
var _bell_player: AudioStreamPlayer
var _page_player: AudioStreamPlayer
var _key_flash: Array[float] = []
var song_idx := 0
var song_step := 0
var auto_play := false
var _auto_timer := 0.0
var _dirty_notes := 0


func setup(r, canvas_layer: CanvasLayer) -> void:
	room = r
	store.setup()
	_key_flash.resize(15)
	_key_flash.fill(0.0)

	var site_id: String = String(room.site[0])
	if STATIONS.has(site_id):
		stations = STATIONS[site_id]
	for st in stations:
		_spawn_station_prop(st)

	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	canvas_layer.add_child(overlay)

	_bell_player = AudioStreamPlayer.new()
	_bell_player.stream = preload("res://sound/meal_bell.ogg")
	_bell_player.volume_db = -12.0
	add_child(_bell_player)

	_page_player = AudioStreamPlayer.new()
	_page_player.stream = preload("res://sound/page_turn.ogg")
	_page_player.volume_db = -11.0
	add_child(_page_player)

	for i in 15:
		var p := AudioStreamPlayer.new()
		p.stream = load("res://sound/piano_%02d.ogg" % i)
		p.volume_db = -10.0
		add_child(p)
		_piano_players.append(p)


func _spawn_station_prop(st: Dictionary) -> void:
	var pos: Vector3 = st["pos"]
	var kind: String = String(st["kind"])
	if kind == "piano":
		var piano := Node3D.new()
		piano.position = pos
		piano.rotation.y = float(st.get("yaw", 0.0))
		add_child(piano)

		var body_mat := StandardMaterial3D.new()
		body_mat.albedo_color = Color("1f1814")
		body_mat.roughness = 0.24
		body_mat.metallic = 0.08

		var white_mat := StandardMaterial3D.new()
		white_mat.albedo_color = Color("f7f3ea")
		white_mat.roughness = 0.35

		var black_mat := StandardMaterial3D.new()
		black_mat.albedo_color = Color("141414")
		black_mat.roughness = 0.35

		var brass_mat := StandardMaterial3D.new()
		brass_mat.albedo_color = Color("d8b058")
		brass_mat.metallic = 0.85
		brass_mat.roughness = 0.25

		var parts: Array = [
			[Vector3(0.0, 0.61, 0.0), Vector3(1.48, 1.22, 0.42), body_mat],       # main cabinet
			[Vector3(0.0, 0.72, 0.28), Vector3(1.44, 0.14, 0.30), body_mat],      # keybed
			[Vector3(0.0, 0.80, 0.31), Vector3(1.30, 0.035, 0.20), white_mat],    # white keys
			[Vector3(0.0, 0.825, 0.26), Vector3(1.24, 0.032, 0.11), black_mat],   # black keys
			[Vector3(0.0, 1.02, 0.18), Vector3(0.68, 0.28, 0.025), body_mat],     # music stand
			[Vector3(0.0, 0.08, 0.21), Vector3(0.32, 0.04, 0.14), brass_mat],     # pedals
			[Vector3(0.0, 0.44, 0.72), Vector3(0.76, 0.08, 0.36), body_mat],      # bench seat
			[Vector3(-0.32, 0.21, 0.72), Vector3(0.06, 0.42, 0.30), body_mat],    # bench left leg
			[Vector3(0.32, 0.21, 0.72), Vector3(0.06, 0.42, 0.30), body_mat],     # bench right leg
		]
		for spec in parts:
			var inst := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = spec[1]
			inst.mesh = bm
			inst.material_override = spec[2]
			inst.position = spec[0]
			piano.add_child(inst)

	var lbl := Label3D.new()
	lbl.font = CN
	lbl.font_size = 44
	lbl.pixel_size = 0.0042
	lbl.outline_size = 7
	lbl.modulate = GOLD if kind == "canteen" else MINT
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = pos + Vector3.UP * (1.72 if kind == "piano" else 1.55)
	lbl.text = String(st["label"])
	lbl.visibility_range_end = 18.0
	add_child(lbl)


func speed_multiplier() -> float:
	return store.speed_multiplier()


func blocks_movement() -> bool:
	return not active_modal.is_empty()


func handles_escape() -> bool:
	return not active_modal.is_empty()


func _nearest_station() -> Dictionary:
	if stations.is_empty():
		return {}
	var p: Vector3 = room.avatar.position
	var best: Dictionary = {}
	var best_d := INF
	for st in stations:
		var sp: Vector3 = st["pos"]
		var r: float = float(st["radius"])
		var d: float = Vector2(p.x - sp.x, p.z - sp.z).length()
		if d <= r and d < best_d:
			best_d = d
			best = st
	return best


func nearby_prompt() -> String:
	if not active_modal.is_empty() or room.at_door():
		return ""
	if room.session and not room.session.actions.is_empty():
		return ""
	var st: Dictionary = _nearest_station()
	if st.is_empty():
		return ""
	return String(st["label"])


func open_modal(kind: String, st: Dictionary = {}) -> void:
	active_modal = kind
	active_station = st
	focus_idx = 0
	auto_play = false
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.queue_redraw()


func close_modal() -> void:
	if active_modal.is_empty():
		return
	if active_modal == "piano" and _dirty_notes > 0:
		_dirty_notes = 0
		store.save()
	active_modal = ""
	active_station = {}
	auto_play = false
	_hits.clear()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not room.checking and room.get_window().has_focus():
		Input.mouse_mode = _prev_mouse
	overlay.queue_redraw()


func _play_sfx(player: AudioStreamPlayer) -> void:
	if DisplayServer.get_name() != "headless" and player:
		player.play()


func play_note(idx: int, from_user := true) -> void:
	if idx < 0 or idx >= 15:
		return
	_key_flash[idx] = 1.0
	if DisplayServer.get_name() != "headless":
		_piano_players[idx].play()
	store.record_piano_note()
	_dirty_notes += 1
	if from_user:
		var song: Dictionary = SONGS[song_idx]
		var seq: Array = song["notes"]
		if song_step < seq.size() and int(seq[song_step][0]) == idx:
			song_step += 1
			if song_step >= seq.size():
				store.record_piano_song()
				song_step = 0
				room.notice = "完成曲目《%s》！" % String(song["name"])
				room.notice_time = 2.6
	overlay.queue_redraw()


func order_meal(idx: int) -> bool:
	if idx < 0 or idx >= DISHES.size():
		return false
	var dish: Dictionary = DISHES[idx]
	var dish_name: String = String(dish["name"])
	var price: int = int(dish["price"])
	if room.session:
		if int(room.session.d.cash) < price:
			room.notice = "校园币不足（需要 %d 币）" % price
			room.notice_time = 2.2
			return false
		room.session.d.cash = int(room.session.d.cash) - price
		room.session.rest(100.0)
		room.session.changed()
		room.session.post("食堂干饭  ·  %s -%d 币，体力已回满" % [dish_name, price])
	store.record_meal(dish_name, 120.0)
	_play_sfx(_bell_player)
	room.notice = "享用「%s」· 获得 2 分钟饱腹加速 +15%%" % dish_name
	room.notice_time = 3.0
	close_modal()
	return true


func do_study(idx: int) -> bool:
	if idx < 0 or idx >= STUDY_OPTIONS.size():
		return false
	var opt: Dictionary = STUDY_OPTIONS[idx]
	var mins: int = int(opt["minutes"])
	var camp_day: int = int(room.session.d.day) if room.session else -1
	var rec: Dictionary = store.record_study(mins, camp_day)
	if room.session:
		room.session.advance(float(mins))
		room.session.rest(40.0)
		room.session.sync_clock()
		if bool(rec["rewarded"]):
			room.session.d.cash = int(room.session.d.cash) + 8
			room.session.post("自习奖励  ·  完成今日图书馆自习 +8 币")
		else:
			room.session.post("图书馆自习  ·  专注 %d 分钟，精力恢复" % mins)
		room.session.changed()
	else:
		var next_hour: float = fposmod(float(room.visit.hour) + float(mins) / 60.0, 24.0)
		room.visit.hour = next_hour
	room._update_clock()
	room.light.set_time(float(room.visit.hour))
	_play_sfx(_page_player)
	room.notice = "完成 %d 分钟自习 · 累计 %d 分钟" % [mins, int(rec["total_min"])]
	room.notice_time = 3.0
	close_modal()
	return true


func tick(dt: float) -> void:
	var redraw := false
	for i in 15:
		if _key_flash[i] > 0.0:
			_key_flash[i] = maxf(0.0, _key_flash[i] - dt * 2.8)
			redraw = true
	if active_modal == "piano" and auto_play:
		_auto_timer -= dt
		if _auto_timer <= 0.0:
			var song: Dictionary = SONGS[song_idx]
			var seq: Array = song["notes"]
			if song_step >= seq.size():
				song_step = 0
				auto_play = false
				store.record_piano_song()
				room.notice = "自动演奏完成：《%s》" % String(song["name"])
				room.notice_time = 2.4
			else:
				var pair: Array = seq[song_step]
				play_note(int(pair[0]), false)
				_auto_timer = float(pair[1])
				song_step += 1
				if song_step >= seq.size():
					_auto_timer = 0.65
			redraw = true
	if redraw or store.buff_remaining() > 0.0:
		overlay.queue_redraw()


func _modal_activate(id: String) -> void:
	if id == "close":
		close_modal()
		return
	if active_modal == "canteen" and id.begins_with("dish_"):
		order_meal(int(id.substr(5)))
		return
	if active_modal == "study" and id.begins_with("study_"):
		do_study(int(id.substr(6)))
		return
	if active_modal == "piano":
		if id.begins_with("note_"):
			play_note(int(id.substr(5)), true)
		elif id.begins_with("song_"):
			song_idx = int(id.substr(5))
			song_step = 0
			auto_play = false
			overlay.queue_redraw()
		elif id == "autoplay":
			auto_play = not auto_play
			_auto_timer = 0.05
			overlay.queue_redraw()


func handle_input(e: InputEvent) -> bool:
	if not active_modal.is_empty():
		if e is InputEventKey and e.pressed and not e.echo:
			var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
			if k == KEY_ESCAPE:
				close_modal()
				return true
			if active_modal == "piano":
				if k == KEY_SPACE:
					auto_play = not auto_play
					_auto_timer = 0.05
					overlay.queue_redraw()
					return true
				if k >= KEY_1 and k <= KEY_3:
					song_idx = int(k - KEY_1)
					song_step = 0
					auto_play = false
					overlay.queue_redraw()
					return true
				var wi: int = WHITE_KEYS.find(k)
				if wi >= 0:
					play_note(int(WHITE_IDXS[wi]), true)
					return true
				for b in BLACK_DEFS:
					if k == int(b["key"]):
						play_note(int(b["idx"]), true)
						return true
				return true
			var count: int = DISHES.size() if active_modal == "canteen" else STUDY_OPTIONS.size()
			if k == KEY_UP or k == KEY_DOWN:
				focus_idx = posmod(focus_idx + (1 if k == KEY_DOWN else -1), count)
				overlay.queue_redraw()
				return true
			if k == KEY_ENTER or k == KEY_KP_ENTER:
				if active_modal == "canteen":
					order_meal(focus_idx)
				else:
					do_study(focus_idx)
				return true
			if k >= KEY_1 and k <= KEY_4:
				var idx: int = int(k - KEY_1)
				if idx < count:
					if active_modal == "canteen":
						order_meal(idx)
					else:
						do_study(idx)
				return true
			return true
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			var scale_ui: float = minf(overlay.size.x / 1920.0, overlay.size.y / 1080.0)
			var off: Vector2 = (overlay.size - Vector2(1920, 1080) * scale_ui) * 0.5
			var lp: Vector2 = (e.position - off) / maxf(scale_ui, 0.01)
			# Check black keys before white keys when piano is open.
			for id in _hits:
				if String(id).begins_with("note_") and _is_black_note(int(String(id).substr(5))):
					if (_hits[id] as Rect2).has_point(lp):
						_modal_activate(String(id))
						return true
			for id in _hits:
				if (_hits[id] as Rect2).has_point(lp):
					_modal_activate(String(id))
					return true
			return true
		return e is InputEventMouse

	# Trigger station with E when not at door and no campaign action competes.
	if e is InputEventKey and e.pressed and not e.echo:
		if room.session and room.session.phone_open():
			return false
		var k2: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if k2 == KEY_E and not room.at_door() and (not room.session or room.session.actions.is_empty()):
			var st: Dictionary = _nearest_station()
			if not st.is_empty():
				open_modal(String(st["kind"]), st)
				return true
	return false


func _is_black_note(idx: int) -> bool:
	for b in BLACK_DEFS:
		if int(b["idx"]) == idx:
			return true
	return false


func _box(r: Rect2, fill: Color, border := Color.TRANSPARENT, radius := 12) -> void:
	_sb.bg_color = fill
	_sb.set_corner_radius_all(radius)
	_sb.border_color = border
	_sb.set_border_width_all(2 if border.a > 0.01 else 0)
	overlay.draw_style_box(_sb, r)


func _draw_overlay() -> void:
	var scale_ui: float = minf(overlay.size.x / 1920.0, overlay.size.y / 1080.0)
	if scale_ui <= 0.0:
		return
	var off: Vector2 = (overlay.size - Vector2(1920, 1080) * scale_ui) * 0.5
	overlay.draw_set_transform(off, 0.0, Vector2.ONE * scale_ui)

	if active_modal.is_empty():
		return

	_hits.clear()
	overlay.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	overlay.draw_rect(Rect2(Vector2.ZERO, overlay.size), Color(0.02, 0.05, 0.065, 0.68))
	overlay.draw_set_transform(off, 0.0, Vector2.ONE * scale_ui)

	if active_modal == "canteen":
		_draw_canteen()
	elif active_modal == "study":
		_draw_study()
	elif active_modal == "piano":
		_draw_piano()


func _draw_canteen() -> void:
	var panel := Rect2(460, 190, 1000, 680)
	_box(panel, GLASS, Color(GOLD, 0.45), 22)
	overlay.draw_string(CN, Vector2(510, 256), String(active_station.get("title", "食堂点餐")), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, GOLD)
	overlay.draw_string(CN, Vector2(510, 294), "用餐后可获 2 分钟「饱腹加速 +15%」", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, MINT)
	var cr := Rect2(1310, 218, 108, 46)
	_hits["close"] = cr
	_box(cr, CARD, Color(PAPER, 0.25), 10)
	overlay.draw_string(CN, Vector2(cr.position.x, cr.position.y + 30), "Esc", HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 19, PAPER)

	for i in DISHES.size():
		var d: Dictionary = DISHES[i]
		var r := Rect2(506, 330 + i * 114, 908, 96)
		_hits["dish_%d" % i] = r
		var hot := i == focus_idx
		_box(r, CARD_HOT if hot else CARD, GOLD if hot else Color(PAPER, 0.14), 14)
		overlay.draw_string(CN, Vector2(r.position.x + 28, r.position.y + 42), "%d.  %s" % [i + 1, String(d["name"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, PAPER)
		overlay.draw_string(CN, Vector2(r.position.x + 28, r.position.y + 74), String(d["desc"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, DIM)
		var price_txt := "%d 币" % int(d["price"]) if room.session else "免费品尝"
		overlay.draw_string(CN, Vector2(r.end.x - 190, r.position.y + 56), price_txt, HORIZONTAL_ALIGNMENT_RIGHT, 160.0, 23, GOLD)

	overlay.draw_string(CN, Vector2(510, 830), "点击菜品或按 1–4 / Enter 点餐    ·    Esc 离开", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, DIM)


func _draw_study() -> void:
	var panel := Rect2(460, 230, 1000, 600)
	_box(panel, GLASS, Color(MINT, 0.45), 22)
	overlay.draw_string(CN, Vector2(510, 296), String(active_station.get("title", "图书馆自习")), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, MINT)
	var ind: Dictionary = store.data["indoor"]
	overlay.draw_string(CN, Vector2(510, 334), "推进校园时间并恢复精力  ·  已累计自习 %d 分钟" % int(ind.get("study_min", 0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, GOLD)
	var cr := Rect2(1310, 258, 108, 46)
	_hits["close"] = cr
	_box(cr, CARD, Color(PAPER, 0.25), 10)
	overlay.draw_string(CN, Vector2(cr.position.x, cr.position.y + 30), "Esc", HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 19, PAPER)

	for i in STUDY_OPTIONS.size():
		var o: Dictionary = STUDY_OPTIONS[i]
		var r := Rect2(506, 376 + i * 124, 908, 104)
		_hits["study_%d" % i] = r
		var hot := i == focus_idx
		_box(r, CARD_HOT if hot else CARD, MINT if hot else Color(PAPER, 0.14), 14)
		overlay.draw_string(CN, Vector2(r.position.x + 28, r.position.y + 44), "%d.  %s" % [i + 1, String(o["label"])], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, PAPER)
		overlay.draw_string(CN, Vector2(r.position.x + 28, r.position.y + 78), String(o["desc"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, DIM)

	overlay.draw_string(CN, Vector2(510, 788), "点击时长或按 1–3 / Enter 开始自习    ·    Esc 离开", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, DIM)


func _draw_piano() -> void:
	var panel := Rect2(260, 490, 1400, 500)
	_box(panel, GLASS, Color(GOLD, 0.45), 22)
	overlay.draw_string(CN, Vector2(304, 548), String(active_station.get("title", "校园钢琴")), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, GOLD)

	# Song selectors
	for i in SONGS.size():
		var sr := Rect2(590 + i * 190, 514, 174, 48)
		_hits["song_%d" % i] = sr
		var on := i == song_idx
		_box(sr, GOLD if on else CARD, Color.TRANSPARENT, 10)
		overlay.draw_string(CN, Vector2(sr.position.x, sr.position.y + 32), "%d. 《%s》" % [i + 1, String(SONGS[i]["name"])], HORIZONTAL_ALIGNMENT_CENTER, sr.size.x, 19, INK if on else PAPER)

	var ar := Rect2(1180, 514, 210, 48)
	_hits["autoplay"] = ar
	_box(ar, MINT if auto_play else CARD, MINT, 10)
	overlay.draw_string(CN, Vector2(ar.position.x, ar.position.y + 32), "暂停演奏" if auto_play else "Space 自动演奏", HORIZONTAL_ALIGNMENT_CENTER, ar.size.x, 18, INK if auto_play else MINT)

	var cr := Rect2(1420, 514, 194, 48)
	_hits["close"] = cr
	_box(cr, CARD, Color(PAPER, 0.25), 10)
	overlay.draw_string(CN, Vector2(cr.position.x, cr.position.y + 32), "Esc 起身", HORIZONTAL_ALIGNMENT_CENTER, cr.size.x, 19, PAPER)

	var seq: Array = SONGS[song_idx]["notes"]
	var guide_note: int = int(seq[song_step][0]) if song_step < seq.size() else -1
	var kb_x := 310.0
	var kb_y := 598.0
	var wk_w := 124.0
	var wk_h := 318.0

	# Draw white keys
	for i in WHITE_IDXS.size():
		var note_idx: int = int(WHITE_IDXS[i])
		var r := Rect2(kb_x + i * (wk_w + 6.0), kb_y, wk_w, wk_h)
		_hits["note_%d" % note_idx] = r
		var flash: float = _key_flash[note_idx]
		var is_guide := note_idx == guide_note
		var fill := Color("fffaf0").lerp(GOLD, flash * 0.78)
		if is_guide and flash < 0.2:
			fill = Color("d8f7ef")
		_box(r, fill, MINT if is_guide else Color("1d2a30"), 8)
		overlay.draw_string(NUM, Vector2(r.position.x, r.end.y - 54), WHITE_LABELS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28, INK)
		overlay.draw_string(NUM, Vector2(r.position.x, r.end.y - 20), NOTE_NAMES[note_idx], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color("5a6a70"))

	# Draw black keys on top
	for b in BLACK_DEFS:
		var note_idx: int = int(b["idx"])
		var after: int = int(b["after"])
		var bx: float = kb_x + (after + 1) * (wk_w + 6.0) - 41.0
		var r := Rect2(bx, kb_y, 76.0, 192.0)
		_hits["note_%d" % note_idx] = r
		var flash: float = _key_flash[note_idx]
		var is_guide := note_idx == guide_note
		var fill := Color("192429").lerp(GOLD, flash * 0.85)
		_box(r, fill, MINT if is_guide else Color("0b1215"), 6)
		overlay.draw_string(NUM, Vector2(r.position.x, r.end.y - 24), String(b["label"]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 22, INK if flash > 0.5 else PAPER)

	overlay.draw_string(CN, Vector2(310, 960), "键盘 A–; 弹奏白键 · W E T Y U 弹奏黑键 · 蓝色高亮为当前跟弹音符（%d / %d）" % [song_step, seq.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, DIM)
