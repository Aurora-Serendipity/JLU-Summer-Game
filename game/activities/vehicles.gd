extends Node3D
## Seasonal & Campus Vehicle Expansion:
## - Summer/all-season Rowing Boat on Qing Lake & Yan Lake (surface == 6)
## - Winter frozen-lake Ice Skating with momentum glide & spin tricks
## - Deployable Electric Scooter / Skateboard anywhere on walkable campus ground
## Zero physics colliders on docks, boat, scooter, or visual effects.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const Bindings := preload("res://ui/bindings.gd")

const PAPER := Color("fffaf0")
const GOLD := Color("ffcc73")
const MINT := Color("71e5cf")
const ICE := Color("bde6ff")
const INK := Color("0f1d22")
const GLASS := Color(0.024, 0.054, 0.074, 0.86)

const DOCK_REACH := 4.4
# All 3 docks verified against survey.jlu: stand on walkable shore (1/2/3), launch on open water (6).
const DOCKS := [
	{"id": "north_qinghu", "name": "北清湖游船码头", "lake": "qinghu", "stand": Vector2(82.0, 569.5), "launch": Vector2(82.0, 576.5), "yaw": 0.0},
	{"id": "south_qinghu", "name": "南清湖西岸码头", "lake": "qinghu", "stand": Vector2(11.5, 740.0), "launch": Vector2(19.0, 740.0), "yaw": -PI * 0.5},
	{"id": "yanhu", "name": "晏湖荷畔码头", "lake": "yanhu", "stand": Vector2(-1297.5, 1085.0), "launch": Vector2(-1307.0, 1085.0), "yaw": PI * 0.5},
]

var game
var manager

var active_kind := ""  # "" | "boat" | "skate" | "scooter"
var active_dock := 0
var trip_dist := 0.0
var skate_tricks := 0
var scooter_battery := 100.0
var vel := Vector3.ZERO
var _speed_scalar := 0.0
var _steer := 0.0
var _lean := 0.0
var oar_phase := 0.0
var spin_timer := 0.0
var _base_heading := 0.0
var _sfx_cd := 0.0
var _wake_cd := 0.0
var _wheel_spin := 0.0
var _prev_hero_vis := true
var _prev_contact_vis := true

# Dock visuals
var _docks_root := Node3D.new()
var _dock_labels: Array[Label3D] = []

# Vehicle rigs
var _boat_node := Node3D.new()
var _oar_l := Node3D.new()
var _oar_r := Node3D.new()
var _scooter_node := Node3D.new()
var _scooter_wheels: Array[MeshInstance3D] = []
var _scooter_led_mat := StandardMaterial3D.new()
var _skate_blade_l := Node3D.new()
var _skate_blade_r := Node3D.new()
var _skate_trail_node := MeshInstance3D.new()
var _skate_im := ImmediateMesh.new()
var _skate_mat := StandardMaterial3D.new()
var _skate_trail: Array[Vector3] = []
var _ripples: Array[Dictionary] = []


func _ready() -> void:
	add_child(_docks_root)
	_build_boat_rig()
	_build_scooter_rig()
	_build_skate_blades()
	_skate_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_skate_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_skate_mat.albedo_color = Color(0.88, 0.96, 1.0, 0.65)
	_skate_trail_node.mesh = _skate_im
	_skate_trail_node.material_override = _skate_mat
	_skate_trail_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skate_trail_node.visible = false
	add_child(_skate_trail_node)


func setup_world() -> void:
	_build_docks()


func _make_mat(hex: String, rough := 0.72, metal := 0.0, emissive := "", e_mult := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = rough
	m.metallic = metal
	if emissive != "":
		m.emission_enabled = true
		m.emission = Color(emissive)
		m.emission_energy_multiplier = e_mult
	return m


func _add_box(parent: Node3D, sz: Vector3, pos: Vector3, mat: StandardMaterial3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m


func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: StandardMaterial3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 14
	m.mesh = cm
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m


func _build_docks() -> void:
	for c in _docks_root.get_children():
		c.queue_free()
	_dock_labels.clear()

	var wood := _make_mat("6a4a30", 0.85)
	var rope := _make_mat("c9b38c", 0.92)
	var lamp_mat := _make_mat("ffd38a", 0.28, 0.0, "ffb657", 1.1)

	for i in DOCKS.size():
		var d: Dictionary = DOCKS[i]
		var s2: Vector2 = d["stand"]
		var l2: Vector2 = d["launch"]
		var stand := Vector3(s2.x, 0.0, -s2.y)
		stand.y = game.town.level(stand)
		var dir := Vector3(l2.x - s2.x, 0.0, -(l2.y - s2.y)).normalized()
		var side := dir.cross(Vector3.UP).normalized()

		var group := Node3D.new()
		group.position = stand + side * 1.25 - dir * 0.2
		_docks_root.add_child(group)

		_add_cyl(group, 0.11, 0.13, 1.02, Vector3(0.0, 0.51, 0.0), wood)
		_add_cyl(group, 0.15, 0.15, 0.10, Vector3(0.0, 0.82, 0.0), rope)
		_add_cyl(group, 0.09, 0.09, 0.14, Vector3(0.0, 1.09, 0.0), lamp_mat)
		_add_cyl(group, 0.06, 0.06, 0.45, Vector3(-side.x * 0.28, 0.225, -side.z * 0.28), rope)

		var lbl := Label3D.new()
		lbl.font = CN
		lbl.font_size = 44
		lbl.pixel_size = 0.0048
		lbl.outline_size = 8
		lbl.modulate = GOLD
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0.0, 1.62, 0.0)
		lbl.text = "湖畔划船码头"
		lbl.visibility_range_end = 34.0
		group.add_child(lbl)
		_dock_labels.append(lbl)


func _build_boat_rig() -> void:
	# Cedar wooden rowboat (~3.6 m long, ~1.28 m beam), bow facing -Z.
	add_child(_boat_node)
	var hull_mat := _make_mat("7e5030", 0.72)
	var trim_mat := _make_mat("a67146", 0.65)
	var dark_wood := _make_mat("4f311c", 0.82)
	var cushion := _make_mat("3a6e6b", 0.88)
	var lantern_mat := _make_mat("ffe099", 0.25, 0.0, "ffbe55", 1.5)
	var oar_wood := _make_mat("c79d6c", 0.68)

	# Bottom floor planks
	_add_box(_boat_node, Vector3(1.06, 0.09, 2.30), Vector3(0.0, 0.06, 0.0), dark_wood)
	# Tapered bow & stern hull caps
	_add_box(_boat_node, Vector3(0.76, 0.32, 0.72), Vector3(0.0, 0.20, -1.28), hull_mat, Vector3(-0.14, 0.0, 0.0))
	_add_box(_boat_node, Vector3(0.36, 0.34, 0.56), Vector3(0.0, 0.24, -1.66), hull_mat, Vector3(-0.22, 0.0, 0.0))
	_add_box(_boat_node, Vector3(0.84, 0.30, 0.62), Vector3(0.0, 0.19, 1.24), hull_mat, Vector3(0.10, 0.0, 0.0))
	# Left & right side walls + gunwale trim
	for sx in [-1.0, 1.0]:
		_add_box(_boat_node, Vector3(0.09, 0.42, 2.50), Vector3(sx * 0.56, 0.26, 0.0), hull_mat, Vector3(0.0, 0.0, -sx * 0.18))
		_add_box(_boat_node, Vector3(0.12, 0.06, 2.54), Vector3(sx * 0.61, 0.48, 0.0), trim_mat)
		# Curved diagonal bow/stern strakes
		_add_box(_boat_node, Vector3(0.08, 0.38, 0.76), Vector3(sx * 0.36, 0.30, -1.42), hull_mat, Vector3(0.0, sx * 0.46, 0.0))
		_add_box(_boat_node, Vector3(0.08, 0.34, 0.58), Vector3(sx * 0.43, 0.27, 1.32), hull_mat, Vector3(0.0, -sx * 0.34, 0.0))
	# Benches & bow lantern
	_add_box(_boat_node, Vector3(1.06, 0.06, 0.38), Vector3(0.0, 0.31, 0.0), trim_mat)
	_add_box(_boat_node, Vector3(0.78, 0.05, 0.30), Vector3(0.0, 0.33, 0.0), cushion)
	_add_box(_boat_node, Vector3(0.92, 0.06, 0.32), Vector3(0.0, 0.30, -0.82), trim_mat)
	_add_box(_boat_node, Vector3(0.92, 0.06, 0.32), Vector3(0.0, 0.30, 0.90), trim_mat)
	_add_cyl(_boat_node, 0.02, 0.025, 0.36, Vector3(0.0, 0.54, -1.72), dark_wood)
	_add_cyl(_boat_node, 0.065, 0.055, 0.14, Vector3(0.0, 0.74, -1.72), lantern_mat)

	# Articulated left & right oars
	for side_info in [[-1.0, _oar_l], [1.0, _oar_r]]:
		var sx: float = side_info[0]
		var pivot: Node3D = side_info[1]
		pivot.position = Vector3(sx * 0.62, 0.49, -0.18)
		_boat_node.add_child(pivot)
		_add_cyl(pivot, 0.022, 0.024, 1.85, Vector3(sx * 0.58, -0.02, 0.0), oar_wood, Vector3(0.0, 0.0, sx * 1.48))
		_add_box(pivot, Vector3(0.42, 0.032, 0.16), Vector3(sx * 1.46, -0.08, 0.0), oar_wood, Vector3(0.0, 0.0, sx * 0.12))
	_boat_node.visible = false


func _build_scooter_rig() -> void:
	# Sleek campus electric scooter (~1.05 m long), facing -Z.
	add_child(_scooter_node)
	var deck_mat := _make_mat("222c33", 0.45, 0.35)
	var metal_mat := _make_mat("485861", 0.32, 0.75)
	var rubber_mat := _make_mat("181c1f", 0.90)
	var headlight_mat := _make_mat("fff2cc", 0.2, 0.0, "ffd27d", 1.8)
	var taillight_mat := _make_mat("ff5d47", 0.2, 0.0, "ff3f2e", 1.4)
	_scooter_led_mat = _make_mat("71e5cf", 0.22, 0.0, "46cfb8", 1.6)

	_add_box(_scooter_node, Vector3(0.24, 0.055, 0.88), Vector3(0.0, 0.11, 0.0), deck_mat)
	for sx in [-1.0, 1.0]:
		_add_box(_scooter_node, Vector3(0.018, 0.026, 0.78), Vector3(sx * 0.126, 0.105, 0.0), _scooter_led_mat)
	_add_box(_scooter_node, Vector3(0.16, 0.028, 0.02), Vector3(0.0, 0.125, 0.45), taillight_mat)

	# Steering stem + T-handlebar
	_add_cyl(_scooter_node, 0.022, 0.026, 0.96, Vector3(0.0, 0.58, -0.34), metal_mat, Vector3(-0.08, 0.0, 0.0))
	_add_cyl(_scooter_node, 0.020, 0.020, 0.48, Vector3(0.0, 1.03, -0.30), metal_mat, Vector3(0.0, 0.0, PI * 0.5))
	_add_box(_scooter_node, Vector3(0.11, 0.05, 0.06), Vector3(0.0, 0.99, -0.36), headlight_mat)
	for sx in [-1.0, 1.0]:
		_add_cyl(_scooter_node, 0.024, 0.024, 0.11, Vector3(sx * 0.23, 1.03, -0.30), rubber_mat, Vector3(0.0, 0.0, PI * 0.5))

	# Front & rear wheels
	_scooter_wheels.clear()
	for z_off in [-0.42, 0.40]:
		var wheel: MeshInstance3D = _add_cyl(_scooter_node, 0.105, 0.105, 0.065, Vector3(0.0, 0.105, z_off), rubber_mat, Vector3(0.0, 0.0, PI * 0.5))
		_scooter_wheels.append(wheel)
	_scooter_node.visible = false


func _build_skate_blades() -> void:
	var steel := _make_mat("d9ecf5", 0.18, 0.92, "8dc7e8", 0.25)
	var holder := _make_mat("eef7fc", 0.38)
	for blade in [_skate_blade_l, _skate_blade_r]:
		add_child(blade)
		_add_box(blade, Vector3(0.012, 0.036, 0.30), Vector3(0.0, -0.068, -0.02), steel)
		_add_box(blade, Vector3(0.048, 0.018, 0.22), Vector3(0.0, -0.044, -0.02), holder)
		blade.visible = false


func is_active() -> bool:
	return active_kind != ""


func active_dock_stand() -> Vector2:
	if active_dock >= 0 and active_dock < DOCKS.size():
		return DOCKS[active_dock]["stand"]
	return DOCKS[0]["stand"]


func nearby_dock() -> int:
	if is_active() or game.mode != "walk" or game.flight.active:
		return -1
	var p: Vector3 = game.avatar.position
	var p2 := Vector2(p.x, -p.z)
	for i in DOCKS.size():
		var stand: Vector2 = DOCKS[i]["stand"]
		if p2.distance_to(stand) <= DOCK_REACH:
			return i
	return -1


func _is_open_water(p: Vector3, margin := 1.1) -> bool:
	if game.town.surface(p) != 6:
		return false
	for off in [Vector3(margin, 0, 0), Vector3(-margin, 0, 0), Vector3(0, 0, margin), Vector3(0, 0, -margin)]:
		if game.town.surface(p + off) != 6:
			return false
	return true


func _spawn_ripple(pos: Vector3, col: Color, max_r := 1.6, dur := 1.1) -> void:
	var inst := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 1.0
	torus.rings = 24
	torus.ring_segments = 6
	inst.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	inst.material_override = mat
	inst.position = Vector3(pos.x, pos.y + 0.03, pos.z)
	inst.scale = Vector3(0.12, 0.03, 0.12)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	_ripples.append({"node": inst, "mat": mat, "age": 0.0, "dur": dur, "max_r": max_r, "base_a": col.a})


func start_dock_activity(dock_idx: int) -> bool:
	if game.climate and game.climate.season == 3:
		return start_skating(dock_idx, false)
	return start_boat(dock_idx)


func start_boat(dock_idx := 0) -> bool:
	if is_active():
		stop_vehicle()
	if game.flight.active:
		game.flight.toggle(game)
	active_dock = clampi(dock_idx, 0, DOCKS.size() - 1)
	var d: Dictionary = DOCKS[active_dock]
	var l2: Vector2 = d["launch"]
	var pos := Vector3(l2.x, 0.0, -l2.y)
	pos.y = game.town.level(pos) + 0.04
	active_kind = "boat"
	trip_dist = 0.0
	vel = Vector3.ZERO
	_speed_scalar = 0.0
	oar_phase = 0.0
	_sfx_cd = 0.0
	_wake_cd = 0.0
	_prev_hero_vis = game.hero.visible
	_prev_contact_vis = game.contact.visible
	game.avatar.position = pos
	game.avatar.velocity = Vector3.ZERO
	game.heading = float(d["yaw"])
	game.yaw = game.heading
	game.pitch = -0.22
	game.look_delay = 0.0
	game.focus = pos
	game.hero.visible = true
	game.contact.visible = false
	_boat_node.visible = true
	_boat_node.position = pos
	_boat_node.rotation = Vector3(0.0, game.heading, 0.0)
	_scooter_node.visible = false
	_skate_blade_l.visible = false
	_skate_blade_r.visible = false
	_skate_trail_node.visible = false
	game.follow(1.5)
	game.cam.reset_physics_interpolation()
	manager.play_sfx("oar_splash", 1.0, -10.0)
	game.inform("已登上%s木船！W/S 划桨 · A/D 转向 · E/Esc 上岸" % String(d["name"]))
	return true


func start_skating(dock_idx := 0, force_winter := false) -> bool:
	if is_active():
		stop_vehicle()
	if game.flight.active:
		game.flight.toggle(game)
	if force_winter and game.climate and not game.session:
		game.climate.season = 3
		game.climate.apply(0.0, true)
	active_dock = clampi(dock_idx, 0, DOCKS.size() - 1)
	var d: Dictionary = DOCKS[active_dock]
	var l2: Vector2 = d["launch"]
	var pos := Vector3(l2.x, 0.0, -l2.y)
	pos.y = game.town.level(pos) + 0.02
	active_kind = "skate"
	trip_dist = 0.0
	skate_tricks = 0
	vel = Vector3.ZERO
	_speed_scalar = 0.0
	spin_timer = 0.0
	_sfx_cd = 0.0
	_wake_cd = 0.0
	_skate_trail.clear()
	_skate_trail.append(pos + Vector3.UP * 0.04)
	_prev_hero_vis = game.hero.visible
	_prev_contact_vis = game.contact.visible
	game.avatar.position = pos
	game.avatar.velocity = Vector3.ZERO
	game.heading = float(d["yaw"])
	game.yaw = game.heading
	game.pitch = -0.18
	game.look_delay = 0.0
	game.focus = pos
	game.hero.visible = true
	game.contact.visible = true
	_boat_node.visible = false
	_scooter_node.visible = false
	_skate_blade_l.visible = true
	_skate_blade_r.visible = true
	_skate_trail_node.visible = true
	_update_skate_visuals(pos, game.heading, 0.0)
	game.follow(1.5)
	game.cam.reset_physics_interpolation()
	manager.play_sfx("ice_skate", 1.0, -10.0)
	game.inform("冬日冰面溜冰！W/S 推蹬刹车 · A/D 压刃 · 空格 花样旋转 · E/Esc 上岸")
	return true


func toggle_scooter() -> bool:
	if active_kind == "scooter":
		stop_vehicle()
		return true
	if is_active():
		return false
	if game.mode != "walk" or game.flight.active:
		return false
	if game.town.surface(game.avatar.position) not in [1, 2, 3]:
		game.inform("请先回到可通行的路面上再展开滑板车")
		return false
	active_kind = "scooter"
	trip_dist = 0.0
	_speed_scalar = 0.0
	_steer = 0.0
	_lean = 0.0
	_sfx_cd = 0.0
	_prev_hero_vis = game.hero.visible
	_prev_contact_vis = game.contact.visible
	game.contact.visible = false
	_scooter_node.visible = true
	_boat_node.visible = false
	_skate_blade_l.visible = false
	_skate_blade_r.visible = false
	_skate_trail_node.visible = false
	_scooter_node.position = game.avatar.position
	_scooter_node.rotation = Vector3(0.0, game.heading, 0.0)
	manager.play_sfx("scooter_hum", 1.05, -12.0)
	game.inform("电动滑板车已展开！W/S 加减速 · A/D 转向 · X/E/Esc 收起")
	return true


func stop_vehicle() -> void:
	if not is_active():
		return
	var kind: String = active_kind
	var dist: float = trip_dist
	var tricks: int = skate_tricks
	active_kind = ""
	vel = Vector3.ZERO
	_speed_scalar = 0.0
	_steer = 0.0
	_lean = 0.0
	spin_timer = 0.0
	_boat_node.visible = false
	_scooter_node.visible = false
	_skate_blade_l.visible = false
	_skate_blade_r.visible = false
	_skate_trail_node.visible = false
	_skate_im.clear_surfaces()
	_skate_trail.clear()
	game.speed = 0.0
	game.lean = 0.0
	game.contact.visible = true
	game.hero.visible = _prev_hero_vis

	if kind == "boat":
		manager.store.record_boat_trip(dist)
		var d: Dictionary = DOCKS[active_dock]
		game.travel_to(d["stand"], float(d["yaw"]) + PI)
		game.inform("已靠岸上船  ·  本次划行 %.0f m" % dist)
	elif kind == "skate":
		manager.store.record_skate_session(dist, tricks)
		var d: Dictionary = DOCKS[active_dock]
		game.travel_to(d["stand"], float(d["yaw"]) + PI)
		game.inform("已离开冰面  ·  滑行 %.0f m · 花样 %d 次" % [dist, tricks])
	elif kind == "scooter":
		manager.store.record_scooter_ride(dist)
		game.update_pose(0.0)
		game.inform("已收起电动滑板车  ·  骑行 %.0f m" % dist)


func handle_input(e: InputEvent) -> bool:
	if not is_active():
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if k == KEY_ESCAPE or k == KEY_E:
			stop_vehicle()
			return true
		if active_kind == "scooter" and k == KEY_X:
			stop_vehicle()
			return true
		if active_kind == "skate" and k == KEY_SPACE and spin_timer <= 0.0:
			spin_timer = 0.65
			_base_heading = game.heading
			skate_tricks += 1
			_spawn_ripple(game.avatar.position, Color(0.86, 0.96, 1.0, 0.72), 1.8, 0.85)
			manager.play_sfx("ice_skate", 1.25, -9.0)
			game.inform("冰面花样旋转！（第 %d 次）" % skate_tricks)
			return true
		# Allow global UI shortcuts (Map, Photo, Folio, Hub, Tour) while on a vehicle.
		if k in [KEY_K, KEY_T, KEY_P, KEY_M, KEY_J]:
			return false
		if Bindings.matches(e, "photo") or Bindings.matches(e, "map") or Bindings.matches(e, "folio"):
			return false
		return k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SPACE, KEY_SHIFT]
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and not game.headless_test:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return true
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			game.zoom = clampf(game.zoom + (-0.085 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 0.085), 0.67, 1.6)
			return true
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		game.yaw -= e.screen_relative.x * 0.0026 * game.look_speed
		game.pitch = clampf(game.pitch - e.screen_relative.y * 0.00225 * game.look_speed, -0.96, 0.36)
		game.look_delay = 1.26
		return true
	return false


func _update_skate_visuals(pos: Vector3, heading: float, hop: float) -> void:
	if game.hero and game.hero.rig:
		var rig: Skeleton3D = game.hero.rig
		var xf_l: Transform3D = rig.global_transform * rig.get_bone_global_pose(5)
		var xf_r: Transform3D = rig.global_transform * rig.get_bone_global_pose(12)
		_skate_blade_l.global_transform = xf_l
		_skate_blade_r.global_transform = xf_r
	else:
		_skate_blade_l.position = pos + Vector3(-0.12, hop + 0.08, 0.0)
		_skate_blade_r.position = pos + Vector3(0.12, hop + 0.08, 0.0)
		_skate_blade_l.rotation = Vector3(0.0, heading, 0.0)
		_skate_blade_r.rotation = Vector3(0.0, heading, 0.0)
	_skate_im.clear_surfaces()
	if _skate_trail.size() >= 2:
		_skate_im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _skate_mat)
		for pt in _skate_trail:
			_skate_im.surface_add_vertex(pt)
		_skate_im.surface_end()


func tick(dt: float) -> void:
	var show_docks: bool = game.hud.visible and not game.photo.active and not is_active()
	_docks_root.visible = show_docks
	var is_winter: bool = game.climate != null and game.climate.season == 3
	for lbl in _dock_labels:
		lbl.text = "冬日冰面溜冰" if is_winter else "湖畔划船码头"
		lbl.modulate = ICE if is_winter else GOLD

	# Animate expanding water / frost ripples
	for i in range(_ripples.size() - 1, -1, -1):
		var r: Dictionary = _ripples[i]
		r["age"] = float(r["age"]) + dt
		var u: float = float(r["age"]) / float(r["dur"])
		if u >= 1.0:
			(r["node"] as MeshInstance3D).queue_free()
			_ripples.remove_at(i)
			continue
		var rad: float = lerpf(0.12, float(r["max_r"]), 1.0 - pow(1.0 - u, 2.0))
		(r["node"] as MeshInstance3D).scale = Vector3(rad, 0.03, rad)
		(r["mat"] as StandardMaterial3D).albedo_color.a = float(r["base_a"]) * (1.0 - u)

	if not is_active():
		scooter_battery = minf(100.0, scooter_battery + dt * 6.5)
		return

	game.clock += dt
	game.look_delay = maxf(0.0, game.look_delay - dt)
	_sfx_cd = maxf(0.0, _sfx_cd - dt)
	_wake_cd = maxf(0.0, _wake_cd - dt)

	var throttle: float = float(Bindings.held("forward")) - float(Bindings.held("backward"))
	var turn: float = float(Bindings.held("left")) - float(Bindings.held("right"))

	if active_kind == "boat":
		_tick_boat(dt, throttle, turn)
	elif active_kind == "skate":
		_tick_skate(dt, throttle, turn)
	elif active_kind == "scooter":
		_tick_scooter(dt, throttle, turn)

	# Follow camera smoothly using main.gd's existing chase camera.
	var prev_mode: String = game.mode
	var prev_speed: float = game.speed
	game.mode = "walk"
	game.speed = absf(_speed_scalar) * 0.72
	if game.look_delay <= 0.0:
		game.yaw = lerp_angle(game.yaw, game.heading, 1.0 - exp(-dt * 3.8))
		game.pitch = lerpf(game.pitch, -0.20 if active_kind == "boat" else -0.17, 1.0 - exp(-dt * 2.2))
	game.follow(dt)
	game.mode = prev_mode
	game.speed = prev_speed
	game.trees.update_view(game.cam.position)
	game.town.meadow.follow(game.cam.position)
	game.extras.update_local(dt, game.avatar.position, game.town)


func _tick_boat(dt: float, throttle: float, turn: float) -> void:
	game.heading += turn * dt * 1.35 * (0.65 + 0.35 * clampf(absf(_speed_scalar) / 4.0, 0.0, 1.0))
	var target_spd: float = throttle * (6.2 if throttle >= 0.0 else 2.4)
	_speed_scalar = lerpf(_speed_scalar, target_spd, 1.0 - exp(-dt * (2.6 if absf(throttle) > 0.1 else 1.4)))
	var fwd := Vector3(-sin(game.heading), 0.0, -cos(game.heading))
	var pos: Vector3 = game.avatar.position
	var delta: Vector3 = fwd * _speed_scalar * dt
	var next_p: Vector3 = pos
	if _is_open_water(pos + delta, 1.1):
		next_p = pos + delta
	elif _is_open_water(Vector3(pos.x + delta.x, pos.y, pos.z), 1.1):
		next_p.x = pos.x + delta.x
		_speed_scalar *= 0.85
	elif _is_open_water(Vector3(pos.x, pos.y, pos.z + delta.z), 1.1):
		next_p.z = pos.z + delta.z
		_speed_scalar *= 0.85
	else:
		_speed_scalar *= 0.25

	var moved: float = Vector2(next_p.x - pos.x, next_p.z - pos.z).length()
	trip_dist += moved
	var bob_y: float = 0.025 * sin(game.clock * 2.1)
	next_p.y = game.town.level(next_p) + 0.04 + bob_y
	game.avatar.position = next_p

	var pitch_bob: float = 0.025 * sin(game.clock * 1.8) + _speed_scalar * 0.008
	var roll_bob: float = 0.022 * cos(game.clock * 1.5) - turn * 0.035
	_boat_node.position = next_p
	_boat_node.rotation = Vector3(pitch_bob, game.heading, roll_bob)

	# Animate oars sweeping & dipping
	var row_rate: float = (1.6 + absf(_speed_scalar) * 0.85) if absf(throttle) > 0.05 else 0.0
	if row_rate > 0.0:
		oar_phase = fposmod(oar_phase + dt * row_rate, TAU)
		if _sfx_cd <= 0.0:
			_sfx_cd = 1.05
			manager.play_sfx("oar_splash", randf_range(0.92, 1.08), -13.0)
	var sweep: float = sin(oar_phase) * 0.52
	var dip: float = cos(oar_phase) * 0.22 - 0.10
	_oar_l.rotation = Vector3(0.0, -sweep, dip)
	_oar_r.rotation = Vector3(0.0, sweep, -dip)

	if moved > 0.01 and _wake_cd <= 0.0:
		_wake_cd = 0.36
		var stern: Vector3 = next_p - fwd * 1.65
		stern.y = game.town.level(next_p)
		_spawn_ripple(stern, Color(0.92, 0.98, 1.0, 0.48), 1.85, 1.25)

	# Seat hips cleanly onto the center bench cushion (local z = 0).
	var boat_basis := Basis.from_euler(Vector3(pitch_bob, game.heading, roll_bob))
	game.hero.position = next_p + boat_basis * Vector3(0.0, -0.17, 0.14)
	game.hero.rotation = Vector3(pitch_bob, game.heading, roll_bob)
	game.hero.pose("sit", 1.0, 0.0, 0.0, 0.0, 0.0, game.clock)
	game.contact.visible = false


func _tick_skate(dt: float, throttle: float, turn: float) -> void:
	var hop := 0.0
	var display_heading: float = game.heading
	if spin_timer > 0.0:
		spin_timer = maxf(0.0, spin_timer - dt)
		var u: float = 1.0 - spin_timer / 0.65
		display_heading = _base_heading + u * TAU
		hop = sin(u * PI) * 0.42
	else:
		game.heading += turn * dt * 2.15

	var fwd := Vector3(-sin(game.heading), 0.0, -cos(game.heading))
	var push_boost: float = 1.25 if Bindings.held("run") else 1.0
	if throttle > 0.0:
		vel += fwd * (9.2 * push_boost) * dt
	elif throttle < 0.0:
		vel = vel.move_toward(Vector3.ZERO, dt * 8.5)
	else:
		# Low-friction ice glide
		vel = vel.move_toward(Vector3.ZERO, dt * 0.95)

	# Gently carve momentum toward facing direction
	var spd: float = vel.length()
	var max_spd: float = 11.0 * push_boost
	if spd > max_spd:
		vel = vel.normalized() * max_spd
		spd = max_spd
	if spd > 0.2:
		var vel_dir := vel.normalized()
		var curved := vel_dir.slerp(fwd, clampf(dt * (2.8 if absf(turn) > 0.1 else 1.2), 0.0, 1.0)).normalized()
		vel = curved * spd
	_speed_scalar = spd
	_lean = lerpf(_lean, clampf(turn * spd * 0.045, -0.34, 0.34), 1.0 - exp(-dt * 8.0))

	var pos: Vector3 = game.avatar.position
	var delta: Vector3 = vel * dt
	var next_p: Vector3 = pos
	if _is_open_water(pos + delta, 0.7):
		next_p = pos + delta
	elif _is_open_water(Vector3(pos.x + delta.x, pos.y, pos.z), 0.7):
		next_p.x = pos.x + delta.x
		vel.z = 0.0
	elif _is_open_water(Vector3(pos.x, pos.y, pos.z + delta.z), 0.7):
		next_p.z = pos.z + delta.z
		vel.x = 0.0
	else:
		vel *= 0.25

	var moved: float = Vector2(next_p.x - pos.x, next_p.z - pos.z).length()
	trip_dist += moved
	next_p.y = game.town.level(next_p) + 0.02
	game.avatar.position = next_p

	if spd > 2.2 and _sfx_cd <= 0.0 and (absf(turn) > 0.1 or throttle < 0.0):
		_sfx_cd = 0.55
		manager.play_sfx("ice_skate", randf_range(0.95, 1.12), -14.0)
	if moved > 0.05 and _wake_cd <= 0.0:
		_wake_cd = 0.08
		_skate_trail.append(next_p + Vector3.UP * 0.035)
		if _skate_trail.size() > 48:
			_skate_trail.remove_at(0)

	game.hero.position = next_p + Vector3.UP * (0.09 + hop)
	game.hero.rotation = Vector3(0.0, display_heading, _lean)
	game.hero.pose("walk", 0.0, fmod(game.clock * 1.9, TAU) if spd > 0.8 else 0.0, minf(spd, 1.9), 0.0, _lean, game.clock)
	game.contact.visible = hop < 0.08
	_update_skate_visuals(next_p, display_heading, hop)


func _tick_scooter(dt: float, throttle: float, turn: float) -> void:
	var has_bat: bool = scooter_battery > 1.0
	var max_spd: float = (12.5 if has_bat else 4.8) * manager.speed_multiplier()
	if throttle > 0.0:
		_speed_scalar = move_toward(_speed_scalar, max_spd, dt * (7.5 if has_bat else 3.2))
		scooter_battery = maxf(0.0, scooter_battery - dt * 2.6)
		if _sfx_cd <= 0.0 and _speed_scalar > 1.5:
			_sfx_cd = 0.42
			manager.play_sfx("scooter_hum", 0.88 + 0.35 * (_speed_scalar / 12.5), -18.0)
	elif throttle < 0.0:
		_speed_scalar = move_toward(_speed_scalar, -2.5, dt * 8.5)
	else:
		_speed_scalar = move_toward(_speed_scalar, 0.0, dt * 3.2)
		scooter_battery = minf(100.0, scooter_battery + dt * 6.5)

	var max_turn_rate: float = lerpf(2.2, 1.35, clampf(absf(_speed_scalar) / 12.5, 0.0, 1.0))
	_steer = lerpf(_steer, turn * 0.45, 1.0 - exp(-dt * 9.0))
	game.heading += turn * dt * max_turn_rate
	_lean = lerpf(_lean, clampf(turn * absf(_speed_scalar) * 0.032, -0.26, 0.26), 1.0 - exp(-dt * 7.5))

	var fwd := Vector3(-sin(game.heading), 0.0, -cos(game.heading))
	var travel: Vector3 = game.boundary.guide(game.avatar.position, fwd * _speed_scalar, false)
	game.avatar.velocity = travel
	var moved: float = game.advance(dt)
	if absf(moved) < absf(_speed_scalar * dt) * 0.65 and absf(_speed_scalar) > 1.5:
		_speed_scalar *= 0.6
	trip_dist += moved
	_wheel_spin = fposmod(_wheel_spin + moved / 0.105, TAU)

	var bat_col := Color("71e5cf") if scooter_battery > 25.0 else Color("ff7b47")
	_scooter_led_mat.albedo_color = bat_col
	_scooter_led_mat.emission = bat_col

	_scooter_node.position = game.avatar.position
	_scooter_node.rotation = Vector3(0.0, game.heading, _lean)
	for wheel in _scooter_wheels:
		wheel.rotation.x = _wheel_spin

	game.hero.position = game.avatar.position + Vector3.UP * 0.13
	game.hero.rotation = Vector3(0.0, game.heading, _lean)
	game.hero.pose("walk", 0.0, 0.0, 0.0, _steer, _lean, game.clock)
	game.contact.visible = false


func draw_hud(canvas: Control) -> void:
	if not is_active():
		return
	var w: float = canvas.size.x
	var h: float = canvas.size.y
	var sb := StyleBoxFlat.new()
	sb.bg_color = GLASS
	sb.set_corner_radius_all(16)

	var title := "清湖划船"
	var accent := MINT
	var hint := "W/S 划桨 · A/D 转向 · E/Esc 上岸"
	if active_kind == "skate":
		title = "冬日冰面溜冰"
		accent = ICE
		hint = "W/S 推蹬刹车 · A/D 压刃 · 空格 花样旋转 · E/Esc 上岸"
	elif active_kind == "scooter":
		title = "校园电动滑板车"
		accent = GOLD
		hint = "W/S 加减速 · A/D 转向 · X/E/Esc 收起"

	sb.border_color = Color(accent, 0.6)
	sb.set_border_width_all(1)
	var box := Rect2(w * 0.5 - 300.0, h - 122.0, 600.0, 82.0)
	canvas.draw_style_box(sb, box)

	canvas.draw_string(CN, Vector2(box.position.x + 22.0, box.position.y + 30.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, accent)
	canvas.draw_string(CN, Vector2(box.end.x - 410.0, box.position.y + 29.0), hint, HORIZONTAL_ALIGNMENT_RIGHT, 388.0, 15, Color("c4d4d2"))

	var kmh: int = roundi(absf(_speed_scalar) * 3.6)
	canvas.draw_string(NUM, Vector2(box.position.x + 22.0, box.position.y + 66.0), "%02d KM/H" % kmh, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, PAPER)
	canvas.draw_string(NUM, Vector2(box.position.x + 190.0, box.position.y + 66.0), "%.0f m" % trip_dist, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 26, GOLD)

	if active_kind == "scooter":
		var bar_r := Rect2(box.end.x - 196.0, box.position.y + 46.0, 126.0, 16.0)
		canvas.draw_rect(bar_r, Color(0.08, 0.14, 0.17, 0.95))
		var fill_col := MINT if scooter_battery > 25.0 else Color("ff7b47")
		canvas.draw_rect(Rect2(bar_r.position, Vector2(bar_r.size.x * (scooter_battery / 100.0), bar_r.size.y)), fill_col)
		canvas.draw_string(NUM, Vector2(box.end.x - 62.0, box.position.y + 62.0), "%d%%" % roundi(scooter_battery), HORIZONTAL_ALIGNMENT_RIGHT, 42.0, 18, PAPER)
	elif active_kind == "skate":
		canvas.draw_string(CN, Vector2(box.end.x - 190.0, box.position.y + 64.0), "花样旋转  %d 次" % skate_tricks, HORIZONTAL_ALIGNMENT_RIGHT, 168.0, 19, ICE)
	else:
		canvas.draw_string(CN, Vector2(box.end.x - 190.0, box.position.y + 64.0), String(DOCKS[active_dock]["name"]), HORIZONTAL_ALIGNMENT_RIGHT, 168.0, 17, Color("c4d4d2"))
