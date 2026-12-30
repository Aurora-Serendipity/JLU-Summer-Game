extends Node3D
## Indoor horror controller for the 4 pure-Python JIR3 Midnight rooms:
## - Dual-mode SpotLight3D flashlight (Off / Warm White / UV Purple)
## - Indoor evidence inspection (radio_studio, archive_b1, lab_b1)
## - Exit-8 style anomaly loop engine (loop_hall, 8 toggleable anomalies, 4/4 to clear)
## Zero physics colliders on anomaly meshes and evidence markers.

const Store := preload("res://midnight/store.gd")
const Codex := preload("res://midnight/codex.gd")
const Story := preload("res://midnight/story.gd")
const Stalker := preload("res://midnight/stalker.gd")
const EndingUI := preload("res://midnight/ending.gd")
const Bindings := preload("res://ui/bindings.gd")
const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")

const PAPER := Color("fff5e8")
const GOLD := Color("ffcc73")
const CRIMSON := Color("e05858")
const VIOLET := Color("b47bff")
const SPECTRAL := Color("6ef2ff")
const GLASS := Color(0.032, 0.038, 0.062, 0.88)

const ROOM_EVIDENCE := {
	"radio_studio": {
		"pos": Vector3(0.0, 1.05, -0.2),
		"title": "查验 1998 备用磁带机",
		"clue": "clue_studio_tape",
		"rule": "rule_studio_note",
		"toast": "磁带机里录着 1998 年暴雨夜最后一次值班播音：『不要相信湖面传来的回响』",
	},
	"archive_b1": {
		"pos": Vector3(0.0, 1.05, -7.2),
		"title": "查验 B1 书库旧值班日志",
		"clue": "clue_archive_log",
		"rule": "rule_archive_b1_note",
		"toast": "值班日志写明：『B1 的应急红灯是安全信标，若听见滑轨移动请往北端控制台看』",
	},
	"lab_b1": {
		"pos": Vector3(0.0, 0.92, -3.15),
		"title": "查验声学共振控制台",
		"clue": "clue_lab_resonator",
		"rule": "rule_lab_note",
		"toast": "共振仪参数锁死在 94.7 MHz / Δt = 23:47——这是重播清湖回声的源头装置。",
	},
}

const ANOMALY_IDS := [
	"clock_backwards",
	"wrong_plaque",
	"shadow_figure",
	"red_exit_flood",
	"duplicated_poster",
	"tilted_hydrant",
	"floor_footprints",
	"floating_chair",
]

const ANOMALY_NAMES := {
	"clock_backwards": "倒走挂钟 74:32",
	"wrong_plaque": "异变门牌 2347",
	"shadow_figure": "走廊黑影人",
	"red_exit_flood": "血红出口洪光",
	"duplicated_poster": "重复警告海报",
	"tilted_hydrant": "渗液歪斜消火栓",
	"floor_footprints": "荧光湿脚印",
	"floating_chair": "浮空旋转课桌椅",
}

var room
var store = Store.new()
var stalker
var ending_ui
var overlay := Control.new()
var _spot := SpotLight3D.new()
var flashlight_mode := 1  # 0=off, 1=warm, 2=UV
var _click_player: AudioStreamPlayer
var _chime_player: AudioStreamPlayer
var _radio_amb_player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()

# Indoor evidence marker
var _ev_marker: Node3D
var _ev_collected := false

# Exit-8 anomaly loop state (loop_hall only)
var is_loop_hall := false
var loop_progress := 0
var loop_cleared := false
var active_anomaly := "none"
var anomalies_seen: Array[String] = []
var _anomaly_nodes: Dictionary = {}
var _passed_mid := false
var _reset_cd := 0.0
var _floating_group: Node3D
var _shadow_group: Node3D
var _anim_t := 0.0


func _ready() -> void:
	_rng.randomize()
	_spot.shadow_enabled = true
	_spot.spot_range = 28.0
	_spot.spot_attenuation = 1.05
	add_child(_spot)


func setup(r, canvas_layer: CanvasLayer) -> void:
	room = r
	store.setup()
	flashlight_mode = clampi(int(store.data.get("flashlight_mode", 1)), 0, 2)
	_apply_flashlight()

	var room_id: String = String(room.site[0])
	store.mark_room_visited(room_id)
	loop_cleared = bool(store.data.get("loop_cleared", false))
	var saved_seen: Array = store.data.get("anomalies_seen", [])
	for item in saved_seen:
		var s: String = String(item)
		if not anomalies_seen.has(s):
			anomalies_seen.append(s)

	if DisplayServer.get_name() != "headless":
		_click_player = AudioStreamPlayer.new()
		_click_player.stream = preload("res://sound/flashlight_click.ogg")
		_click_player.volume_db = -10.0
		add_child(_click_player)

		_chime_player = AudioStreamPlayer.new()
		_chime_player.stream = preload("res://sound/page_turn.ogg")
		_chime_player.volume_db = -10.0
		add_child(_chime_player)

		if room_id == "radio_studio":
			_radio_amb_player = AudioStreamPlayer.new()
			var r_stream := preload("res://sound/radio_broadcast_947.ogg") as AudioStreamOggVorbis
			if r_stream:
				r_stream.loop = true
			_radio_amb_player.stream = r_stream
			_radio_amb_player.volume_db = -20.0
			add_child(_radio_amb_player)
			_radio_amb_player.play()

	stalker = Stalker.new()
	add_child(stalker)
	stalker.setup(store)

	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	canvas_layer.add_child(overlay)

	ending_ui = EndingUI.new()
	ending_ui.choice_made.connect(_on_ending_chosen)
	ending_ui.continue_roam.connect(_on_ending_continue_roam)
	ending_ui.replay_requested.connect(func(): ending_ui.open_choice(store.data))
	ending_ui.return_to_title.connect(func(): room.return_to_title.emit())
	canvas_layer.add_child(ending_ui)

	store.set_chapter(Story.evaluate_chapter(store.data))

	if ROOM_EVIDENCE.has(room_id):
		_build_evidence_marker(ROOM_EVIDENCE[room_id])

	if room_id == "loop_hall":
		is_loop_hall = true
		_build_loop_anomalies()
		_apply_anomaly("none" if loop_cleared else "none")
		room.notice = "异常循环走廊：无异常向前走（北门），发现异常立刻回头（南门）"
		room.notice_time = 3.2
	else:
		room.notice = "1/F 切换暖白/UV手电  ·  靠近发光证据按 E 查验  ·  M 返回校园"
		room.notice_time = 2.8


func _play(player: AudioStreamPlayer) -> void:
	if player and DisplayServer.get_name() != "headless":
		player.play()


func _make_unshaded(col: Color, double_sided := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _apply_flashlight() -> void:
	_spot.visible = flashlight_mode > 0
	if flashlight_mode == 1:
		_spot.light_color = Color("ffe5bc")
		_spot.light_energy = 6.2
		_spot.spot_angle = 32.0
		_spot.spot_range = 32.0
	elif flashlight_mode == 2:
		_spot.light_color = Color("9652ff")
		_spot.light_energy = 6.8
		_spot.spot_angle = 27.0
		_spot.spot_range = 28.0


func cycle_flashlight() -> void:
	flashlight_mode = (flashlight_mode + 1) % 3
	_apply_flashlight()
	store.data["flashlight_mode"] = flashlight_mode
	store.save()
	_play(_click_player)
	var names := ["关闭", "暖白照明", "UV 紫外"]
	room.notice = "手电筒  ·  " + names[flashlight_mode]
	room.notice_time = 1.6


func _build_evidence_marker(spec: Dictionary) -> void:
	var node := Node3D.new()
	node.position = spec["pos"]
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.30
	ring.mesh = tm
	ring.material_override = _make_unshaded(Color(0.45, 0.94, 1.0, 0.85), true)
	node.add_child(ring)

	var orb := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.085
	sm.height = 0.17
	orb.mesh = sm
	orb.material_override = _make_unshaded(Color(0.75, 0.50, 1.0, 0.9), true)
	orb.position.y = 0.12
	node.add_child(orb)

	var lbl := Label3D.new()
	lbl.font = CN
	lbl.font_size = 34
	lbl.pixel_size = 0.0032
	lbl.outline_size = 6
	lbl.modulate = SPECTRAL
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position.y = 0.48
	lbl.text = "E " + String(spec["title"])
	node.add_child(lbl)

	add_child(node)
	_ev_marker = node


func nearby_evidence() -> String:
	var room_id: String = String(room.site[0])
	if not ROOM_EVIDENCE.has(room_id):
		return ""
	var ev_pos: Vector3 = ROOM_EVIDENCE[room_id]["pos"]
	var p: Vector3 = room.avatar.position
	if Vector2(p.x - ev_pos.x, p.z - ev_pos.z).length() <= 2.6:
		return room_id
	return ""


func open_resonator_choice() -> void:
	if stalker != null and stalker.active:
		stalker.stop_chase(true)
	ending_ui.open_choice(store.data)


func _on_ending_chosen(ending_id: String) -> void:
	if stalker != null and stalker.active:
		stalker.stop_chase(true)
	store.unlock_ending(ending_id)
	ending_ui.open_ending(ending_id, store.data)


func _on_ending_continue_roam() -> void:
	if room != null and not room.checking and room.get_window().has_focus():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func inspect_evidence() -> bool:
	var room_id: String = nearby_evidence()
	if room_id == "":
		return false
	var spec: Dictionary = ROOM_EVIDENCE[room_id]
	var already_had: bool = (store.data.get("clues", []) as Array).has(String(spec["clue"]))
	if room_id == "lab_b1" and already_had and (stalker == null or not stalker.active):
		open_resonator_choice()
		return true

	store.add_clue(String(spec["clue"]))
	store.add_rule(String(spec["rule"]))
	_ev_collected = true
	_play(_chime_player)
	store.set_chapter(Story.evaluate_chapter(store.data))

	var encs: Array = store.data.get("encounters_cleared", [])
	if room_id == "archive_b1" and not encs.has("archive_stalker") and stalker != null and not stalker.active:
		stalker.start_chase(Vector3(0.0, 0.0, -8.3), Vector3(0.0, 0.0, 7.6), "archive_stalker", true, 3.45, 1.95)
		room.notice = "书库深处滑轨骤响，黑影逼近！快撤向南门或用手电照射逼退！"
		room.notice_time = 4.2
	elif room_id == "lab_b1" and not already_had and not encs.has("lab_climax") and stalker != null and not stalker.active:
		stalker.start_chase(Vector3(3.6, 0.0, -5.8), Vector3(0.0, 0.0, 5.6), "lab_climax", true, 3.55, 2.0)
		room.notice = "共振台启动瞬间，黑影从仪器后现身！甩开或照射逼退后再次按 E 抉择结局！"
		room.notice_time = 4.5
	else:
		room.notice = String(spec["toast"])
		room.notice_time = 3.8
	return true


func _build_loop_anomalies() -> void:
	for id in ANOMALY_IDS:
		var g := Node3D.new()
		g.visible = false
		add_child(g)
		_anomaly_nodes[id] = g

	# 1. clock_backwards: crimson glowing reversed clock 74:32 on West wall
	var g1: Node3D = _anomaly_nodes["clock_backwards"]
	var back_c := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.42
	cm.bottom_radius = 0.42
	cm.height = 0.08
	back_c.mesh = cm
	back_c.material_override = _make_unshaded(Color(0.55, 0.06, 0.08, 0.92), true)
	back_c.position = Vector3(-2.60, 2.38, 0.0)
	back_c.rotation.z = math_half_pi()
	g1.add_child(back_c)
	var lbl1 := Label3D.new()
	lbl1.font = NUM
	lbl1.font_size = 72
	lbl1.pixel_size = 0.0045
	lbl1.modulate = Color("ff4444")
	lbl1.position = Vector3(-2.52, 2.38, 0.0)
	lbl1.rotation.y = PI * 0.5
	lbl1.text = "74:32"
	g1.add_child(lbl1)

	# 2. wrong_plaque: glowing violet 2347 covering 3102
	var g2: Node3D = _anomaly_nodes["wrong_plaque"]
	var p2 := MeshInstance3D.new()
	var b2 := BoxMesh.new()
	b2.size = Vector3(0.06, 0.42, 1.05)
	p2.mesh = b2
	p2.material_override = _make_unshaded(Color(0.45, 0.14, 0.72, 0.92), true)
	p2.position = Vector3(-2.56, 2.48, -4.0)
	g2.add_child(p2)
	var lbl2 := Label3D.new()
	lbl2.font = NUM
	lbl2.font_size = 76
	lbl2.pixel_size = 0.0042
	lbl2.modulate = Color("f0d6ff")
	lbl2.position = Vector3(-2.51, 2.48, -4.0)
	lbl2.rotation.y = PI * 0.5
	lbl2.text = "2347"
	g2.add_child(lbl2)

	# 3. shadow_figure: tall silhouette at z = -11.5 with glowing eyes
	var g3: Node3D = _anomaly_nodes["shadow_figure"]
	_shadow_group = Node3D.new()
	_shadow_group.position = Vector3(0.0, 0.0, -11.5)
	var body3 := MeshInstance3D.new()
	var cap3 := CapsuleMesh.new()
	cap3.radius = 0.34
	cap3.height = 2.35
	body3.mesh = cap3
	var dark_mat := StandardMaterial3D.new()
	dark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark_mat.albedo_color = Color("05060a")
	body3.material_override = dark_mat
	body3.position.y = 1.18
	_shadow_group.add_child(body3)
	for sx in [-0.10, 0.10]:
		var eye := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.036
		sm.height = 0.072
		eye.mesh = sm
		eye.material_override = _make_unshaded(Color("ffecec"), true)
		eye.position = Vector3(sx, 2.02, 0.30)
		_shadow_group.add_child(eye)
	g3.add_child(_shadow_group)

	# 4. red_exit_flood: upside-down glowing crimson sign (room.light floods red)
	var g4: Node3D = _anomaly_nodes["red_exit_flood"]
	var sign4 := Label3D.new()
	sign4.font = CN
	sign4.font_size = 64
	sign4.pixel_size = 0.0062
	sign4.modulate = Color("ff3b3b")
	sign4.position = Vector3(0.0, 2.75, -14.8)
	sign4.rotation.z = PI
	sign4.text = "口出全安"
	g4.add_child(sign4)

	# 5. duplicated_poster: 5 eerie red posters along East wall
	var g5: Node3D = _anomaly_nodes["duplicated_poster"]
	for i in 5:
		var pz: float = -7.0 + float(i) * 1.5
		var card5 := MeshInstance3D.new()
		var bm5 := BoxMesh.new()
		bm5.size = Vector3(0.04, 0.92, 0.68)
		card5.mesh = bm5
		card5.material_override = _make_unshaded(Color(0.55, 0.08, 0.10, 0.94), true)
		card5.position = Vector3(2.58, 1.68, pz)
		g5.add_child(card5)
		var l5 := Label3D.new()
		l5.font = CN
		l5.font_size = 44
		l5.pixel_size = 0.0038
		l5.modulate = PAPER
		l5.position = Vector3(2.54, 1.68, pz)
		l5.rotation.y = -PI * 0.5
		l5.text = "不要\n回头"
		g5.add_child(l5)

	# 6. tilted_hydrant: tilted crimson frame & glowing UV drips at West wall z = 4.0
	var g6: Node3D = _anomaly_nodes["tilted_hydrant"]
	var frame6 := MeshInstance3D.new()
	var bm6 := BoxMesh.new()
	bm6.size = Vector3(0.18, 0.95, 0.72)
	frame6.mesh = bm6
	frame6.material_override = _make_unshaded(Color(0.88, 0.15, 0.18, 0.92), true)
	frame6.position = Vector3(-2.46, 1.25, 4.0)
	frame6.rotation.x = 0.36
	g6.add_child(frame6)
	for i in 4:
		var puddle := MeshInstance3D.new()
		var sm6 := SphereMesh.new()
		sm6.radius = 0.22
		sm6.height = 0.04
		puddle.mesh = sm6
		puddle.material_override = _make_unshaded(Color(0.75, 0.32, 1.0, 0.78), true)
		puddle.position = Vector3(-1.95 + float(i) * 0.24, 0.03, 3.6 + float(i) * 0.32)
		g6.add_child(puddle)

	# 7. floor_footprints: glowing cyan-violet wet footprints along center corridor
	var g7: Node3D = _anomaly_nodes["floor_footprints"]
	for i in 8:
		var fp := MeshInstance3D.new()
		var sm7 := SphereMesh.new()
		sm7.radius = 0.14
		sm7.height = 0.04
		fp.mesh = sm7
		fp.material_override = _make_unshaded(Color(0.45, 0.95, 1.0, 0.85), true)
		fp.position = Vector3((-0.24 if i % 2 == 0 else 0.24), 0.03, -8.0 + float(i) * 2.0)
		fp.scale = Vector3(0.72, 1.0, 1.65)
		g7.add_child(fp)

	# 8. floating_chair: hovering slowly rotating wooden desk & chair
	var g8: Node3D = _anomaly_nodes["floating_chair"]
	_floating_group = Node3D.new()
	_floating_group.position = Vector3(0.0, 1.55, -2.5)
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color("9a6a42")
	wood_mat.emission_enabled = true
	wood_mat.emission = Color("442a18")
	var desk := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(1.15, 0.08, 0.65)
	desk.mesh = dm
	desk.material_override = wood_mat
	_floating_group.add_child(desk)
	var seat := MeshInstance3D.new()
	var sm8 := BoxMesh.new()
	sm8.size = Vector3(0.48, 0.08, 0.46)
	seat.mesh = sm8
	seat.material_override = wood_mat
	seat.position = Vector3(0.0, -0.35, 0.55)
	_floating_group.add_child(seat)
	var back8 := MeshInstance3D.new()
	var bm8 := BoxMesh.new()
	bm8.size = Vector3(0.48, 0.52, 0.06)
	back8.mesh = bm8
	back8.material_override = wood_mat
	back8.position = Vector3(0.0, -0.08, 0.78)
	_floating_group.add_child(back8)
	g8.add_child(_floating_group)


func math_half_pi() -> float:
	return PI * 0.5


func force_anomaly(id: String) -> void:
	_apply_anomaly(id)


func _apply_anomaly(id: String) -> void:
	active_anomaly = id
	for aid in _anomaly_nodes:
		(_anomaly_nodes[aid] as Node3D).visible = (aid == id)
	if room.light and room.light.has_method("set_anomaly_red_flood"):
		room.light.set_anomaly_red_flood(id == "red_exit_flood")


func _roll_next_loop() -> void:
	if loop_progress >= 4:
		loop_cleared = true
		store.set_loop_cleared(true)
		store.add_clue("clue_loop_cleared")
		store.set_chapter(Story.evaluate_chapter(store.data))
		_apply_anomaly("none")
		_play(_chime_player)
		room.notice = "第四章开启：前往唐敖庆地下室揭开清湖回响真相（4/4）"
		room.notice_time = 5.0
		return
	if _rng.randf() < 0.35:
		_apply_anomaly("none")
	else:
		var pick: String = String(ANOMALY_IDS[_rng.randi() % ANOMALY_IDS.size()])
		_apply_anomaly(pick)


func _reset_player_to_south() -> void:
	room.avatar.position = Vector3(0.0, 0.0, 15.0)
	room.cam.position = Vector3(0.0, room.EYE, 15.0)
	room.yaw = 0.0
	room.pitch = 0.0
	room.cam.rotation = Vector3.ZERO
	room.avatar.reset_physics_interpolation()
	room.cam.reset_physics_interpolation()
	_passed_mid = false
	_reset_cd = 0.8


func _evaluate_loop_choice(went_north: bool) -> void:
	if loop_cleared:
		_reset_player_to_south()
		return
	var correct: bool = (went_north and active_anomaly == "none") or ((not went_north) and active_anomaly != "none")
	if correct:
		if active_anomaly != "none":
			if not anomalies_seen.has(active_anomaly):
				anomalies_seen.append(active_anomaly)
			store.record_anomaly_seen(active_anomaly)
		loop_progress += 1
		_play(_chime_player)
		room.notice = "判断正确！循环进度  %d / 4" % loop_progress
		room.notice_time = 2.6
		_reset_player_to_south()
		_roll_next_loop()
	else:
		var prev_a: String = active_anomaly
		loop_progress = 0
		_play(_click_player)
		if went_north and prev_a != "none":
			room.notice = "忽略了走廊异常（%s），循环重置回 0/4……" % String(ANOMALY_NAMES.get(prev_a, prev_a))
		else:
			room.notice = "走廊并无异常，回头让你重回 0/4……"
		room.notice_time = 3.2
		_reset_player_to_south()
		_roll_next_loop()


func blocks_movement() -> bool:
	return ending_ui != null and ending_ui.visible


func handles_escape() -> bool:
	return ending_ui != null and ending_ui.visible


func handle_input(e: InputEvent) -> bool:
	if ending_ui != null and ending_ui.visible:
		return ending_ui.handle_input(e)
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if k == KEY_1 or k == KEY_F:
			cycle_flashlight()
			return true
		if Bindings.matches(e, "interact") and nearby_evidence() != "":
			inspect_evidence()
			return true
	return false


func tick(dt: float) -> void:
	_anim_t += dt
	_spot.global_transform = room.cam.global_transform
	if _ev_marker:
		_ev_marker.rotation.y += dt * 1.4

	if is_loop_hall:
		if _floating_group and active_anomaly == "floating_chair":
			_floating_group.position.y = 1.55 + sin(_anim_t * 1.8) * 0.16
			_floating_group.rotation.y = _anim_t * 0.7
		if _shadow_group and active_anomaly == "shadow_figure":
			var d: float = room.avatar.position.distance_to(_shadow_group.position)
			_shadow_group.visible = d > 4.2
			var encs_l: Array = store.data.get("encounters_cleared", [])
			if d <= 6.2 and not encs_l.has("loop_jumpscare") and stalker != null:
				store.record_encounter("loop_jumpscare")
				var did_scare: bool = stalker.trigger_jumpscare("loop_corridor")
				room.notice = "走廊灯骤灭，黑影擦身掠过！" if did_scare else "黑影悄然散去，空气骤然转凉……"
				room.notice_time = 3.2

		_reset_cd = maxf(0.0, _reset_cd - dt)
		if _reset_cd <= 0.0 and not loop_cleared:
			var pz: float = room.avatar.position.z
			if pz < 5.5:
				_passed_mid = true
			if pz < -13.8:
				_evaluate_loop_choice(true)
			elif _passed_mid and pz > 14.5:
				_evaluate_loop_choice(false)

		var encs_p: Array = store.data.get("encounters_cleared", [])
		if loop_progress == 2 and not encs_p.has("loop_jumpscare") and stalker != null:
			store.record_encounter("loop_jumpscare")
			var did_scare2: bool = stalker.trigger_jumpscare("loop_corridor")
			room.notice = "走廊灯骤灭，黑影擦身掠过！" if did_scare2 else "黑影悄然散去，空气骤然转凉……"
			room.notice_time = 3.2

	if stalker != null:
		var ev: Dictionary = stalker.tick(dt, room.avatar.position, room.cam, flashlight_mode)
		if not ev.is_empty():
			var kind: String = String(ev.get("event", ""))
			if kind == "stunned":
				room.notice = "强光逼退了黑影！快撤向出口！"
				room.notice_time = 2.6
			elif kind == "escaped":
				var enc_id: String = String(ev.get("encounter", ""))
				if enc_id == "lab_climax":
					room.notice = "黑影暂退！返回声学共振控制台按 E 做出终局抉择。"
				else:
					room.notice = "成功甩开了走廊黑影！"
				room.notice_time = 3.4
				store.set_chapter(Story.evaluate_chapter(store.data))
			elif kind == "caught":
				var did_sc: bool = bool(ev.get("jumpscare", false))
				var safe_pt: Vector3 = room.exits[0] if not room.exits.is_empty() else Vector3(0, 0, 5)
				room.avatar.position = Vector3(safe_pt.x, 0.0, safe_pt.z)
				room.cam.position = Vector3(safe_pt.x, room.EYE, safe_pt.z)
				room.avatar.reset_physics_interpolation()
				room.cam.reset_physics_interpolation()
				room.notice = "被黑影追上！你仓皇逃回了出口附近。" if did_sc else "黑影擦身消散，你退回了出口附近。"
				room.notice_time = 3.6
				store.set_chapter(Story.evaluate_chapter(store.data))

	if overlay.visible:
		overlay.queue_redraw()


func _draw_overlay() -> void:
	if stalker != null:
		stalker.draw_overlay(overlay)
	if (ending_ui != null and ending_ui.visible) or (stalker != null and stalker.jumpscare_timer > 0.0):
		return

	var w: float = overlay.size.x
	var h: float = overlay.size.y
	var sb := StyleBoxFlat.new()
	sb.bg_color = GLASS
	sb.set_corner_radius_all(12)
	sb.border_color = Color(CRIMSON, 0.48)
	sb.set_border_width_all(1)

	# Top-left Midnight indoor header (auto-sized so 23:47 never overlaps)
	var header_txt: String = String(room.visit.title) + "  ·  " + String(room.site[1])
	var card_w: float = maxf(410.0, CN.get_string_size(header_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 132.0)
	var card := Rect2(32, 28, card_w, 92 if is_loop_hall else 66)
	overlay.draw_style_box(sb, card)
	overlay.draw_string(CN, Vector2(50, 56), header_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
	overlay.draw_string(NUM, Vector2(card.end.x - 86, 56), "23:47", HORIZONTAL_ALIGNMENT_RIGHT, 68.0, 22, CRIMSON)
	if is_loop_hall:
		var prog_txt := "循环已突破（4/4）" if loop_cleared else "回廊进度 %d / 4  ·  无异常前行 / 有异常回头" % loop_progress
		overlay.draw_string(CN, Vector2(50, 94), prog_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, SPECTRAL if loop_cleared else GOLD)

	# Bottom-center tool bar
	var fl_names := ["关", "暖白", "UV"]
	var bar_txt := "1/F 手电:%s    ·    %s %s    ·    E 查验/出门    ·    M 返回校园" % [
		fl_names[flashlight_mode],
		Bindings.label("run"),
		String(room.PACE_LABELS[room.pace_tier]),
	]
	var bw: float = CN.get_string_size(bar_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 48.0
	var bar := Rect2(w * 0.5 - bw * 0.5, h - 56.0, bw, 38.0)
	sb.border_color = Color(PAPER, 0.22)
	overlay.draw_style_box(sb, bar)
	overlay.draw_string(CN, Vector2(bar.position.x, bar.position.y + 25.0), bar_txt, HORIZONTAL_ALIGNMENT_CENTER, bar.size.x, 17, PAPER)

	# Contextual evidence or exit prompt
	var ev_id: String = nearby_evidence()
	if ev_id != "":
		var prompt_txt: String = "E  " + String(ROOM_EVIDENCE[ev_id]["title"])
		if ev_id == "lab_b1" and (store.data.get("clues", []) as Array).has("clue_lab_resonator") and (stalker == null or not stalker.active):
			prompt_txt = "E  启动声学共振控制台（终局抉择）"
		var pw: float = CN.get_string_size(prompt_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 46.0
		var pr := Rect2(w * 0.5 - pw * 0.5, h - 150.0, pw, 48.0)
		sb.border_color = GOLD if prompt_txt.contains("终局抉择") else SPECTRAL
		overlay.draw_style_box(sb, pr)
		overlay.draw_string(CN, Vector2(pr.position.x, pr.position.y + 32.0), prompt_txt, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 20, GOLD if prompt_txt.contains("终局抉择") else SPECTRAL)
	elif room.at_door():
		var pr2 := Rect2(w * 0.5 - 110.0, h - 150.0, 220.0, 48.0)
		sb.border_color = GOLD
		overlay.draw_style_box(sb, pr2)
		overlay.draw_string(CN, Vector2(pr2.position.x, pr2.position.y + 32.0), "E  返回校园", HORIZONTAL_ALIGNMENT_CENTER, pr2.size.x, 20, GOLD)

	if room.notice_time > 0.0 and room.notice != "":
		var nw: float = CN.get_string_size(room.notice, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 44.0
		var nr := Rect2(w * 0.5 - nw * 0.5, h - 102.0, nw, 40.0)
		sb.border_color = Color(CRIMSON, 0.45)
		overlay.draw_style_box(sb, nr)
		overlay.draw_string(CN, Vector2(nr.position.x, nr.position.y + 27.0), room.notice, HORIZONTAL_ALIGNMENT_CENTER, nr.size.x, 18, PAPER)
