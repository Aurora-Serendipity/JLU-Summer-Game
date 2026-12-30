extends Control
## Clue Board & Contradictory Rules Deduction Notebook (Tab / C key)
## for 《吉大午夜怪谈 · 23:47 的清湖回响》.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const Codex := preload("res://midnight/codex.gd")
const Story := preload("res://midnight/story.gd")

const PAPER := Color("fff5e8")
const GOLD := Color("ffcc73")
const CRIMSON := Color("e05858")
const VIOLET := Color("b47bff")
const SPECTRAL := Color("6ef2ff")
const DIM := Color("95a4ad")
const INK := Color("0d121a")
const GLASS := Color(0.032, 0.038, 0.062, 0.96)
const CARD := Color(0.068, 0.078, 0.118, 0.94)
const CARD_HOT := Color(0.115, 0.125, 0.185, 0.98)
const FRAME := Vector2(1920, 1080)
const TABS := ["调查线索", "规则推演", "装备与设置"]

var game
var manager
var tab := 0
var sel_a := ""
var sel_b := ""
var deduction_msg := ""
var deduction_ok := false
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
	_prev_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if initial_tab >= 0:
		tab = posmod(initial_tab, TABS.size())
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


func compare_rules(rule_a: String, rule_b: String) -> bool:
	if rule_a == "" or rule_b == "" or rule_a == rule_b:
		deduction_msg = "请先选择两条不同的守则进行比对。"
		deduction_ok = false
		queue_redraw()
		return false
	var pair: Dictionary = Codex.find_contradiction(rule_a, rule_b)
	if pair.is_empty():
		deduction_msg = "这两条守则之间没有直接矛盾，试试比对不同来源的规则。"
		deduction_ok = false
		queue_redraw()
		return false
	var is_new: bool = manager.store.resolve_contradiction(String(pair["id"]))
	if is_new:
		manager.atmosphere.adjust_sanity(12.0)
	if manager.has_method("refresh_chapter"):
		manager.refresh_chapter(true)
	manager.play_sfx("page_turn", 1.05, -9.0)
	deduction_ok = true
	deduction_msg = "推演成功！【%s】%s%s" % [String(pair["title"]), String(pair["truth"]), "（理智 +12）" if is_new else ""]
	sel_a = ""
	sel_b = ""
	queue_redraw()
	return true


func _activate(id: String) -> void:
	if id == "close":
		close()
		return
	if id.begins_with("tab_"):
		tab = int(id.substr(4))
		queue_redraw()
		return
	if id.begins_with("rule_"):
		var rid: String = id.substr(5)
		if sel_a == rid:
			sel_a = sel_b
			sel_b = ""
		elif sel_b == rid:
			sel_b = ""
		elif sel_a == "":
			sel_a = rid
		elif sel_b == "":
			sel_b = rid
		else:
			sel_a = sel_b
			sel_b = rid
		queue_redraw()
		return
	if id == "compare":
		compare_rules(sel_a, sel_b)
		return
	if id == "toggle_gentle":
		var cur: bool = bool(manager.store.data.get("gentle_horror", false))
		manager.store.set_gentle_horror(not cur)
		manager.play_sfx("flashlight_click", 1.0, -11.0)
		queue_redraw()
		return
	if id.begins_with("tune_"):
		var mhz: float = float(id.substr(5))
		close(false)
		manager.tools.set_radio_freq(mhz)
		if not manager.tools.radio_open:
			manager.tools.toggle_radio()
		if not game.headless_test and game.get_window().has_focus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if id.begins_with("mark_"):
		var idx: int = int(id.substr(5))
		var lm: Dictionary = Codex.LANDMARK_HINTS[idx]
		close(false)
		var res: float = game.travel_to(lm["at"], 0.0)
		if res >= 0.0:
			game.inform("已抵达「%s」 · %s" % [String(lm["name"]), String(lm["tip"])])
		if not game.headless_test and game.get_window().has_focus():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return


func handle_input(e: InputEvent) -> bool:
	if not visible:
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if k == KEY_ESCAPE or k == KEY_TAB or k == KEY_C:
			close()
			return true
		if k == KEY_LEFT or k == KEY_RIGHT:
			tab = posmod(tab + (1 if k == KEY_RIGHT else -1), TABS.size())
			queue_redraw()
			return true
		if k == KEY_ENTER or k == KEY_KP_ENTER:
			if tab == 1 and sel_a != "" and sel_b != "":
				compare_rules(sel_a, sel_b)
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
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.03, 0.82))
	draw_set_transform(_origin(), 0.0, Vector2.ONE * _ratio())

	var shell := Rect2(120, 76, 1680, 928)
	_box(shell, GLASS, Color(CRIMSON, 0.35), 22)

	# Header
	_txt(Vector2(170, 148), "23:47", 46, CRIMSON, NUM)
	_txt(Vector2(292, 146), "吉大午夜怪谈 · 调查档案", 28, PAPER)

	for i in TABS.size():
		var tr := Rect2(860 + i * 224, 106, 206, 56)
		var tid := "tab_%d" % i
		_hits[tid] = tr
		var active := tab == i
		var hot := hover_id == tid
		_box(tr, CRIMSON if active else (CARD_HOT if hot else CARD), Color.TRANSPARENT, 12)
		_txt(Vector2(tr.position.x, tr.position.y + 37), TABS[i], 22, PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, tr.size.x)

	var close_r := Rect2(1590, 106, 156, 56)
	_hits["close"] = close_r
	_box(close_r, CARD_HOT if hover_id == "close" else CARD, Color(PAPER, 0.25), 12)
	_txt(Vector2(close_r.position.x, close_r.position.y + 37), "Tab / Esc 关闭", 19, PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, close_r.size.x)

	draw_line(Vector2(170, 186), Vector2(1750, 186), Color(PAPER, 0.14), 1.5)

	match tab:
		0: _draw_clues()
		1: _draw_deduction()
		2: _draw_gear_settings()

	var clues: Array = manager.store.data.get("clues", [])
	var rules: Array = manager.store.data.get("rules_found", [])
	var pairs: Array = manager.store.data.get("contradictions", [])
	var specs: Array = manager.store.data.get("anomalies_captured", [])
	var endings: Array = manager.store.data.get("endings_unlocked", [])
	var chapter: int = Story.evaluate_chapter(manager.store.data)
	var gentle: bool = bool(manager.store.data.get("gentle_horror", false))
	draw_line(Vector2(170, 928), Vector2(1750, 928), Color(PAPER, 0.12), 1.0)
	_txt(Vector2(176, 968), "%s   ·   当前强度：%s" % [Story.chapter_title(chapter), "温和推理模式" if gentle else "完整惊悚体验"], 19, DIM)
	_txt(Vector2(880, 968), "线索 %d/%d  ·  守则 %d/%d  ·  推演 %d/%d  ·  幽影 %d/%d  ·  结局 %d/3" % [
		clues.size(), Codex.CLUES.size(),
		rules.size(), Codex.RULES.size(),
		pairs.size(), Codex.CONTRADICTIONS.size(),
		specs.size(), Codex.SPECTRAL_MARKS.size(),
		endings.size(),
	], 18, SPECTRAL, CN, HORIZONTAL_ALIGNMENT_RIGHT, 864.0)


func _draw_clues() -> void:
	var clues: Array = manager.store.data.get("clues", [])
	var keys: Array = Codex.CLUES.keys()
	var gap_x := 22.0
	var gap_y := 12.0
	var cw: float = (1576.0 - gap_x) * 0.5
	var ch := 86.0
	for i in keys.size():
		var cid: String = String(keys[i])
		var meta: Dictionary = Codex.CLUES[cid]
		var found: bool = clues.has(cid)
		var col: int = i % 2
		var row: int = i / 2
		var r := Rect2(172 + col * (cw + gap_x), 210 + row * (ch + gap_y), cw, ch)
		_box(r, CARD if found else Color(0.04, 0.045, 0.07, 0.72), Color(SPECTRAL, 0.45) if found else Color(PAPER, 0.10), 10)
		var src_str: String = String(meta["source"])
		var badge_col := VIOLET if src_str.begins_with("UV") else (GOLD if src_str.begins_with("收音机") else (Color("ff9292") if src_str.begins_with("室内") else SPECTRAL))
		_box(Rect2(r.position.x + 14, r.position.y + 11, 178, 24), Color(badge_col, 0.24 if found else 0.10), Color.TRANSPARENT, 6)
		_txt(Vector2(r.position.x + 22, r.position.y + 28), src_str, 13, badge_col if found else DIM)
		if found:
			_txt(Vector2(r.position.x + 204, r.position.y + 30), String(meta["title"]), 19, PAPER)
			draw_multiline_string(CN, Vector2(r.position.x + 14, r.position.y + 56), String(meta["summary"]), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 28.0, 15, 2, Color("ced8de"))
		else:
			_txt(Vector2(r.position.x + 204, r.position.y + 30), "未调查线索  ·  ???", 18, DIM)
			_txt(Vector2(r.position.x + 14, r.position.y + 62), "使用对应工具或进入室内场景探索收集。", 14, Color("6c7985"))


func _draw_deduction() -> void:
	var rules: Array = manager.store.data.get("rules_found", [])
	var resolved: Array = manager.store.data.get("contradictions", [])

	_txt(Vector2(174, 224), "已收集守则（点击两条互相矛盾的守则进行比对）", 23, GOLD)
	if rules.is_empty():
		var empty_r := Rect2(172, 254, 910, 160)
		_box(empty_r, CARD, Color(PAPER, 0.12), 14)
		_txt(Vector2(empty_r.position.x + 28, empty_r.position.y + 72), "尚未收集到任何守则。", 22, DIM)
		_txt(Vector2(empty_r.position.x + 28, empty_r.position.y + 112), "提示：使用 UV 手电查看鼎新广场、北清湖岸；开启 FM 收音机调至 94.7 / 101.3 / 106.5。", 18, SPECTRAL)
	else:
		var step_y: float = minf(74.0, 560.0 / maxf(1.0, float(rules.size())))
		var card_h: float = step_y - 8.0
		var compact: bool = card_h < 56.0
		for i in rules.size():
			var rid: String = String(rules[i])
			if not Codex.RULES.has(rid):
				continue
			var meta: Dictionary = Codex.RULES[rid]
			var r := Rect2(172, 250 + i * step_y, 910, card_h)
			var hit_id := "rule_" + rid
			_hits[hit_id] = r
			var is_a := sel_a == rid
			var is_b := sel_b == rid
			var hot := hover_id == hit_id
			var border := CRIMSON if is_a else (GOLD if is_b else Color(PAPER, 0.14))
			_box(r, CARD_HOT if (hot or is_a or is_b) else CARD, border, 10)
			var badge_h: float = minf(34.0, card_h - 14.0)
			var badge_y: float = r.position.y + (card_h - badge_h) * 0.5
			_box(Rect2(r.position.x + 14, badge_y, 82, badge_h), CRIMSON if is_a else (GOLD if is_b else Color("2b3348")), Color.TRANSPARENT, 7)
			_txt(Vector2(r.position.x + 14, badge_y + badge_h * 0.68), String(meta["code"]), 14 if compact else 16, INK if is_b else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, 82.0)
			if compact:
				_txt(Vector2(r.position.x + 112, r.position.y + card_h * 0.64), "%s  ·  %s" % [String(meta["source"]), String(meta["text"])], 15, PAPER)
			else:
				_txt(Vector2(r.position.x + 114, r.position.y + 24), String(meta["source"]), 14, DIM)
				_txt(Vector2(r.position.x + 114, r.position.y + card_h - 14), String(meta["text"]), 16, PAPER)

	# Compare button & status
	var cmp_r := Rect2(172, 842, 240, 56)
	_hits["compare"] = cmp_r
	var can_cmp := sel_a != "" and sel_b != ""
	_box(cmp_r, CRIMSON if can_cmp else Color("2a3040"), GOLD if hover_id == "compare" and can_cmp else Color.TRANSPARENT, 12)
	_txt(Vector2(cmp_r.position.x, cmp_r.position.y + 37), "比对矛盾守则", 22, PAPER if can_cmp else DIM, CN, HORIZONTAL_ALIGNMENT_CENTER, cmp_r.size.x)
	if deduction_msg != "":
		draw_multiline_string(CN, Vector2(436, 862), deduction_msg, HORIZONTAL_ALIGNMENT_LEFT, 648.0, 17, 2, SPECTRAL if deduction_ok else GOLD)

	# Right panel: Resolved Contradictions
	_txt(Vector2(1118, 224), "已推演的真相（%d / %d）" % [resolved.size(), Codex.CONTRADICTIONS.size()], 23, SPECTRAL)
	for i in Codex.CONTRADICTIONS.size():
		var pair: Dictionary = Codex.CONTRADICTIONS[i]
		var done: bool = resolved.has(String(pair["id"]))
		var pr := Rect2(1116, 252 + i * 198, 632, 178)
		_box(pr, CARD if done else Color(0.04, 0.045, 0.07, 0.72), Color(SPECTRAL, 0.55) if done else Color(PAPER, 0.10), 14)
		if done:
			_txt(Vector2(pr.position.x + 24, pr.position.y + 42), "✓  " + String(pair["title"]), 24, SPECTRAL)
			draw_multiline_string(CN, Vector2(pr.position.x + 24, pr.position.y + 84), String(pair["truth"]), HORIZONTAL_ALIGNMENT_LEFT, pr.size.x - 48.0, 18, 4, PAPER)
		else:
			_txt(Vector2(pr.position.x + 24, pr.position.y + 46), "未解悖论  #%d" % (i + 1), 22, DIM)
			_txt(Vector2(pr.position.x + 24, pr.position.y + 92), "提示：在左侧比对来自 UV 字迹与 FM 播音的对立守则。", 17, Color("72808e"))


func _draw_gear_settings() -> void:
	var gentle: bool = bool(manager.store.data.get("gentle_horror", false))
	_txt(Vector2(174, 228), "惊悚强度与心理压迫设置", 24, GOLD)
	var sw := Rect2(172, 256, 760, 148)
	_hits["toggle_gentle"] = sw
	_box(sw, CARD_HOT if hover_id == "toggle_gentle" else CARD, SPECTRAL if gentle else CRIMSON, 16)
	var badge := "温和推理模式" if gentle else "完整惊悚体验"
	_box(Rect2(sw.position.x + 24, sw.position.y + 24, 152, 36), SPECTRAL if gentle else CRIMSON, Color.TRANSPARENT, 8)
	_txt(Vector2(sw.position.x + 24, sw.position.y + 49), badge, 19, INK if gentle else PAPER, CN, HORIZONTAL_ALIGNMENT_CENTER, 152.0)
	_txt(Vector2(sw.position.x + 196, sw.position.y + 50), "点击切换惊悚强度", 24, PAPER)
	var desc := "当前：保留心理压迫、规则推理与悬疑氛围，关闭强突脸惊吓并放宽追逐节奏。" if gentle else "当前：默认完整体验 —— 心理压迫 + 规则推理 + 关键章节强惊悚追逐与突脸惊吓。"
	draw_multiline_string(CN, Vector2(sw.position.x + 24, sw.position.y + 94), desc, HORIZONTAL_ALIGNMENT_LEFT, sw.size.x - 48.0, 18, 2, Color("d4dce2"))

	_txt(Vector2(174, 448), "三大核心调查工具速查", 24, PAPER)
	var tools_info: Array = [
		["1 / F", "双模式手电筒", "关闭 → 暖白照明 → UV 紫外（照射隐藏字迹与荧光脚印后按 E 查验）", VIOLET],
		["2 / R", "便携式 FM 收音机", "Q/E 或 ←/→ 调频（87.5–108.0 MHz），锁定信号自动解码并记录守则", GOLD],
		["3 / V", "旧相机幽影滤镜", "透视肉眼不可见的异常实体，左键 / 空格 按下快门拍摄取证", SPECTRAL],
	]
	for i in tools_info.size():
		var t: Array = tools_info[i]
		var tr := Rect2(172, 476 + i * 116, 760, 100)
		_box(tr, CARD, Color(t[3], 0.35), 14)
		_box(Rect2(tr.position.x + 22, tr.position.y + 28, 92, 44), t[3], Color.TRANSPARENT, 8)
		_txt(Vector2(tr.position.x + 22, tr.position.y + 58), String(t[0]), 21, INK, NUM, HORIZONTAL_ALIGNMENT_CENTER, 92.0)
		_txt(Vector2(tr.position.x + 134, tr.position.y + 42), String(t[1]), 23, PAPER)
		_txt(Vector2(tr.position.x + 134, tr.position.y + 74), String(t[2]), 16, DIM)

	# Right column: Radio quick-tune & investigation landmarks
	_txt(Vector2(990, 228), "快捷调频（已发现频道）", 24, GOLD)
	var tuned: Array = manager.store.data.get("frequencies_tuned", [])
	for i in Codex.FREQUENCIES.size():
		var f: Dictionary = Codex.FREQUENCIES[i]
		var fid: String = String(f["id"])
		var mhz: float = float(f["mhz"])
		var fr := Rect2(990, 256 + i * 78, 758, 66)
		var known: bool = tuned.has(fid)
		var h_id := "tune_%.1f" % mhz
		if known:
			_hits[h_id] = fr
		_box(fr, CARD_HOT if hover_id == h_id else CARD, GOLD if known else Color(PAPER, 0.12), 12)
		_txt(Vector2(fr.position.x + 22, fr.position.y + 42), String(f["label"]) if known else "未捕获频道  ·  ???.? MHz", 20, PAPER if known else DIM)
		_txt(Vector2(fr.end.x - 160, fr.position.y + 41), "立即收听" if known else "使用收音机搜寻", 17, GOLD if known else DIM, CN, HORIZONTAL_ALIGNMENT_RIGHT, 138.0)

	_txt(Vector2(990, 520), "调查地标（点击快速前往现场）", 24, SPECTRAL)
	for i in Codex.LANDMARK_HINTS.size():
		var lm: Dictionary = Codex.LANDMARK_HINTS[i]
		var mr := Rect2(990, 548 + i * 58, 758, 50)
		var mid := "mark_%d" % i
		_hits[mid] = mr
		_box(mr, CARD_HOT if hover_id == mid else CARD, SPECTRAL if hover_id == mid else Color(PAPER, 0.12), 10)
		_txt(Vector2(mr.position.x + 22, mr.position.y + 32), String(lm["name"]), 20, PAPER)
		_txt(Vector2(mr.end.x - 420, mr.position.y + 31), String(lm["tip"]), 16, SPECTRAL, CN, HORIZONTAL_ALIGNMENT_RIGHT, 398.0)
