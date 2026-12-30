extends Node3D
## Paper Airplane (G key) & Campus Hang-Glider (Z key / Dingxin launch pad)
## with thermal updraft columns, pitch-energy aerodynamics, and variometer HUD.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const PAPER := Color("fffaf0")
const GOLD := Color("ffcc73")
const MINT := Color("71e5cf")
const INK := Color("0f1d22")
const GLASS := Color(0.024, 0.054, 0.074, 0.86)

const PAD_REACH := 4.8
const GLIDER_SITES := [
	{"name": "鼎新广场高空滑翔", "at": Vector2(0.0, 275.0), "agl": 36.0, "yaw": 0.0},
	{"name": "唐敖庆—晏湖滑翔", "at": Vector2(-1135.0, 930.0), "agl": 40.0, "yaw": 0.88},
	{"name": "中心运动场滑翔", "at": Vector2(-275.0, 680.0), "agl": 38.0, "yaw": -1.57},
]

const THERMALS := [
	Vector2(8.0, 390.0),
	Vector2(85.0, 610.0),
	Vector2(65.0, 740.0),
	Vector2(-1050.0, 1030.0),
	Vector2(-300.0, 710.0),
]
const THERMAL_RADIUS := 22.0
const THERMAL_HEIGHT := 70.0

var game
var manager

# Paper Airplane
var paper_active := false
var paper_chase := false
var paper_pos := Vector3.ZERO
var paper_vel := Vector3.ZERO
var paper_origin := Vector3.ZERO
var paper_dist := 0.0
var paper_landed := false
var _paper_land_timer := 0.0
var _paper_trail: Array[Vector3] = []
var _paper_node := Node3D.new()
var _trail_node := MeshInstance3D.new()
var _trail_im := ImmediateMesh.new()
var _trail_mat := StandardMaterial3D.new()
var _paper_saved_cam := Transform3D.IDENTITY
var _paper_saved_fov := 54.0
var _paper_saved_hero := true

# Hang-Glider
var glider_active := false
var glider_site_idx := 0
var glider_pos := Vector3.ZERO
var glider_yaw := PI
var glider_pitch := -0.06
var glider_bank := 0.0
var glider_speed := 13.0
var glider_vspeed := 0.0
var glider_origin := Vector3.ZERO
var glider_dist := 0.0
var glider_in_thermal := false
var _glider_node := Node3D.new()
var _thermals_root := Node3D.new()
var _pad_root := Node3D.new()
var _glider_saved_cam := Transform3D.IDENTITY
var _glider_saved_fov := 54.0
var _glider_saved_hud := true
var _glider_saved_hero := true
var _glider_saved_mouse := Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	_build_paper_plane()
	_build_glider_wing()
	add_child(_pad_root)
	add_child(_thermals_root)


func setup_world() -> void:
	_build_launch_pad()
	_build_thermals()


func _build_paper_plane() -> void:
	add_child(_paper_node)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nose := Vector3(0.0, 0.0, -0.26)
	var tail_l := Vector3(-0.21, 0.02, 0.16)
	var tail_r := Vector3(0.21, 0.02, 0.16)
	var keel_top := Vector3(0.0, 0.015, 0.15)
	var keel_bot := Vector3(0.0, -0.065, 0.15)
	for tri in [
		[nose, tail_l, keel_top],
		[nose, keel_top, tail_r],
		[nose, keel_bot, keel_top],
		[nose, keel_top, keel_bot],
		[nose, keel_bot, tail_l],
		[nose, tail_r, keel_bot],
	]:
		for v in tri:
			st.add_vertex(v)
	st.generate_normals()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("fcfaf4")
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.55
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	_paper_node.add_child(mi)
	_paper_node.visible = false

	_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_trail_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.58)
	_trail_node.mesh = _trail_im
	_trail_node.material_override = _trail_mat
	_trail_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_node.visible = false
	add_child(_trail_node)


func _build_glider_wing() -> void:
	add_child(_glider_node)
	var sail_st := SurfaceTool.new()
	sail_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var apex := Vector3(0.0, 0.72, -1.95)
	var left_tip := Vector3(-2.65, 0.56, 0.35)
	var right_tip := Vector3(2.65, 0.56, 0.35)
	var keel_back := Vector3(0.0, 0.68, 0.05)
	for tri in [[apex, left_tip, keel_back], [apex, keel_back, right_tip]]:
		for v in tri:
			sail_st.add_vertex(v)
	sail_st.generate_normals()
	var sail_mat := StandardMaterial3D.new()
	sail_mat.albedo_color = Color("ffcb69")
	sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sail_mat.roughness = 0.42
	sail_mat.emission_enabled = true
	sail_mat.emission = Color("6b4b12")
	var sail := MeshInstance3D.new()
	sail.mesh = sail_st.commit()
	sail.material_override = sail_mat
	_glider_node.add_child(sail)

	var bar_mat := StandardMaterial3D.new()
	bar_mat.albedo_color = Color("1f2e33")
	bar_mat.metallic = 0.72
	bar_mat.roughness = 0.3
	var bar_parts: Array = [
		[Vector3(0.0, -0.35, -0.58), Vector3(1.15, 0.032, 0.032), Vector3.ZERO],
		[Vector3(-0.56, 0.24, -0.62), Vector3(0.03, 1.22, 0.03), Vector3(0.0, 0.0, -0.14)],
		[Vector3(0.56, 0.24, -0.62), Vector3(0.03, 1.22, 0.03), Vector3(0.0, 0.0, 0.14)],
		[Vector3(0.0, 0.86, -0.82), Vector3(0.04, 0.04, 1.85), Vector3.ZERO],
	]
	for spec in bar_parts:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = spec[1]
		m.mesh = bm
		m.material_override = bar_mat
		m.position = spec[0]
		m.rotation = spec[2]
		_glider_node.add_child(m)
	_glider_node.visible = false


func _build_launch_pad() -> void:
	for c in _pad_root.get_children():
		c.queue_free()
	var site_2d: Vector2 = GLIDER_SITES[0]["at"]
	var base := Vector3(site_2d.x, 0.0, -site_2d.y)
	base.y = game.town.level(base)

	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color("c9d3d6")
	pole_mat.metallic = 0.65
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.045
	pm.bottom_radius = 0.06
	pm.height = 3.1
	pole.mesh = pm
	pole.material_override = pole_mat
	pole.position = base + Vector3(2.4, 1.55, 0.0)
	_pad_root.add_child(pole)

	var sock := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.08
	sm.bottom_radius = 0.18
	sm.height = 0.95
	sock.mesh = sm
	var sock_mat := StandardMaterial3D.new()
	sock_mat.albedo_color = Color("ff7b47")
	sock.material_override = sock_mat
	sock.position = base + Vector3(2.9, 2.95, 0.0)
	sock.rotation.z = PI * 0.5
	_pad_root.add_child(sock)

	var lbl := Label3D.new()
	lbl.font = CN
	lbl.font_size = 38
	lbl.pixel_size = 0.0040
	lbl.outline_size = 8
	lbl.modulate = GOLD
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = base + Vector3(2.4, 3.35, 0.0)
	lbl.text = "滑翔翼起飞台"
	lbl.visibility_range_end = 30.0
	_pad_root.add_child(lbl)


func _build_thermals() -> void:
	for c in _thermals_root.get_children():
		c.queue_free()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.85, 0.45, 0.14)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for t2 in THERMALS:
		var base := Vector3(t2.x, 0.0, -t2.y)
		base.y = maxf(game.town.level(base), 0.0)
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = THERMAL_RADIUS * 0.85
		cm.bottom_radius = THERMAL_RADIUS
		cm.height = THERMAL_HEIGHT
		cm.radial_segments = 20
		cyl.mesh = cm
		cyl.material_override = mat
		cyl.position = base + Vector3(0.0, THERMAL_HEIGHT * 0.5, 0.0)
		cyl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_thermals_root.add_child(cyl)
	_thermals_root.visible = false


func blocks_movement() -> bool:
	return glider_active or (paper_active and paper_chase)


func handles_escape() -> bool:
	return glider_active or (paper_active and paper_chase)


func nearby_pad() -> int:
	if glider_active or paper_active or game.mode != "walk" or game.flight.active:
		return -1
	var p: Vector3 = game.avatar.position
	var p2 := Vector2(p.x, -p.z)
	if p2.distance_to(GLIDER_SITES[0]["at"]) <= PAD_REACH:
		return 0
	return -1


# --- Paper Airplane ---

func throw_paper_plane() -> void:
	if glider_active:
		return
	var was_chasing := paper_chase
	var fwd: Vector3 = -game.cam.global_basis.z.normalized()
	fwd.y = clampf(fwd.y + 0.16, 0.06, 0.52)
	fwd = fwd.normalized()
	paper_origin = game.avatar.position + Vector3.UP * 1.48 + fwd * 0.6
	paper_pos = paper_origin
	paper_vel = fwd * 13.5
	paper_dist = 0.0
	paper_landed = false
	_paper_land_timer = 0.0
	_paper_trail.clear()
	_paper_trail.append(paper_pos)
	paper_active = true
	if not was_chasing:
		paper_chase = false
	_paper_node.visible = true
	_trail_node.visible = true
	_paper_node.position = paper_pos
	_paper_node.look_at(paper_pos + fwd, Vector3.UP)
	if manager:
		manager.play_sfx("whoosh", 1.25, -13.0)
	game.inform("纸飞机已掷出！按 Tab 切换跟飞镜头 · G 重掷")


func toggle_paper_chase() -> void:
	if not paper_active:
		return
	if not paper_chase:
		_paper_saved_cam = game.cam.transform
		_paper_saved_fov = game.cam.fov
		_paper_saved_hero = game.hero.visible
		paper_chase = true
	else:
		_end_paper_chase()


func _end_paper_chase() -> void:
	if not paper_chase:
		return
	paper_chase = false
	game.cam.transform = _paper_saved_cam
	game.cam.fov = _paper_saved_fov
	game.hero.visible = _paper_saved_hero
	game.cam.reset_physics_interpolation()


func _finish_paper_plane() -> void:
	if paper_landed:
		return
	paper_landed = true
	_paper_land_timer = 1.6
	var rec: Dictionary = manager.store.record_paper_flight(paper_dist)
	var tag := "（新纪录！）" if bool(rec["is_pb"]) else "（最佳 %.1f m）" % float(rec["best"])
	game.inform("纸飞机滑翔 %.1f m %s" % [paper_dist, tag])


# --- Hang-Glider ---

func start_glider(site_idx := 0) -> bool:
	if glider_active:
		return false
	if paper_chase:
		_end_paper_chase()
	if game.flight.active:
		game.flight.toggle(game)

	glider_site_idx = clampi(site_idx, 0, GLIDER_SITES.size() - 1)
	var site: Dictionary = GLIDER_SITES[glider_site_idx]
	_glider_saved_cam = game.cam.transform
	_glider_saved_fov = game.cam.fov
	_glider_saved_hud = game.hud.visible
	_glider_saved_hero = game.hero.visible
	_glider_saved_mouse = Input.mouse_mode

	var p2: Vector2 = site["at"]
	var ground_p := Vector3(p2.x, 0.0, -p2.y)
	var fy: float = maxf(game.town.level(ground_p), game.clearance.floor_y(game, ground_p))
	glider_pos = Vector3(ground_p.x, minf(game.flight.CEILING - 10.0, fy + float(site["agl"])), ground_p.z)
	glider_origin = glider_pos
	glider_yaw = float(site["yaw"])
	glider_pitch = -0.05
	glider_bank = 0.0
	glider_speed = 13.5
	glider_vspeed = -0.6
	glider_dist = 0.0
	glider_in_thermal = false
	glider_active = true

	game.hud.hide()
	game.hero.hide()
	_glider_node.visible = true
	_thermals_root.visible = true
	_update_glider_camera()
	if manager:
		manager.play_sfx("whoosh", 0.78, -10.0)
	game.inform("滑翔翼已起飞！W/S 俯仰 · A/D 盘旋 · 寻找金色上升气流")
	return true


func stop_glider(land_at_current := false) -> void:
	if not glider_active:
		return
	glider_active = false
	_glider_node.visible = false
	_thermals_root.visible = false
	var rec: Dictionary = manager.store.record_glider_flight(glider_dist)
	var tag := "（新纪录！）" if bool(rec["is_pb"]) else "（最佳 %.0f m）" % float(rec["best"])
	if game.session and glider_dist >= 250.0:
		game.session.d.cash = int(game.session.d.cash) + 10
		game.session.changed()
		game.session.post("校园滑翔  ·  飞行 %.0f m %s +10 币" % [glider_dist, tag])
	else:
		game.inform("滑翔降落  ·  飞行 %.0f m %s" % [glider_dist, tag])

	game.cam.transform = _glider_saved_cam
	game.cam.fov = _glider_saved_fov
	game.hud.visible = _glider_saved_hud
	game.hero.visible = _glider_saved_hero
	if land_at_current and not game.session:
		var landing := Vector2(glider_pos.x, -glider_pos.z)
		if game.travel_to(landing, glider_yaw) < 0.0:
			pass
	game.cam.reset_physics_interpolation()
	if not game.headless_test and game.get_window().has_focus():
		Input.mouse_mode = _glider_saved_mouse


func _update_glider_camera() -> void:
	var rot := Basis.from_euler(Vector3(glider_pitch, glider_yaw, glider_bank * 0.45))
	game.cam.transform = Transform3D(rot, glider_pos)
	game.cam.fov = lerpf(56.0, 68.0, clampf((glider_speed - 10.0) / 14.0, 0.0, 1.0))
	_glider_node.transform = game.cam.transform
	game.cam.reset_physics_interpolation()
	game.trees.update_view(glider_pos)
	game.town.meadow.follow(glider_pos)


func tick(dt: float) -> void:
	_pad_root.visible = game.hud.visible and not game.photo.active and not glider_active

	if paper_active:
		if not paper_landed:
			var speed := paper_vel.length()
			if speed > 0.1:
				var lift: float = clampf(speed * 0.72, 0.0, 9.2)
				var grav: float = 9.8 - lift
				var drag_force := 0.24 * speed
				var next_vel := paper_vel
				next_vel.y -= grav * dt
				var dir := next_vel.normalized()
				var next_speed := maxf(3.2, next_vel.length() - drag_force * dt)
				paper_vel = dir * next_speed
				var next_pos := paper_pos + paper_vel * dt
				var floor_y: float = maxf(game.town.level(next_pos), game.clearance.floor_y(game, next_pos))
				var ray := PhysicsRayQueryParameters3D.create(paper_pos, next_pos, 1)
				var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
				if not hit.is_empty():
					paper_pos = hit.position
					_finish_paper_plane()
				elif next_pos.y <= floor_y + 0.08:
					next_pos.y = floor_y + 0.08
					paper_pos = next_pos
					_finish_paper_plane()
				else:
					paper_pos = next_pos
					paper_dist = Vector2(paper_pos.x - paper_origin.x, paper_pos.z - paper_origin.z).length()
					_paper_node.position = paper_pos
					_paper_node.look_at(paper_pos + paper_vel.normalized(), Vector3.UP)
					_paper_trail.append(paper_pos)
					if _paper_trail.size() > 64:
						_paper_trail.remove_at(0)
					_rebuild_trail()
		else:
			_paper_land_timer -= dt
			if _paper_land_timer <= 0.0:
				_end_paper_chase()
				paper_active = false
				_paper_node.visible = false
				_trail_node.visible = false
				_trail_im.clear_surfaces()

		if paper_chase:
			var back := -paper_vel.normalized() if paper_vel.length_squared() > 0.1 else Vector3.BACK
			game.cam.position = paper_pos + back * 2.4 + Vector3.UP * 0.75
			game.cam.look_at(paper_pos, Vector3.UP)
			game.cam.reset_physics_interpolation()

	if glider_active:
		var pitch_in: float = float(game.key(KEY_S)) - float(game.key(KEY_W))
		var turn_in: float = float(game.key(KEY_A)) - float(game.key(KEY_D))
		glider_pitch = clampf(glider_pitch + pitch_in * dt * 0.75, -0.45, 0.25)
		glider_bank = lerpf(glider_bank, turn_in * 0.62, 1.0 - exp(-dt * 4.2))
		glider_yaw += glider_bank * dt * 1.15

		# Dive gains speed, flare trades speed for slight climb.
		var target_speed: float = lerpf(24.0, 8.5, (glider_pitch + 0.45) / 0.70)
		glider_speed = lerpf(glider_speed, target_speed, 1.0 - exp(-dt * 1.8))

		# Thermal updraft check
		var p2 := Vector2(glider_pos.x, -glider_pos.z)
		glider_in_thermal = false
		for t2 in THERMALS:
			if p2.distance_to(t2) <= THERMAL_RADIUS:
				glider_in_thermal = true
				break
		var sink := -1.1 - maxf(0.0, -glider_pitch) * 4.8 + maxf(0.0, glider_pitch) * 2.5
		if glider_in_thermal:
			sink += 6.5
		glider_vspeed = lerpf(glider_vspeed, sink, 1.0 - exp(-dt * 2.5))

		var fwd := Vector3(-sin(glider_yaw), 0.0, -cos(glider_yaw))
		var vel := fwd * glider_speed + Vector3.UP * glider_vspeed
		vel = game.boundary.guide(glider_pos, vel, true)
		var next_p := glider_pos + vel * dt
		next_p = game.boundary.limit(next_p)
		next_p.y = minf(next_p.y, game.flight.CEILING - 4.0)
		var ground_y: float = maxf(game.town.level(next_p), game.clearance.floor_y(game, next_p))
		if next_p.y <= ground_y + 1.4:
			glider_pos = Vector3(next_p.x, ground_y + 1.4, next_p.z)
			stop_glider(true)
			return
		glider_dist += Vector2(next_p.x - glider_pos.x, next_p.z - glider_pos.z).length()
		glider_pos = next_p
		_update_glider_camera()
		game.extras.update_local(dt, glider_pos, game.town)


func _rebuild_trail() -> void:
	_trail_im.clear_surfaces()
	if _paper_trail.size() < 2:
		return
	_trail_im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _trail_mat)
	for pt in _paper_trail:
		_trail_im.surface_add_vertex(pt)
	_trail_im.surface_end()


func handle_input(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if glider_active:
			if k == KEY_ESCAPE or k == KEY_E or k == KEY_Z:
				stop_glider(false)
				return true
			return k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE]
		if paper_active:
			if k == KEY_TAB:
				toggle_paper_chase()
				return true
			if paper_chase and k == KEY_ESCAPE:
				_end_paper_chase()
				return true
			if k == KEY_G:
				throw_paper_plane()
				return true
	return false


func draw_hud(canvas: Control) -> void:
	var w: float = canvas.size.x
	var h: float = canvas.size.y
	var sb := StyleBoxFlat.new()
	sb.bg_color = GLASS
	sb.set_corner_radius_all(14)
	sb.border_color = Color(GOLD, 0.55)
	sb.set_border_width_all(1)

	if glider_active:
		var alt: float = maxf(0.0, glider_pos.y - maxf(game.town.level(glider_pos), game.clearance.floor_y(game, glider_pos)))
		var bar := Rect2(w * 0.5 - 310.0, h - 118.0, 620.0, 78.0)
		canvas.draw_style_box(sb, bar)
		canvas.draw_string(CN, Vector2(bar.position.x + 22.0, bar.position.y + 30.0), "校园滑翔翼" + ("  ·  上升气流！" if glider_in_thermal else ""), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, MINT if glider_in_thermal else GOLD)
		canvas.draw_string(NUM, Vector2(bar.position.x + 22.0, bar.position.y + 64.0), "%d km/h" % roundi(glider_speed * 3.6), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, PAPER)
		canvas.draw_string(NUM, Vector2(bar.position.x + 190.0, bar.position.y + 64.0), "%.1f m" % alt, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 28, MINT)
		canvas.draw_string(NUM, Vector2(bar.position.x + 330.0, bar.position.y + 64.0), "%+.1f m/s" % glider_vspeed, HORIZONTAL_ALIGNMENT_CENTER, 130.0, 26, MINT if glider_vspeed >= 0.0 else PAPER)
		canvas.draw_string(NUM, Vector2(bar.end.x - 140.0, bar.position.y + 64.0), "%.0f m" % glider_dist, HORIZONTAL_ALIGNMENT_RIGHT, 118.0, 28, GOLD)
		canvas.draw_string(CN, Vector2(bar.end.x - 320.0, bar.position.y + 29.0), "W/S 俯仰 · A/D 盘旋 · E/Esc 降落", HORIZONTAL_ALIGNMENT_RIGHT, 298.0, 15, Color("c4d4d2"))
		return

	if paper_active:
		var box := Rect2(w * 0.5 - 245.0, 42.0, 490.0, 56.0)
		sb.border_color = Color(MINT, 0.55)
		canvas.draw_style_box(sb, box)
		var txt := "纸飞机飞行中  %.1f m  ·  Tab 跟飞  ·  G 重掷" % paper_dist
		if paper_landed:
			txt = "纸飞机落地  %.1f m  ·  G 再掷一架" % paper_dist
		canvas.draw_string(CN, Vector2(box.position.x, box.position.y + 36.0), txt, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 19, PAPER)
