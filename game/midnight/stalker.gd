extends Node3D
## Procedural 3D Fog/Corridor Stalker pursuit AI and scripted jumpscare overlay
## for 《吉大午夜怪谈 · 23:47 的清湖回响》 (Phase 6 A+B Hybrid Horror).
## Zero physics colliders on all stalker geometry.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")

const CRIMSON := Color("e05858")
const SPECTRAL := Color("6ef2ff")
const PAPER := Color("fff5e8")
const GOLD := Color("ffcc73")

var store
var active := false
var encounter_id := ""
var stun_timer := 0.0
var stun_meter := 0.0
var jumpscare_timer := 0.0
var jumpscare_kind := ""
var chase_time := 0.0
var max_chase_time := 16.0
var speed_full := 3.55
var speed_gentle := 2.05
var shake_offset := Vector2.ZERO
var last_dist := 99.0

var _safe_pos := Vector3.ZERO
var _indoor := true
var _anim_t := 0.0
var _visual := Node3D.new()
var _eye_mat: StandardMaterial3D
var _rim_light: OmniLight3D
var _wisps: Array[MeshInstance3D] = []
var _steps_player: AudioStreamPlayer
var _drone_player: AudioStreamPlayer
var _scare_player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	visible = false
	_build_mesh()
	if DisplayServer.get_name() != "headless":
		_steps_player = AudioStreamPlayer.new()
		var st_stream := preload("res://sound/footsteps_corridor.ogg") as AudioStreamOggVorbis
		if st_stream:
			st_stream.loop = true
		_steps_player.stream = st_stream
		_steps_player.volume_db = -40.0
		add_child(_steps_player)

		_drone_player = AudioStreamPlayer.new()
		var dr_stream := preload("res://sound/stalker_drone.ogg") as AudioStreamOggVorbis
		if dr_stream:
			dr_stream.loop = true
		_drone_player.stream = dr_stream
		_drone_player.volume_db = -40.0
		add_child(_drone_player)

		_scare_player = AudioStreamPlayer.new()
		_scare_player.stream = preload("res://sound/jumpscare_stinger.ogg")
		_scare_player.volume_db = -6.0
		add_child(_scare_player)


func setup(store_ref) -> void:
	store = store_ref


func _make_unshaded(col: Color, alpha_blend := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if alpha_blend:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	return m


func _build_mesh() -> void:
	add_child(_visual)
	var cloak_mat := _make_unshaded(Color("05060b"))
	var shade_mat := _make_unshaded(Color("0d1018"))

	var torso := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.34
	cap.height = 1.92
	torso.mesh = cap
	torso.material_override = cloak_mat
	torso.position.y = 1.04
	_visual.add_child(torso)

	var mantle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.28
	cm.bottom_radius = 0.62
	cm.height = 1.48
	mantle.mesh = cm
	mantle.material_override = shade_mat
	mantle.position.y = 0.74
	_visual.add_child(mantle)

	# Draped tattered shoulders & hanging sleeves
	for sx in [-0.36, 0.36]:
		var arm := MeshInstance3D.new()
		var am := CapsuleMesh.new()
		am.radius = 0.13
		am.height = 1.25
		arm.mesh = am
		arm.material_override = cloak_mat
		arm.position = Vector3(sx, 1.32, 0.04)
		arm.rotation.z = -0.18 if sx > 0 else 0.18
		_visual.add_child(arm)

	var hood := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.25
	hm.height = 0.56
	hood.mesh = hm
	hood.material_override = cloak_mat
	hood.position.y = 2.08
	_visual.add_child(hood)

	_eye_mat = _make_unshaded(Color("ff9e9e"), true)
	for sx in [-0.088, 0.088]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.032
		em.height = 0.064
		eye.mesh = em
		eye.material_override = _eye_mat
		eye.scale = Vector3(1.25, 0.62, 0.7)
		eye.position = Vector3(sx, 2.08, 0.23)
		_visual.add_child(eye)

	var wisp_mat := _make_unshaded(Color(0.14, 0.16, 0.22, 0.16), true)
	for i in 4:
		var w := MeshInstance3D.new()
		var wm := SphereMesh.new()
		wm.radius = 0.28
		wm.height = 0.14
		w.mesh = wm
		w.material_override = wisp_mat
		w.scale = Vector3(1.3, 0.7, 1.3)
		_visual.add_child(w)
		_wisps.append(w)

	_rim_light = OmniLight3D.new()
	_rim_light.shadow_enabled = false
	_rim_light.omni_range = 4.2
	_rim_light.light_energy = 1.0
	_rim_light.light_color = Color("b23a3a")
	_rim_light.position = Vector3(0.0, 1.55, 0.3)
	_visual.add_child(_rim_light)


func _is_gentle() -> bool:
	return store != null and bool(store.data.get("gentle_horror", false))


func start_chase(spawn_pos: Vector3, safe_pos: Vector3, enc_id: String, indoor := true, s_full := 3.55, s_gentle := 2.05) -> void:
	position = spawn_pos
	_safe_pos = safe_pos
	encounter_id = enc_id
	_indoor = indoor
	speed_full = s_full
	speed_gentle = s_gentle
	active = true
	visible = true
	stun_timer = 0.0
	stun_meter = 0.0
	chase_time = 0.0
	last_dist = 99.0
	if DisplayServer.get_name() != "headless":
		var gentle: bool = _is_gentle()
		if _steps_player:
			_steps_player.volume_db = -22.0 if gentle else -14.0
			if not _steps_player.playing:
				_steps_player.play()
		if _drone_player:
			_drone_player.volume_db = -24.0 if gentle else -15.0
			if not _drone_player.playing:
				_drone_player.play()


func stop_chase(cleared := false) -> void:
	active = false
	visible = false
	stun_timer = 0.0
	stun_meter = 0.0
	if _steps_player:
		_steps_player.stop()
	if _drone_player:
		_drone_player.stop()
	if cleared and store != null and encounter_id != "":
		store.record_encounter(encounter_id)


func trigger_jumpscare(kind: String) -> bool:
	if _is_gentle():
		jumpscare_timer = 0.0
		jumpscare_kind = ""
		shake_offset = Vector2.ZERO
		return false
	jumpscare_timer = 0.85
	jumpscare_kind = kind
	shake_offset = Vector2(18.0, -14.0)
	if _scare_player and DisplayServer.get_name() != "headless":
		_scare_player.play()
	return true


func tick(dt: float, player_pos: Vector3, cam: Camera3D, flashlight_mode: int, ground_y_fn: Callable = Callable()) -> Dictionary:
	_anim_t += dt
	if jumpscare_timer > 0.0:
		jumpscare_timer = maxf(0.0, jumpscare_timer - dt)
		var mag: float = (jumpscare_timer / 0.85) * 22.0
		shake_offset = Vector2(_rng.randf_range(-mag, mag), _rng.randf_range(-mag, mag))
	else:
		shake_offset = Vector2.ZERO

	if not active:
		return {}

	var gentle: bool = _is_gentle()
	chase_time += dt

	# Orbiting mist wisps at stalker base
	for i in _wisps.size():
		var ang: float = _anim_t * 1.6 + float(i) * TAU * 0.25
		_wisps[i].position = Vector3(cos(ang) * 0.56, 0.22 + 0.08 * sin(_anim_t * 2.4 + float(i)), sin(ang) * 0.56)

	var safe_d: float = Vector2(player_pos.x - _safe_pos.x, player_pos.z - _safe_pos.z).length()
	var timeout: float = 10.0 if gentle else max_chase_time
	if safe_d <= 2.8 or chase_time >= timeout:
		var enc_done: String = encounter_id
		stop_chase(true)
		return {"event": "escaped", "encounter": enc_done}

	var delta := Vector3(player_pos.x - position.x, 0.0, player_pos.z - position.z)
	var dist: float = delta.length()
	last_dist = dist

	# Update eye color and audio volume by distance
	var close: bool = dist < 5.0
	if stun_timer > 0.0:
		_eye_mat.albedo_color = Color("86dfff")
		_rim_light.light_color = SPECTRAL
	elif close:
		_eye_mat.albedo_color = Color("ff3333")
		_rim_light.light_color = Color("ff2e2e")
	else:
		_eye_mat.albedo_color = Color("ffe8e8")
		_rim_light.light_color = Color("b23a3a")

	if DisplayServer.get_name() != "headless":
		var norm: float = clampf(1.0 - dist / 18.0, 0.0, 1.0)
		var gentle_att: float = -6.0 if gentle else 0.0
		if _steps_player:
			_steps_player.volume_db = lerpf(-26.0, -9.0, norm) + gentle_att
		if _drone_player:
			_drone_player.volume_db = lerpf(-28.0, -10.0, norm) + gentle_att

	# Flashlight stun counterplay
	if stun_timer > 0.0:
		stun_timer = maxf(0.0, stun_timer - dt)
		_visual.position.y = sin(_anim_t * 16.0) * 0.04
	else:
		_visual.position.y = sin(_anim_t * 2.8) * 0.06
		if flashlight_mode > 0 and dist < 11.5 and cam != null:
			var eye_world := position + Vector3.UP * 1.9
			var to_stalker := (eye_world - cam.global_position).normalized()
			var fwd := -cam.global_basis.z.normalized()
			if fwd.dot(to_stalker) > 0.88:
				stun_meter += dt * 0.9
				if stun_meter >= 1.0:
					stun_timer = 2.6
					stun_meter = 0.0
					return {"event": "stunned", "encounter": encounter_id}
			else:
				stun_meter = maxf(0.0, stun_meter - dt * 0.45)
		else:
			stun_meter = maxf(0.0, stun_meter - dt * 0.45)

		# Smooth pursuit movement toward player
		if dist > 0.05:
			var spd: float = speed_gentle if gentle else speed_full
			var step: Vector3 = (delta / dist) * minf(spd * dt, dist)
			position.x += step.x
			position.z += step.z
			if ground_y_fn.is_valid() and not _indoor:
				position.y = float(ground_y_fn.call(position))
			else:
				position.y = 0.0
			rotation.y = lerp_angle(rotation.y, atan2(delta.x, delta.z), 1.0 - exp(-dt * 8.0))

	if dist <= 1.35 and stun_timer <= 0.0:
		var did_scare: bool = trigger_jumpscare("stalker_catch")
		var enc_hit: String = encounter_id
		stop_chase(true)
		return {"event": "caught", "jumpscare": did_scare, "encounter": enc_hit}

	return {}


func draw_overlay(canvas: Control) -> void:
	var w: float = canvas.size.x
	var h: float = canvas.size.y
	var gentle: bool = _is_gentle()

	if active:
		var pulse: float = 0.5 + 0.5 * sin(_anim_t * (5.2 if not gentle else 2.8))
		var base_rgb := Color(0.18, 0.34, 0.52) if gentle else Color(0.58, 0.03, 0.06)
		var layers := 7
		for li in layers:
			var frac: float = float(layers - li) / float(layers)
			var band: float = h * 0.032 * (float(li) + 1.0)
			var alpha_l: float = (0.075 if not gentle else 0.048) * pulse * frac * frac
			var col_l := Color(base_rgb.r, base_rgb.g, base_rgb.b, alpha_l)
			canvas.draw_rect(Rect2(0, 0, w, band), col_l)
			canvas.draw_rect(Rect2(0, h - band, w, band), col_l)
			canvas.draw_rect(Rect2(0, band, band, h - band * 2.0), col_l)
			canvas.draw_rect(Rect2(w - band, band, band, h - band * 2.0), col_l)

		var pill_txt := "黑影逼近  %.1f m  ·  Shift 疾跑撤向出口 / 手电照射逼退" % last_dist
		if stun_timer > 0.0:
			pill_txt = "黑影已被强光短暂逼退（%.1fs） · 快撤！" % stun_timer
		var pw: float = maxf(460.0, CN.get_string_size(pill_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 56.0)
		var pr := Rect2(w * 0.5 - pw * 0.5, 28.0, pw, 62.0 if stun_meter > 0.02 else 46.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.02, 0.03, 0.88) if not gentle else Color(0.04, 0.07, 0.12, 0.86)
		sb.set_corner_radius_all(12)
		sb.border_color = SPECTRAL if stun_timer > 0.0 else (SPECTRAL if gentle else CRIMSON)
		sb.set_border_width_all(2)
		canvas.draw_style_box(sb, pr)
		canvas.draw_string(CN, Vector2(pr.position.x, pr.position.y + 29.0), pill_txt, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 18, SPECTRAL if stun_timer > 0.0 else (PAPER if gentle else Color("ff9e9e")))
		if stun_meter > 0.02:
			var meter := Rect2(pr.position.x + 28.0, pr.position.y + 42.0, pr.size.x - 56.0, 9.0)
			canvas.draw_rect(meter, Color(0.10, 0.14, 0.18, 0.96))
			canvas.draw_rect(Rect2(meter.position, Vector2(meter.size.x * clampf(stun_meter, 0.0, 1.0), meter.size.y)), GOLD)

	if jumpscare_timer > 0.0 and not gentle:
		var t: float = clampf(jumpscare_timer / 0.85, 0.0, 1.0)
		var cx: float = w * 0.5 + shake_offset.x
		var cy: float = h * 0.5 + shake_offset.y
		canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.06, 0.0, 0.01, 0.90 * t))
		# Soft crimson edge flash + jagged VHS static scanlines
		for bi in 4:
			var b: float = h * 0.055 * float(bi + 1)
			canvas.draw_rect(Rect2(0, 0, w, b), Color(0.68, 0.04, 0.08, 0.12 * t))
			canvas.draw_rect(Rect2(0, h - b, w, b), Color(0.68, 0.04, 0.08, 0.12 * t))
		for i in 18:
			var ly: float = fmod(float(i) * 67.0 + _anim_t * 720.0, h)
			var lh: float = 2.0 + float(i % 3) * 2.0
			canvas.draw_rect(Rect2(0, ly, w, lh), Color(0.92, 0.10, 0.14, 0.24 * t))
		# Elongated looming draped shadow figure
		var head_r: float = minf(w, h) * lerpf(0.19, 0.27, 1.0 - t * 0.35)
		var body_poly := PackedVector2Array([
			Vector2(cx - head_r * 0.72, cy - head_r * 0.25),
			Vector2(cx - head_r * 1.95, h + 12.0),
			Vector2(cx + head_r * 1.95, h + 12.0),
			Vector2(cx + head_r * 0.72, cy - head_r * 0.25),
		])
		canvas.draw_colored_polygon(body_poly, Color(0.01, 0.01, 0.02, 0.98 * t))
		canvas.draw_circle(Vector2(cx, cy - head_r * 0.22), head_r * 0.86, Color(0.01, 0.01, 0.02, 0.98 * t))
		# Sinister narrow glowing eye slits
		var eye_y: float = cy - head_r * 0.28
		for sx in [-1.0, 1.0]:
			var ex: float = cx + sx * head_r * 0.34
			var halo_poly := PackedVector2Array([
				Vector2(ex - head_r * 0.22, eye_y + sx * head_r * 0.04),
				Vector2(ex, eye_y - head_r * 0.085),
				Vector2(ex + head_r * 0.22, eye_y - sx * head_r * 0.04),
				Vector2(ex, eye_y + head_r * 0.075),
			])
			canvas.draw_colored_polygon(halo_poly, Color(1.0, 0.12, 0.16, 0.56 * t))
			var slit_poly := PackedVector2Array([
				Vector2(ex - head_r * 0.13, eye_y + sx * head_r * 0.02),
				Vector2(ex, eye_y - head_r * 0.036),
				Vector2(ex + head_r * 0.13, eye_y - sx * head_r * 0.02),
				Vector2(ex, eye_y + head_r * 0.032),
			])
			canvas.draw_colored_polygon(slit_poly, Color(1.0, 0.95, 0.92, 0.98 * t))
		# Chromatic glitch 23:47 stamp
		canvas.draw_string(NUM, Vector2(cx - 172.0, cy + head_r * 0.88), "23:47", HORIZONTAL_ALIGNMENT_CENTER, 360.0, 124, Color(0.32, 0.92, 1.0, 0.42 * t))
		canvas.draw_string(NUM, Vector2(cx - 180.0, cy + head_r * 0.86), "23:47", HORIZONTAL_ALIGNMENT_CENTER, 360.0, 124, Color(1.0, 0.18, 0.24, 0.92 * t))
		canvas.draw_string(CN, Vector2(cx - 220.0, cy + head_r * 1.18), "别 回 头", HORIZONTAL_ALIGNMENT_CENTER, 440.0, 34, Color(PAPER, 0.90 * t))
