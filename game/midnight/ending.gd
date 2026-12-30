extends Control
## Acoustic Resonator 3-Ending Choice Modal & Completion Dossier Screen
## for 《吉大午夜怪谈 · 23:47 的清湖回响》 (Phase 6).

signal choice_made(ending_id: String)
signal continue_roam
signal replay_requested
signal return_to_title

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const Codex := preload("res://midnight/codex.gd")
const Story := preload("res://midnight/story.gd")

const PAPER := Color("fff5e8")
const GOLD := Color("ffcc73")
const CRIMSON := Color("e05858")
const SPECTRAL := Color("6ef2ff")
const DIM := Color("95a4ad")
const INK := Color("0a1017")
const GLASS := Color(0.032, 0.038, 0.062, 0.96)
const CARD := Color(0.068, 0.078, 0.118, 0.95)
const CARD_HOT := Color(0.118, 0.132, 0.195, 0.98)
const FRAME := Vector2(1920, 1080)

var game
var mode := ""  # "", "choice", "ending"
var ending_id := ""
var store_data: Dictionary = {}
var hover_id := ""
var notice_msg := ""
var _hits: Dictionary = {}
var _sb := StyleBoxFlat.new()
var _prev_mouse := Input.MOUSE_MODE_VISIBLE
var _piano_player: AudioStreamPlayer
var _radio_player: AudioStreamPlayer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	hide()
	if DisplayServer.get_name() != "headless":
		_piano_player = AudioStreamPlayer.new()
		var p_stream := preload("res://sound/ending_piano.ogg") as AudioStreamOggVorbis
		if p_stream:
			p_stream.loop = true
		_piano_player.stream = p_stream
		_piano_player.volume_db = -10.0
		add_child(_piano_player)

		_radio_player = AudioStreamPlayer.new()
		var r_stream := preload("res://sound/radio_broadcast_947.ogg") as AudioStreamOggVorbis
		if r_stream:
			r_stream.loop = true
		_radio_player.stream = r_stream
		_radio_player.volume_db = -10.0
		add_child(_radio_player)


func _ratio() -> float:
	return minf(size.x / FRAME.x, size.y / FRAME.y)


func _origin() -> Vector2:
	return (size - FRAME * _ratio()) * 0.5


func _stop_audio() -> void:
	if _piano_player:
		_piano_player.stop()
	if _radio_player:
		_radio_player.stop()


func open_choice(data: Dictionary) -> void:
	if not visible:
		_prev_mouse = Input.mouse_mode
	_stop_audio()
	store_data = data.duplicate(true)
	mode = "choice"
	ending_id = ""
	hover_id = ""
	notice_msg = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	queue_redraw()


func open_ending(eid: String, data: Dictionary) -> void:
	if not visible:
		_prev_mouse = Input.mouse_mode
	_stop_audio()
	store_data = data.duplicate(true)
	mode = "ending"
	ending_id = eid
	hover_id = ""
	notice_msg = ""
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	show()
	if DisplayServer.get_name() != "headless":
		if eid == "loop_keeper":
			if _radio_player:
				_radio_player.play()
		else:
			if _piano_player:
				_piano_player.play()
	queue_redraw()


func close(restore_mouse := true) -> void:
	_stop_audio()
	mode = ""
	hover_id = ""
	_hits.clear()
	hide()
	if restore_mouse and game != null and not game.headless_test and game.get_window().has_focus():
		Input.mouse_mode = _prev_mouse


func _select_choice(eid: String) -> void:
	if eid == "true_dawn" and not Story.can_unlock_true_ending(store_data):
		notice_msg = "真结局未解锁：需完成至少 2 条矛盾推演、突破三教循环回廊并查验共振控制台。"
		queue_redraw()
		return
	choice_made.emit(eid)


func _activate(id: String) -> void:
	match id:
		"pick_true_dawn": _select_choice("true_dawn")
		"pick_loop_keeper": _select_choice("loop_keeper")
		"pick_dawn_survivor": _select_choice("dawn_survivor")
		"cancel_choice": close()
		"btn_roam":
			close()
			continue_roam.emit()
		"btn_replay":
			replay_requested.emit()
		"btn_title":
			close(false)
			return_to_title.emit()


func handle_input(e: InputEvent) -> bool:
	if not visible:
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if mode == "choice":
			match k:
				KEY_1: _select_choice("true_dawn")
				KEY_2: _select_choice("loop_keeper")
				KEY_3: _select_choice("dawn_survivor")
				KEY_ESCAPE: close()
			return true
		elif mode == "ending":
			match k:
				KEY_ENTER, KEY_KP_ENTER, KEY_1: _activate("btn_roam")
				KEY_R, KEY_2: _activate("btn_replay")
				KEY_ESCAPE, KEY_3: _activate("btn_title")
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


func _box(r: Rect2, fill: Color, border := Color.TRANSPARENT, radius := 14) -> void:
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.028, 0.88))
	draw_set_transform(_origin(), 0.0, Vector2.ONE * _ratio())

	if mode == "choice":
		_draw_choice()
	elif mode == "ending":
		_draw_ending()


func _draw_choice() -> void:
	var shell := Rect2(180, 96, 1560, 888)
	_box(shell, GLASS, Color(SPECTRAL, 0.42), 22)

	_txt(Vector2(240, 174), "94.7 MHz", 44, SPECTRAL, NUM)
	_txt(Vector2(452, 172), "唐敖庆地下旧仪器室 · 声学共振控制台", 30, PAPER)
	_txt(Vector2(240, 224), "参数已锁定：f = 94.7 MHz  /  Δt = 23:47  ——  请选择你要对这段清湖回响做出的最终决定", 20, DIM)

	var pairs_n: int = (store_data.get("contradictions", []) as Array).size()
	var loop_ok: bool = bool(store_data.get("loop_cleared", false))
	var res_ok: bool = (store_data.get("clues", []) as Array).has("clue_lab_resonator")
	var true_ok: bool = Story.can_unlock_true_ending(store_data)

	var check_r := Rect2(240, 258, 1440, 56)
	_box(check_r, CARD, Color(GOLD if true_ok else CRIMSON, 0.45), 10)
	_txt(Vector2(266, 294), "真结局前置核验：  矛盾推演 %d / 3（需 ≥ 2）   ·   三教循环回廊：%s   ·   共振台取证：%s" % [
		pairs_n,
		"已突破" if loop_ok else "未突破",
		"已完成" if res_ok else "未完成",
	], 19, GOLD if true_ok else Color("e8b2b2"))

	var options := [
		{
			"id": "pick_true_dawn",
			"key": "1",
			"title": "改写 94.7 MHz 参数，送出 1998 年未寄出的毕业告别",
			"sub": "真结局 · 《23:47 之后的黎明》  ——  终结午夜循环，让金色晨光洒向清湖",
			"accent": GOLD,
			"locked": not true_ok,
		},
		{
			"id": "pick_loop_keeper",
			"key": "2",
			"title": "保持共振频段，继续聆听清湖深处的回声",
			"sub": "循环结局 · 《停留在 23:47 的值班员》  ——  让红色 ON AIR 指示灯永远亮起",
			"accent": CRIMSON,
			"locked": false,
		},
		{
			"id": "pick_dawn_survivor",
			"key": "3",
			"title": "强行拉下地下室总闸，趁雾散前撤离",
			"sub": "生还结局 · 《雾散晨光》  ——  平安度过今夜，但 94.7 MHz 的谜团仍留存雾中",
			"accent": SPECTRAL,
			"locked": false,
		},
	]

	for i in options.size():
		var opt: Dictionary = options[i]
		var oid: String = String(opt["id"])
		var locked: bool = bool(opt["locked"])
		var accent: Color = opt["accent"]
		var r := Rect2(240, 344 + i * 156, 1440, 134)
		_hits[oid] = r
		var hot: bool = hover_id == oid
		_box(r, CARD_HOT if hot and not locked else (Color(0.05, 0.055, 0.08, 0.72) if locked else CARD), Color(accent, 0.85 if hot else (0.28 if locked else 0.55)), 16)
		_box(Rect2(r.position.x + 28, r.position.y + 38, 58, 58), Color(accent, 0.22 if locked else 0.92), Color.TRANSPARENT, 12)
		_txt(Vector2(r.position.x + 28, r.position.y + 79), String(opt["key"]), 34, DIM if locked else INK, NUM, HORIZONTAL_ALIGNMENT_CENTER, 58.0)
		_txt(Vector2(r.position.x + 112, r.position.y + 56), String(opt["title"]), 26, DIM if locked else PAPER)
		_txt(Vector2(r.position.x + 112, r.position.y + 98), String(opt["sub"]), 19, Color("72808e") if locked else accent)
		var tag_txt := "未解锁" if locked else "点击 / 按 %s" % String(opt["key"])
		_txt(Vector2(r.end.x - 196, r.position.y + 74), tag_txt, 19, CRIMSON if locked else accent, CN, HORIZONTAL_ALIGNMENT_RIGHT, 170.0)

	if notice_msg != "":
		_txt(Vector2(240, 848), notice_msg, 20, GOLD)
	else:
		_txt(Vector2(240, 848), "提示：选择任意结局后均可随时返回继续漫游或重新体验其他结局。", 19, DIM)

	var cancel_r := Rect2(1460, 876, 220, 56)
	_hits["cancel_choice"] = cancel_r
	_box(cancel_r, CARD_HOT if hover_id == "cancel_choice" else CARD, Color(PAPER, 0.28), 12)
	_txt(Vector2(cancel_r.position.x, cancel_r.position.y + 37), "Esc 暂缓决定", 20, PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, cancel_r.size.x)


func _draw_ending() -> void:
	var meta: Dictionary = Story.ENDINGS.get(ending_id, Story.ENDINGS["dawn_survivor"])
	var accent: Color = meta["accent"]
	var shell := Rect2(156, 78, 1608, 924)
	_box(shell, GLASS, Color(accent, 0.58), 24)

	_box(Rect2(226, 134, 340, 42), Color(accent, 0.22), Color(accent, 0.72), 10)
	_txt(Vector2(226, 163), String(meta["badge"]), 20, accent, CN, HORIZONTAL_ALIGNMENT_CENTER, 340.0)
	_txt(Vector2(shell.end.x - 280, 165), "23:47 -> 05:45" if ending_id == "true_dawn" else "23:47:00", 26, accent, NUM, HORIZONTAL_ALIGNMENT_RIGHT, 210.0)

	_txt(Vector2(226, 248), String(meta["title"]), 50, PAPER)
	_txt(Vector2(226, 294), String(meta["subtitle"]), 23, accent)
	draw_line(Vector2(226, 326), Vector2(1694, 326), Color(accent, 0.32), 2.0)

	# Epilogue card
	var epi_r := Rect2(226, 356, 1468, 224)
	_box(epi_r, CARD, Color(PAPER, 0.14), 16)
	draw_multiline_string(CN, Vector2(268, 412), String(meta["epilogue"]), HORIZONTAL_ALIGNMENT_LEFT, 1384.0, 23, 6, PAPER)

	# 6-card investigation dossier summary
	var clues_n: int = (store_data.get("clues", []) as Array).size()
	var rules_n: int = (store_data.get("rules_found", []) as Array).size()
	var pairs_n: int = (store_data.get("contradictions", []) as Array).size()
	var specs_n: int = (store_data.get("anomalies_captured", []) as Array).size()
	var anom_n: int = (store_data.get("anomalies_seen", []) as Array).size()
	var unlocked: Array = store_data.get("endings_unlocked", [])

	_txt(Vector2(226, 628), "调查档案结案统计", 23, GOLD)
	var stats := [
		["调查线索", "%d / %d" % [clues_n, Codex.CLUES.size()], SPECTRAL],
		["收集守则", "%d / %d" % [rules_n, Codex.RULES.size()], GOLD],
		["矛盾推演", "%d / %d" % [pairs_n, Codex.CONTRADICTIONS.size()], CRIMSON],
		["幽影影像", "%d / %d" % [specs_n, Codex.SPECTRAL_MARKS.size()], SPECTRAL],
		["走廊异常", "%d / 8" % anom_n, Color("b47bff")],
		["已解锁结局", "%d / 3" % unlocked.size(), GOLD],
	]
	var sw: float = (1468.0 - 5.0 * 18.0) / 6.0
	for i in stats.size():
		var st: Array = stats[i]
		var sr := Rect2(226 + i * (sw + 18.0), 648, sw, 110)
		_box(sr, CARD, Color(st[2], 0.42), 14)
		_txt(Vector2(sr.position.x, sr.position.y + 40), String(st[0]), 18, DIM, CN, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
		_txt(Vector2(sr.position.x, sr.position.y + 84), String(st[1]), 34, st[2], NUM, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)

	# 3 Ending unlock pills
	for i in Story.ENDING_ORDER.size():
		var oid: String = String(Story.ENDING_ORDER[i])
		var emeta: Dictionary = Story.ENDINGS[oid]
		var done: bool = unlocked.has(oid)
		var pr := Rect2(226 + i * 498.0, 784, 472, 62)
		_box(pr, Color(emeta["accent"], 0.16) if done else Color(0.04, 0.045, 0.07, 0.72), Color(emeta["accent"], 0.72 if done else 0.22), 12)
		_txt(Vector2(pr.position.x, pr.position.y + 39), ("✓  " if done else "○  ") + String(emeta["title"]), 21, emeta["accent"] if done else DIM, CN, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)

	# 3 Bottom Action Buttons
	var btns := [
		["btn_roam", "Enter / 1  继续在校园漫游", accent, INK],
		["btn_replay", "R / 2  重新抉择结局", CARD_HOT, PAPER],
		["btn_title", "Esc / 3  返回主标题", CARD, PAPER],
	]
	for i in btns.size():
		var b: Array = btns[i]
		var bid: String = String(b[0])
		var br := Rect2(226 + i * 498.0, 886, 472, 68)
		_hits[bid] = br
		var hot: bool = hover_id == bid
		var fill: Color = b[2]
		if i > 0 and hot:
			fill = Color(0.18, 0.20, 0.28, 0.98)
		_box(br, fill, accent if (i == 0 or hot) else Color(PAPER, 0.22), 14)
		_txt(Vector2(br.position.x, br.position.y + 43), String(b[1]), 23, b[3], CN, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)
