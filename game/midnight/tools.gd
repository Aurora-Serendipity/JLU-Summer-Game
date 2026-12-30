extends Node3D
## 3 core investigation tools for 《吉大午夜怪谈 · 23:47 的清湖回响》:
## 1. Dual-mode Flashlight (warm white / UV purple revealing hidden clues)
## 2. Portable FM Radio (87.5..108.0 MHz tuner with live static/signal blend)
## 3. Spectral Camera Viewfinder (reveals & captures invisible-to-eye anomalies)
## Zero physics colliders on UV decals and spectral anomalies.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const Codex := preload("res://midnight/codex.gd")

const PAPER := Color("fff5e8")
const GOLD := Color("ffcc73")
const CRIMSON := Color("e05858")
const VIOLET := Color("b47bff")
const SPECTRAL := Color("6ef2ff")
const INK := Color("0a1017")
const GLASS := Color(0.035, 0.045, 0.075, 0.90)

var game
var manager

# Tool 1: Dual-mode flashlight
var flashlight_mode := 1  # 0=off, 1=warm, 2=UV
var _spot := SpotLight3D.new()
var _uv_root := Node3D.new()
var _uv_nodes: Dictionary = {}

# Tool 2: Portable FM Radio
var radio_open := false
var radio_freq := 88.5
var signal_strength := 0.0
var active_freq_id := ""
var active_transcript := ""
var _lock_timer := 0.0
var _static_player: AudioStreamPlayer
var _signal_player: AudioStreamPlayer

# Tool 3: Spectral Camera Viewfinder
var camera_open := false
var locked_spectral_id := ""
var _spectral_root := Node3D.new()
var _spectral_nodes: Dictionary = {}
var _flash_alpha := 0.0


func _ready() -> void:
	_spot.shadow_enabled = true
	_spot.spot_range = 38.0
	_spot.spot_attenuation = 1.1
	_spot.light_volumetric_fog_energy = 1.85
	add_child(_spot)
	add_child(_uv_root)
	add_child(_spectral_root)


func setup(g, mgr) -> void:
	game = g
	manager = mgr
	flashlight_mode = clampi(int(manager.store.data.get("flashlight_mode", 1)), 0, 2)
	radio_freq = clampf(float(manager.store.data.get("radio_freq", 88.5)), 87.5, 108.0)
	_apply_flashlight_style()
	_build_uv_clues()
	_build_spectral_marks()

	if DisplayServer.get_name() != "headless":
		_static_player = AudioStreamPlayer.new()
		var st_stream := preload("res://sound/radio_static.ogg") as AudioStreamOggVorbis
		if st_stream:
			st_stream.loop = true
		_static_player.stream = st_stream
		_static_player.volume_db = -60.0
		add_child(_static_player)

		_signal_player = AudioStreamPlayer.new()
		var sg_stream := preload("res://sound/radio_signal.ogg") as AudioStreamOggVorbis
		if sg_stream:
			sg_stream.loop = true
		_signal_player.stream = sg_stream
		_signal_player.volume_db = -60.0
		add_child(_signal_player)


func _make_unshaded(col: Color, double_sided := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _build_uv_clues() -> void:
	for c in _uv_root.get_children():
		c.queue_free()
	_uv_nodes.clear()

	for item in Codex.UV_CLUES:
		var id: String = String(item["id"])
		var a2: Vector2 = item["at"]
		var base := Vector3(a2.x, 0.0, -a2.y)
		base.y = game.town.level(base) + 0.04

		var group := Node3D.new()
		group.position = base
		_uv_root.add_child(group)

		var mats: Array[StandardMaterial3D] = []
		# Glowing UV ground sigil + footprint trail + upright notice plaque
		var pad_mat := _make_unshaded(Color(0.68, 0.34, 1.0, 0.0), true)
		mats.append(pad_mat)
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.72
		tm.outer_radius = 0.88
		ring.mesh = tm
		ring.material_override = pad_mat
		ring.position.y = 0.02
		ring.scale = Vector3(1.0, 0.12, 1.0)
		group.add_child(ring)

		for i in 4:
			var fp_mat := _make_unshaded(Color(0.75, 0.45, 1.0, 0.0), true)
			mats.append(fp_mat)
			var fp := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.12
			sm.height = 0.04
			fp.mesh = sm
			fp.material_override = fp_mat
			fp.position = Vector3((-0.18 if i % 2 == 0 else 0.18), 0.03, -0.9 + float(i) * 0.58)
			fp.scale = Vector3(0.72, 1.0, 1.55)
			group.add_child(fp)

		var board_mat := _make_unshaded(Color(0.55, 0.28, 0.95, 0.0), true)
		mats.append(board_mat)
		var card := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.35, 0.78, 0.03)
		card.mesh = bm
		card.material_override = board_mat
		card.position = Vector3(0.0, 1.18, 0.0)
		group.add_child(card)

		var lbl := Label3D.new()
		lbl.font = CN
		lbl.font_size = 36
		lbl.pixel_size = 0.0038
		lbl.outline_size = 6
		lbl.modulate = Color(0.84, 0.66, 1.0, 0.0)
		lbl.outline_modulate = Color(0.10, 0.02, 0.20, 0.0)
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0.0, 1.88, 0.0)
		lbl.text = String(item["title"]) + "\n[UV 痕迹]"
		lbl.visibility_range_end = 22.0
		group.add_child(lbl)

		_uv_nodes[id] = {"root": group, "pos": base, "mats": mats, "label": lbl, "vis": 0.0}


func _build_spectral_marks() -> void:
	for c in _spectral_root.get_children():
		c.queue_free()
	_spectral_nodes.clear()

	for spec in Codex.SPECTRAL_MARKS:
		var id: String = String(spec["id"])
		var a2: Vector2 = spec["at"]
		var pos := Vector3(a2.x, 0.0, -a2.y)
		pos.y = maxf(game.town.level(pos), 0.0) + float(spec["height"])

		var group := Node3D.new()
		group.position = pos
		_spectral_root.add_child(group)

		var kind: String = String(spec["kind"])
		var glow_mat := _make_unshaded(Color(0.42, 0.94, 1.0, 0.72), true)
		var violet_mat := _make_unshaded(Color(0.72, 0.42, 1.0, 0.52), true)

		if kind == "clock":
			var ring := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 1.65
			tm.outer_radius = 1.92
			ring.mesh = tm
			ring.material_override = glow_mat
			ring.rotation.x = PI * 0.5
			group.add_child(ring)
			var num := Label3D.new()
			num.font = NUM
			num.font_size = 110
			num.pixel_size = 0.015
			num.outline_size = 10
			num.modulate = SPECTRAL
			num.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			num.text = "23:47"
			group.add_child(num)
		elif kind == "tower":
			var mast := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.15
			cm.bottom_radius = 0.14
			cm.height = 8.5
			mast.mesh = cm
			mast.material_override = glow_mat
			group.add_child(mast)
			var halo := MeshInstance3D.new()
			var hm := TorusMesh.new()
			hm.inner_radius = 2.0
			hm.outer_radius = 2.25
			halo.mesh = hm
			halo.material_override = violet_mat
			halo.position.y = -2.2
			group.add_child(halo)
		else:
			var body := MeshInstance3D.new()
			var bm := CapsuleMesh.new()
			bm.radius = 0.42
			bm.height = 2.15
			body.mesh = bm
			body.material_override = violet_mat
			group.add_child(body)
			var lantern := MeshInstance3D.new()
			var lm := SphereMesh.new()
			lm.radius = 0.24
			lm.height = 0.48
			lantern.mesh = lm
			lantern.material_override = _make_unshaded(Color(1.0, 0.85, 0.45, 0.92), true)
			lantern.position = Vector3(0.55, 0.18, 0.0)
			group.add_child(lantern)

		group.visible = false
		_spectral_nodes[id] = {"root": group, "pos": pos}


func _apply_flashlight_style() -> void:
	_spot.visible = flashlight_mode > 0
	if flashlight_mode == 1:
		_spot.light_color = Color("ffe5bc")
		_spot.light_energy = 5.8
		_spot.spot_angle = 28.0
	elif flashlight_mode == 2:
		_spot.light_color = Color("9652ff")
		_spot.light_energy = 6.8
		_spot.spot_angle = 24.0


func cycle_flashlight() -> void:
	flashlight_mode = (flashlight_mode + 1) % 3
	_apply_flashlight_style()
	manager.store.data["flashlight_mode"] = flashlight_mode
	manager.store.save()
	manager.play_sfx("flashlight_click", 1.0 + float(flashlight_mode) * 0.08, -10.0)
	var names := ["关闭", "暖白照明", "UV 紫外（可显现隐藏字迹）"]
	game.inform("手电筒  ·  " + names[flashlight_mode])


func toggle_radio() -> void:
	radio_open = not radio_open
	if radio_open:
		if camera_open:
			camera_open = false
		_start_radio_audio()
		_evaluate_radio()
		game.inform("FM 收音机已开启  ·  Q/E 或 ←/→ 调频")
	else:
		_stop_radio_audio()
		manager.store.data["radio_freq"] = radio_freq
		manager.store.save()
		game.inform("已收起 FM 收音机")


func _start_radio_audio() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _static_player and not _static_player.playing:
		_static_player.play()
	if _signal_player and not _signal_player.playing:
		_signal_player.play()


func _stop_radio_audio() -> void:
	if _static_player:
		_static_player.stop()
	if _signal_player:
		_signal_player.stop()


func tune_radio(delta_mhz: float) -> void:
	radio_freq = clampf(snappedf(radio_freq + delta_mhz, 0.1), 87.5, 108.0)
	_evaluate_radio()


func set_radio_freq(mhz: float) -> void:
	radio_freq = clampf(snappedf(mhz, 0.1), 87.5, 108.0)
	_evaluate_radio()


func _evaluate_radio() -> void:
	var best_strength := 0.0
	var best_item: Dictionary = {}
	var p2 := Vector2(game.avatar.position.x, -game.avatar.position.z)
	for item in Codex.FREQUENCIES:
		var target_mhz: float = float(item["mhz"])
		var diff: float = absf(radio_freq - target_mhz)
		if diff > 0.65:
			continue
		var s: float = clampf(1.0 - diff / 0.65, 0.0, 1.0)
		var dist: float = p2.distance_to(item["anchor"])
		var dist_boost: float = 0.22 if dist < 60.0 else (0.10 if dist < 240.0 else 0.0)
		s = clampf(s * (0.85 + dist_boost), 0.0, 1.0)
		if s > best_strength:
			best_strength = s
			best_item = item
	signal_strength = best_strength
	if best_strength >= 0.45 and not best_item.is_empty():
		active_freq_id = String(best_item["id"])
		active_transcript = String(best_item["transcript"]) if best_strength >= 0.72 else "……微弱载波……请继续微调频段……"
	else:
		active_freq_id = ""
		active_transcript = ""


func toggle_camera() -> void:
	camera_open = not camera_open
	if camera_open:
		if radio_open:
			radio_open = false
			_stop_radio_audio()
		game.inform("旧相机幽影滤镜已举起  ·  左键 / 空格 拍摄异常")
	else:
		game.inform("已放下幽影相机")


func capture_spectral() -> bool:
	if not camera_open:
		return false
	_flash_alpha = 0.78
	manager.play_sfx("shutter_spectral", 1.0, -9.0)
	if locked_spectral_id == "":
		game.inform("快门已按下  ·  取景框内未检测到幽影异常")
		return false
	var spec: Dictionary = Codex.spectral_by_id(locked_spectral_id)
	var is_new_spec: bool = manager.store.record_spectral(locked_spectral_id)
	var is_new_clue: bool = manager.store.add_clue(String(spec["clue"]))
	if is_new_spec or is_new_clue:
		game.inform("拍到幽影异常！已收录线索「%s」" % String(spec["title"]))
	else:
		game.inform("已拍摄「%s」（线索已归档）" % String(spec["title"]))
	return true


func nearby_uv_clue() -> String:
	if flashlight_mode != 2 or camera_open:
		return ""
	var p: Vector3 = game.avatar.position
	var best_id := ""
	var best_d := 5.5
	for id in _uv_nodes:
		var node: Dictionary = _uv_nodes[id]
		if float(node["vis"]) < 0.35:
			continue
		var d: float = p.distance_to(node["pos"])
		if d < best_d:
			best_d = d
			best_id = id
	return best_id


func inspect_uv_clue(id: String) -> bool:
	var item: Dictionary = Codex.uv_by_id(id)
	if item.is_empty():
		return false
	var c_new: bool = manager.store.add_clue(String(item["clue"]))
	var r_new: bool = manager.store.add_rule(String(item["rule"]))
	manager.play_sfx("page_turn", 0.92, -10.0)
	if c_new or r_new:
		game.inform("记录紫外线索「%s」 · 已写入守则手册" % String(item["title"]))
	else:
		game.inform(String(item["note"]))
	return true


func tick(dt: float) -> void:
	_flash_alpha = maxf(0.0, _flash_alpha - dt * 2.2)

	# Keep SpotLight3D locked smoothly to player's camera view
	_spot.global_transform = game.cam.global_transform
	var cam_pos: Vector3 = game.cam.global_position
	var cam_fwd: Vector3 = -game.cam.global_basis.z.normalized()

	# Update UV clue visibility based on UV cone illumination
	for id in _uv_nodes:
		var entry: Dictionary = _uv_nodes[id]
		var pos: Vector3 = entry["pos"] + Vector3.UP * 0.7
		var to_clue: Vector3 = pos - cam_pos
		var dist: float = to_clue.length()
		var target_vis := 0.0
		if flashlight_mode == 2 and dist < 16.0 and dist > 0.2:
			var dot: float = cam_fwd.dot(to_clue / dist)
			if dot > 0.85:
				target_vis = clampf((dot - 0.85) / 0.12, 0.0, 1.0) * clampf(1.0 - (dist - 8.0) / 8.0, 0.25, 1.0)
		var vis: float = lerpf(float(entry["vis"]), target_vis, 1.0 - exp(-dt * 9.0))
		entry["vis"] = vis
		var mats: Array = entry["mats"]
		for m in mats:
			(m as StandardMaterial3D).albedo_color.a = vis * 0.72
		var lbl: Label3D = entry["label"]
		lbl.modulate.a = vis
		lbl.outline_modulate.a = vis * 0.85

	# Update spectral anomalies (visible ONLY when looking through viewfinder)
	locked_spectral_id = ""
	var best_dot := 0.88
	for id in _spectral_nodes:
		var entry: Dictionary = _spectral_nodes[id]
		var root_n: Node3D = entry["root"]
		root_n.visible = camera_open
		if camera_open:
			var pos: Vector3 = entry["pos"]
			root_n.position.y = pos.y + sin(game.clock * 1.8 + pos.x) * 0.18
			var to_a: Vector3 = root_n.position - cam_pos
			var dist: float = to_a.length()
			if dist < 65.0 and dist > 0.5:
				var dot: float = cam_fwd.dot(to_a / dist)
				if dot > best_dot:
					best_dot = dot
					locked_spectral_id = id

	# Update FM radio audio mix & auto-decode on strong lock
	if radio_open:
		_evaluate_radio()
		if DisplayServer.get_name() != "headless":
			if _static_player:
				_static_player.volume_db = lerpf(-13.0, -34.0, signal_strength)
			if _signal_player:
				_signal_player.volume_db = lerpf(-52.0, -11.0, signal_strength)
		if signal_strength >= 0.78 and active_freq_id != "":
			_lock_timer += dt
			if _lock_timer >= 0.55:
				_lock_timer = 0.0
				var freq_item: Dictionary = Codex.freq_by_id(active_freq_id)
				if not freq_item.is_empty():
					var nf: bool = manager.store.record_frequency(active_freq_id)
					var nc: bool = manager.store.add_clue(String(freq_item["clue"]))
					var nr: bool = manager.store.add_rule(String(freq_item["rule"]))
					if nf or nc or nr:
						manager.play_sfx("page_turn", 0.88, -10.0)
						game.inform("捕获神秘播音 %s · 线索与守则已记录" % String(freq_item["label"]))
		else:
			_lock_timer = 0.0


func draw_overlays(canvas: Control) -> void:
	var w: float = canvas.size.x
	var h: float = canvas.size.y

	if camera_open:
		_draw_viewfinder(canvas, w, h)
	if radio_open:
		_draw_radio_hud(canvas, w, h)
	if _flash_alpha > 0.01:
		canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.84, 0.96, 1.0, _flash_alpha))


func _draw_viewfinder(canvas: Control, w: float, h: float) -> void:
	# Cold cyan-violet film tint & vignette borders
	canvas.draw_rect(Rect2(0, 0, w, h), Color(0.06, 0.14, 0.22, 0.22))
	var bar_h: float = h * 0.08
	canvas.draw_rect(Rect2(0, 0, w, bar_h), Color(0, 0, 0, 0.62))
	canvas.draw_rect(Rect2(0, h - bar_h, w, bar_h), Color(0, 0, 0, 0.62))

	# Corner brackets
	var pad_x: float = w * 0.10
	var pad_y: float = h * 0.12
	var len_b := 48.0
	var col := SPECTRAL if locked_spectral_id != "" else Color(PAPER, 0.72)
	for corner in [
		[Vector2(pad_x, pad_y), Vector2(1, 0), Vector2(0, 1)],
		[Vector2(w - pad_x, pad_y), Vector2(-1, 0), Vector2(0, 1)],
		[Vector2(pad_x, h - pad_y), Vector2(1, 0), Vector2(0, -1)],
		[Vector2(w - pad_x, h - pad_y), Vector2(-1, 0), Vector2(0, -1)],
	]:
		var cp: Vector2 = corner[0]
		canvas.draw_line(cp, cp + (corner[1] as Vector2) * len_b, col, 2.5)
		canvas.draw_line(cp, cp + (corner[2] as Vector2) * len_b, col, 2.5)

	# Center focus reticle
	var cx: float = w * 0.5
	var cy: float = h * 0.5
	canvas.draw_arc(Vector2(cx, cy), 46.0, 0.0, TAU, 48, col, 2.0, true)
	canvas.draw_line(Vector2(cx - 18, cy), Vector2(cx + 18, cy), col, 1.5)
	canvas.draw_line(Vector2(cx, cy - 18), Vector2(cx, cy + 18), col, 1.5)

	canvas.draw_circle(Vector2(42, bar_h * 0.5), 6.0, CRIMSON)
	canvas.draw_string(NUM, Vector2(58, bar_h * 0.5 + 8), "REC  ·  23:47  ·  SPECTRAL FILTER  ·  ISO 3200", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, PAPER)
	var status := "已锁定幽影异常！左键 / 空格 拍摄" if locked_spectral_id != "" else "缓慢环视寻找肉眼不可见的幽影  ·  V / Esc 放下"
	canvas.draw_string(CN, Vector2(0, h - bar_h * 0.5 + 7), status, HORIZONTAL_ALIGNMENT_CENTER, w, 20, SPECTRAL if locked_spectral_id != "" else PAPER)


func _draw_radio_hud(canvas: Control, w: float, h: float) -> void:
	var panel := Rect2(w - 470.0, h - 328.0, 434.0, 178.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = GLASS
	sb.set_corner_radius_all(14)
	sb.border_color = GOLD if signal_strength >= 0.72 else Color(PAPER, 0.25)
	sb.set_border_width_all(2 if signal_strength >= 0.72 else 1)
	canvas.draw_style_box(sb, panel)

	canvas.draw_string(CN, Vector2(panel.position.x + 20, panel.position.y + 30), "便携式 FM 收音机", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, GOLD)
	canvas.draw_string(NUM, Vector2(panel.end.x - 160, panel.position.y + 34), "%.1f MHz" % radio_freq, HORIZONTAL_ALIGNMENT_RIGHT, 140.0, 28, SPECTRAL if signal_strength >= 0.72 else PAPER)

	# Analog dial track (87.5 .. 108.0)
	var dial := Rect2(panel.position.x + 20, panel.position.y + 48, panel.size.x - 40, 28)
	canvas.draw_rect(dial, Color(0.08, 0.11, 0.15, 0.96))
	for i in 11:
		var tx: float = dial.position.x + dial.size.x * (float(i) / 10.0)
		canvas.draw_line(Vector2(tx, dial.end.y - 10), Vector2(tx, dial.end.y), Color(PAPER, 0.45), 1.5)
	for item in Codex.FREQUENCIES:
		var fx: float = dial.position.x + dial.size.x * ((float(item["mhz"]) - 87.5) / 20.5)
		canvas.draw_circle(Vector2(fx, dial.position.y + 8), 3.0, Color(GOLD, 0.55))
	var nx: float = dial.position.x + dial.size.x * ((radio_freq - 87.5) / 20.5)
	canvas.draw_line(Vector2(nx, dial.position.y), Vector2(nx, dial.end.y), CRIMSON, 3.0)

	# Signal strength bar
	var sbar := Rect2(panel.position.x + 20, panel.position.y + 88, 120, 10)
	canvas.draw_rect(sbar, Color(0.10, 0.14, 0.18, 0.95))
	canvas.draw_rect(Rect2(sbar.position, Vector2(sbar.size.x * signal_strength, sbar.size.y)), SPECTRAL if signal_strength >= 0.72 else GOLD)
	canvas.draw_string(CN, Vector2(sbar.end.x + 12, sbar.position.y + 10), "Q/E 微调 · Shift 快调 · R/Esc 收起", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("a8b8c0"))

	# Transcript line
	var tr_txt: String = active_transcript if active_transcript != "" else "滋……沙沙……（尝试调至 94.7 / 101.3 / 106.5 附近）"
	canvas.draw_multiline_string(CN, Vector2(panel.position.x + 20, panel.position.y + 124), tr_txt, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 40, 16, 2, SPECTRAL if signal_strength >= 0.72 else Color("b4c0c4"))
