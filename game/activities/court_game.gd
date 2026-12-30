extends Node3D
## Outdoor basketball 60-second shootout mini-game (zero physics colliders).
## Two courts: South Basketball Court & North Village Court.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const PAPER := Color("fffaf0")
const GOLD := Color("ffcc73")
const MINT := Color("71e5cf")
const INK := Color("0f1d22")
const GLASS := Color(0.024, 0.054, 0.074, 0.86)

const COURT_REACH := 8.0
const ROUND_TIME := 60.0
const RIM_HEIGHT := 3.05
const SWEET_CENTER := 0.64
const SWEET_HALF := 0.08

const COURTS := [
	{"id": "south_court", "name": "南区篮球场", "stand": Vector2(-116.0, 712.0), "hoop": Vector2(-116.0, 717.8)},
	{"id": "north_court", "name": "北苑篮球场", "stand": Vector2(-447.5, 582.4), "hoop": Vector2(-448.5, 588.1)},
]

# Lateral offset from shooter center, distance multiplier, points.
const ARC_SPOTS := [
	{"name": "罚球线 · 2 分", "lat": 0.0, "dist": 4.6, "pts": 2},
	{"name": "左翼 45° · 3 分", "lat": -3.4, "dist": 6.2, "pts": 3},
	{"name": "右翼 45° · 3 分", "lat": 3.4, "dist": 6.2, "pts": 3},
]

var game
var manager
var active := false
var court_idx := -1
var spot_idx := 0
var time_left := ROUND_TIME
var score := 0
var streak := 0
var made := 0
var attempts := 0

# Shooting meter & ball flight
var charging := false
var power := 0.0
var _power_dir := 1.0
var ball_flying := false
var _ball_pos := Vector3.ZERO
var _ball_vel := Vector3.ZERO
var _ball_time := 0.0
var _ball_outcome := ""  # "swish" | "bank" | "miss"
var _ball_pts := 2
var _feedback := ""
var _feedback_col := GOLD
var _feedback_timer := 0.0

var _saved_cam := Transform3D.IDENTITY
var _saved_fov := 54.0
var _saved_hud := true
var _saved_hero := true
var _saved_mouse := Input.MOUSE_MODE_VISIBLE

var _hoops_root := Node3D.new()
var _ball_node := MeshInstance3D.new()
var _rim_positions: Array[Vector3] = []


func _ready() -> void:
	add_child(_hoops_root)
	var ball_mesh := SphereMesh.new()
	ball_mesh.radius = 0.125
	ball_mesh.height = 0.25
	var ball_mat := StandardMaterial3D.new()
	ball_mat.albedo_color = Color("d96b27")
	ball_mat.roughness = 0.65
	_ball_node.mesh = ball_mesh
	_ball_node.material_override = ball_mat
	_ball_node.visible = false
	add_child(_ball_node)


func setup_world() -> void:
	for c in _hoops_root.get_children():
		c.queue_free()
	_rim_positions.clear()

	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color("2d383d")
	pole_mat.metallic = 0.55
	pole_mat.roughness = 0.45

	var board_mat := StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.72)
	board_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	board_mat.roughness = 0.18

	var border_mat := StandardMaterial3D.new()
	border_mat.albedo_color = Color("d94534")
	border_mat.roughness = 0.4

	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color("e85d22")
	rim_mat.metallic = 0.7
	rim_mat.roughness = 0.35

	var net_mat := StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.97, 0.97, 0.95, 0.68)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for ct in COURTS:
		var stand_2d: Vector2 = ct["stand"]
		var hoop_2d: Vector2 = ct["hoop"]
		var stand := Vector3(stand_2d.x, 0.0, -stand_2d.y)
		var hoop_base := Vector3(hoop_2d.x, 0.0, -hoop_2d.y)
		hoop_base.y = game.town.level(hoop_base)
		var fwd := (hoop_base - stand).normalized()
		var yaw: float = atan2(-fwd.x, -fwd.z)

		var group := Node3D.new()
		group.position = hoop_base
		group.rotation.y = yaw
		_hoops_root.add_child(group)

		var pole := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.08
		pm.bottom_radius = 0.095
		pm.height = 3.65
		pole.mesh = pm
		pole.material_override = pole_mat
		pole.position = Vector3(0.0, 1.825, -0.78)
		group.add_child(pole)

		var arm := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(0.14, 0.14, 0.8)
		arm.mesh = am
		arm.material_override = pole_mat
		arm.position = Vector3(0.0, 3.25, -0.45)
		group.add_child(arm)

		var board := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, 1.05, 0.05)
		board.mesh = bm
		board.material_override = board_mat
		board.position = Vector3(0.0, RIM_HEIGHT + 0.36, -0.24)
		group.add_child(board)

		var target_sq := MeshInstance3D.new()
		var tsm := BoxMesh.new()
		tsm.size = Vector3(0.58, 0.44, 0.06)
		target_sq.mesh = tsm
		target_sq.material_override = border_mat
		target_sq.position = Vector3(0.0, RIM_HEIGHT + 0.22, -0.23)
		group.add_child(target_sq)

		var rim := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.21
		rm.outer_radius = 0.255
		rm.rings = 28
		rm.ring_segments = 8
		rim.mesh = rm
		rim.material_override = rim_mat
		rim.position = Vector3(0.0, RIM_HEIGHT, 0.0)
		group.add_child(rim)

		var net := MeshInstance3D.new()
		var nm := CylinderMesh.new()
		nm.top_radius = 0.22
		nm.bottom_radius = 0.13
		nm.height = 0.42
		nm.radial_segments = 12
		net.mesh = nm
		net.material_override = net_mat
		net.position = Vector3(0.0, RIM_HEIGHT - 0.22, 0.0)
		group.add_child(net)

		var lbl := Label3D.new()
		lbl.font = CN
		lbl.font_size = 48
		lbl.pixel_size = 0.006
		lbl.outline_size = 8
		lbl.modulate = GOLD
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0.0, RIM_HEIGHT + 1.45, 0.0)
		lbl.text = "定点投篮"
		lbl.visibility_range_end = 36.0
		group.add_child(lbl)

		_rim_positions.append(hoop_base + Vector3(0.0, RIM_HEIGHT, 0.0))


func nearby_spot() -> int:
	if active or game.mode != "walk" or game.flight.active:
		return -1
	var p: Vector3 = game.avatar.position
	var p2 := Vector2(p.x, -p.z)
	for i in COURTS.size():
		var stand: Vector2 = COURTS[i]["stand"]
		if p2.distance_to(stand) <= COURT_REACH:
			return i
	return -1


func _shooter_origin() -> Vector3:
	var rim: Vector3 = _rim_positions[court_idx]
	var stand_2d: Vector2 = COURTS[court_idx]["stand"]
	var hoop_2d: Vector2 = COURTS[court_idx]["hoop"]
	var to_stand := Vector3(stand_2d.x - hoop_2d.x, 0.0, -(stand_2d.y - hoop_2d.y)).normalized()
	var side := to_stand.cross(Vector3.UP).normalized()
	var arc: Dictionary = ARC_SPOTS[spot_idx]
	var base := rim + to_stand * float(arc["dist"]) + side * float(arc["lat"])
	base.y = game.town.level(base)
	return base


func _update_court_camera() -> void:
	if not active:
		return
	var shooter: Vector3 = _shooter_origin()
	var rim: Vector3 = _rim_positions[court_idx]
	var away := (shooter - rim)
	away.y = 0.0
	away = away.normalized()
	game.cam.position = shooter + Vector3.UP * 2.15 + away * 2.6
	game.cam.look_at(rim + Vector3.DOWN * 0.35, Vector3.UP)
	game.cam.fov = 56.0
	game.cam.reset_physics_interpolation()


func start_game(idx: int) -> bool:
	if idx < 0 or idx >= COURTS.size():
		return false
	if game.flight.active:
		game.flight.toggle(game)
	_saved_cam = game.cam.transform
	_saved_fov = game.cam.fov
	_saved_hud = game.hud.visible
	_saved_hero = game.hero.visible
	_saved_mouse = Input.mouse_mode

	court_idx = idx
	spot_idx = 0
	time_left = ROUND_TIME
	score = 0
	streak = 0
	made = 0
	attempts = 0
	charging = false
	power = 0.0
	ball_flying = false
	_feedback = "长按 空格 / 左键 蓄力松手出手"
	_feedback_col = GOLD
	_feedback_timer = 3.0
	active = true
	game.hud.hide()
	game.hero.hide()
	_ball_node.visible = true
	_ball_node.position = _shooter_origin() + Vector3.UP * 1.85
	_update_court_camera()
	return true


func stop_game(record := true) -> void:
	if not active:
		return
	if record and attempts > 0 and manager and manager.store:
		var rec: Dictionary = manager.store.record_hoops(score, made)
		var coin_bonus: int = mini(20, score / 3)
		if game.session and coin_bonus > 0:
			game.session.d.cash = int(game.session.d.cash) + coin_bonus
			game.session.changed()
			game.session.post("定点投篮结束  ·  得分 %d（最佳 %d） +%d 币" % [score, int(rec["best"]), coin_bonus])
		else:
			game.inform("定点投篮结束  ·  得分 %d  命中 %d/%d（最佳 %d）" % [score, made, attempts, int(rec["best"])])
	active = false
	charging = false
	ball_flying = false
	_ball_node.visible = false
	game.cam.transform = _saved_cam
	game.cam.fov = _saved_fov
	game.hud.visible = _saved_hud
	game.hero.visible = _saved_hero
	game.cam.reset_physics_interpolation()
	if not game.headless_test and game.get_window().has_focus():
		Input.mouse_mode = _saved_mouse


func shoot_with_power(p: float) -> void:
	if not active or ball_flying:
		return
	power = clampf(p, 0.0, 1.0)
	charging = false
	attempts += 1
	var arc: Dictionary = ARC_SPOTS[spot_idx]
	_ball_pts = int(arc["pts"])
	var start: Vector3 = _shooter_origin() + Vector3.UP * 1.95
	var rim: Vector3 = _rim_positions[court_idx]
	var err: float = power - SWEET_CENTER
	var abs_err: float = absf(err)
	var target := rim
	if abs_err <= SWEET_HALF:
		_ball_outcome = "swish"
	elif abs_err <= 0.14:
		_ball_outcome = "bank"
		target += Vector3(0.08 * signf(err), 0.06, 0.05)
	else:
		_ball_outcome = "miss"
		target += Vector3(0.55 * signf(err), 0.08, 0.45 * signf(err))

	var flight_t := 0.88 if _ball_pts == 2 else 1.04
	var g := -9.8
	_ball_pos = start
	_ball_vel = Vector3(
		(target.x - start.x) / flight_t,
		(target.y - start.y - 0.5 * g * flight_t * flight_t) / flight_t,
		(target.z - start.z) / flight_t
	)
	_ball_time = 0.0
	ball_flying = true
	_ball_node.position = start


func tick(dt: float) -> void:
	_hoops_root.visible = game.hud.visible and not game.photo.active
	if not active:
		return
	_hoops_root.visible = true
	_feedback_timer = maxf(0.0, _feedback_timer - dt)
	time_left = maxf(0.0, time_left - dt)
	if time_left <= 0.0 and not ball_flying:
		stop_game(true)
		return

	if charging and not ball_flying:
		power += _power_dir * dt * 1.15
		if power >= 1.0:
			power = 1.0
			_power_dir = -1.0
		elif power <= 0.0:
			power = 0.0
			_power_dir = 1.0

	if ball_flying:
		_ball_time += dt
		_ball_vel.y -= 9.8 * dt
		_ball_pos += _ball_vel * dt
		_ball_node.position = _ball_pos
		var target_t := 0.88 if _ball_pts == 2 else 1.04
		if _ball_time >= target_t:
			ball_flying = false
			if _ball_outcome == "swish" or _ball_outcome == "bank":
				made += 1
				streak += 1
				var bonus := 1 if streak >= 3 else 0
				score += _ball_pts + bonus
				_feedback = ("空心入网！+%d" if _ball_outcome == "swish" else "打板擦框进！+%d") % (_ball_pts + bonus)
				if streak >= 3:
					_feedback += "  （%d 连中）" % streak
				_feedback_col = MINT if _ball_outcome == "swish" else GOLD
				if manager:
					manager.play_sfx("swish", 1.0 + 0.05 * mini(streak, 5), -10.0)
			else:
				streak = 0
				_feedback = "打铁弹飞了！瞄准绿色甜区"
				_feedback_col = Color("ff8a6b")
				if manager:
					manager.play_sfx("rim_clank", 1.0, -11.0)
			_feedback_timer = 2.0
			_ball_node.position = _shooter_origin() + Vector3.UP * 1.85
	else:
		_ball_node.position = _shooter_origin() + Vector3.UP * 1.85


func handle_input(e: InputEvent) -> bool:
	if not active:
		return false
	if e is InputEventKey:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if e.pressed and not e.echo:
			if k == KEY_ESCAPE or k == KEY_E:
				stop_game(true)
				return true
			if k == KEY_A or k == KEY_LEFT:
				spot_idx = posmod(spot_idx - 1, ARC_SPOTS.size())
				_update_court_camera()
				return true
			if k == KEY_D or k == KEY_RIGHT:
				spot_idx = posmod(spot_idx + 1, ARC_SPOTS.size())
				_update_court_camera()
				return true
			if k >= KEY_1 and k <= KEY_3:
				spot_idx = int(k - KEY_1)
				_update_court_camera()
				return true
			if k == KEY_SPACE and not ball_flying:
				charging = true
				power = 0.0
				_power_dir = 1.0
				return true
		elif not e.pressed and k == KEY_SPACE and charging:
			shoot_with_power(power)
			return true
		return true
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed and not ball_flying:
			charging = true
			power = 0.0
			_power_dir = 1.0
		elif not e.pressed and charging:
			shoot_with_power(power)
		return true
	return false


func draw_hud(canvas: Control) -> void:
	if not active:
		return
	var w: float = canvas.size.x
	var h: float = canvas.size.y
	var sb := StyleBoxFlat.new()
	sb.bg_color = GLASS
	sb.set_corner_radius_all(16)
	sb.border_color = Color(GOLD, 0.55)
	sb.set_border_width_all(1)

	var top := Rect2(w * 0.5 - 270.0, 38.0, 540.0, 82.0)
	canvas.draw_style_box(sb, top)
	canvas.draw_string(CN, Vector2(top.position.x + 22.0, top.position.y + 30.0), String(COURTS[court_idx]["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, GOLD)
	canvas.draw_string(NUM, Vector2(top.position.x + 22.0, top.position.y + 68.0), "%02d 分" % score, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, PAPER)
	canvas.draw_string(NUM, Vector2(top.position.x + 190.0, top.position.y + 64.0), "%d / %d" % [made, attempts], HORIZONTAL_ALIGNMENT_CENTER, 160.0, 26, MINT)
	canvas.draw_string(NUM, Vector2(top.end.x - 132.0, top.position.y + 66.0), "%02d s" % ceili(time_left), HORIZONTAL_ALIGNMENT_RIGHT, 110.0, 32, GOLD if time_left <= 10.0 else PAPER)
	canvas.draw_string(CN, Vector2(top.end.x - 240.0, top.position.y + 29.0), String(ARC_SPOTS[spot_idx]["name"]), HORIZONTAL_ALIGNMENT_RIGHT, 218.0, 17, MINT)

	if _feedback_timer > 0.0:
		var fw := CN.get_string_size(_feedback, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 48.0
		var fr := Rect2(w * 0.5 - fw * 0.5, 136.0, fw, 46.0)
		canvas.draw_style_box(sb, fr)
		canvas.draw_string(CN, Vector2(fr.position.x, fr.position.y + 31.0), _feedback, HORIZONTAL_ALIGNMENT_CENTER, fr.size.x, 22, _feedback_col)

	var bar := Rect2(w * 0.5 - 240.0, h - 132.0, 480.0, 88.0)
	canvas.draw_style_box(sb, bar)
	canvas.draw_string(CN, Vector2(bar.position.x + 20.0, bar.position.y + 28.0), "出手力度条（绿区空心入网）", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PAPER)
	canvas.draw_string(CN, Vector2(bar.end.x - 210.0, bar.position.y + 28.0), "A/D 换点  ·  E/Esc 结束", HORIZONTAL_ALIGNMENT_RIGHT, 190.0, 15, Color("b4c8c9"))
	var track := Rect2(bar.position.x + 22.0, bar.position.y + 42.0, bar.size.x - 44.0, 26.0)
	canvas.draw_rect(track, Color(0.08, 0.14, 0.17, 0.95))
	var sx := track.position.x + (SWEET_CENTER - SWEET_HALF) * track.size.x
	var sw := SWEET_HALF * 2.0 * track.size.x
	canvas.draw_rect(Rect2(sx, track.position.y, sw, track.size.y), Color(MINT, 0.55))
	var px := track.position.x + power * track.size.x
	canvas.draw_rect(Rect2(px - 4.0, track.position.y - 4.0, 8.0, track.size.y + 8.0), GOLD)
