extends Node3D
## Qing Lake / Yan Lake swan feeding + wooden pier fishing mini-game
## with procedural rod, catenary line, bobber, ripples, and 10-species compendium.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const PAPER := Color("fffaf0")
const GOLD := Color("ffcc73")
const MINT := Color("71e5cf")
const INK := Color("101b22")
const GLASS := Color(0.024, 0.054, 0.074, 0.86)

const PIER_REACH := 3.8

# All 4 spots verified against survey.jlu (stand on path/bank, target on water=6),
# safely clear of check_swans23.gd's test coordinate (101.4, 627.55).
const SPOTS := [
	{"id": "qinghu_north", "name": "北清湖栈道", "lake": "qinghu", "stand": Vector2(119.9, 576.0), "water": Vector2(111.5, 580.2)},
	{"id": "qinghu_pavilion", "name": "清湖水榭南岸", "lake": "qinghu", "stand": Vector2(92.1, 658.9), "water": Vector2(96.5, 667.0)},
	{"id": "qinghu_south", "name": "南清湖观景岸", "lake": "qinghu", "stand": Vector2(57.1, 778.5), "water": Vector2(60.5, 769.5)},
	{"id": "yanhu_lotus", "name": "晏湖荷塘岸", "lake": "yanhu", "stand": Vector2(-1328.0, 1109.3), "water": Vector2(-1335.5, 1101.8)},
]

# Rarity: 0 = common, 1 = rare, 2 = legendary/easter egg.
const SPECIES := [
	{"id": "qinghu_bleak", "name": "清湖白条", "rarity": 0, "min_cm": 12.0, "max_cm": 22.0, "reward": 4, "lake": "any", "hint": "清湖与晏湖常见", "desc": "银鳞纤细，成群贴着水面掠过阳光。"},
	{"id": "changchun_crucian", "name": "长春小鲫鱼", "rarity": 0, "min_cm": 16.0, "max_cm": 28.0, "reward": 4, "lake": "any", "hint": "清湖与晏湖常见", "desc": "老辈人最爱在初夏清晨垂钓的温顺鱼儿。"},
	{"id": "willow_minnow", "name": "柳荫麦穗鱼", "rarity": 0, "min_cm": 8.0, "max_cm": 15.0, "reward": 4, "lake": "any", "hint": "清湖垂柳岸常见", "desc": "常躲在栈桥木柱的阴凉处偷偷啄食浮漂。"},
	{"id": "yanhu_carp", "name": "晏湖红尾鲤", "rarity": 0, "min_cm": 24.0, "max_cm": 42.0, "reward": 5, "lake": "any", "hint": "两湖均有栖息", "desc": "尾鳍染着淡红，挣扎起来力度十足。"},
	{"id": "qinghu_koi", "name": "清湖锦鲤", "rarity": 1, "min_cm": 30.0, "max_cm": 56.0, "reward": 10, "lake": "qinghu", "hint": "清湖较罕见", "desc": "据说期末周看到它跃出水面的同学都会高分过关。"},
	{"id": "songhua_bighead", "name": "松花江胖头鱼", "rarity": 1, "min_cm": 38.0, "max_cm": 68.0, "reward": 10, "lake": "any", "hint": "两湖深水处", "desc": "东北水系的招牌大家伙，慢悠悠却不好拉上岸。"},
	{"id": "lotus_goldfish", "name": "荷塘金鳞鱼", "rarity": 1, "min_cm": 22.0, "max_cm": 38.0, "reward": 11, "lake": "yanhu", "hint": "晏湖荷叶间易遇", "desc": "日光穿过荷叶时，鳞片会泛出温暖的琥珀光。"},
	{"id": "night_blackcarp", "name": "夜光青鱼", "rarity": 1, "min_cm": 34.0, "max_cm": 58.0, "reward": 12, "lake": "any", "hint": "黄昏与夜晚易遇", "desc": "只在天色渐暗、湖灯映水时浮近浅滩。"},
	{"id": "old_badge", "name": "湖底旧校徽", "rarity": 2, "min_cm": 6.5, "max_cm": 6.5, "reward": 18, "lake": "any", "hint": "稀有奇遇", "desc": "一枚 1980 年代的金属老校徽，擦去湖泥依然闪亮。"},
	{"id": "drift_bottle", "name": "清湖漂流瓶", "rarity": 2, "min_cm": 18.0, "max_cm": 18.0, "reward": 18, "lake": "any", "hint": "稀有奇遇", "desc": "瓶内纸条写着：“祝下一个路过清湖的人，前程似锦。”"},
]

var game
var manager
var _rng := RandomNumberGenerator.new()

# Pier visuals
var _markers_root := Node3D.new()
var _spot_labels: Array[Label3D] = []

# Swan bread crumbs & ripples
var _crumbs: Array[Dictionary] = []
var _ripples: Array[Dictionary] = []

# Fishing state
var state := "idle"  # idle | casting | waiting | biting | reeling | caught
var active_spot := -1
var _state_time := 0.0
var _wait_target := 3.0
var _bobber_pos := Vector3.ZERO
var _cast_from := Vector3.ZERO
var _cast_to := Vector3.ZERO
var _rod_root := Node3D.new()
var _rod_tip := Node3D.new()
var _line_mesh := MeshInstance3D.new()
var _line_im := ImmediateMesh.new()
var _line_mat := StandardMaterial3D.new()
var _bobber := Node3D.new()

# Reeling tension gauge
var bar_pos := 0.25
var bar_vel := 0.0
var bar_width := 0.28
var fish_pos := 0.5
var fish_target := 0.5
var fish_timer := 0.0
var reel_progress := 0.3
var _reel_held := false
var _tick_cd := 0.0
var _status_msg := ""
var _status_timer := 0.0

# Catch display
var last_catch: Dictionary = {}
var last_cm := 0.0
var last_meta: Dictionary = {}


func _ready() -> void:
	_rng.randomize()
	add_child(_markers_root)
	_build_tackle_rig()


func setup_world() -> void:
	_build_pier_markers()


func _build_pier_markers() -> void:
	for child in _markers_root.get_children():
		child.queue_free()
	_spot_labels.clear()

	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color("6b4d32")
	wood_mat.roughness = 0.85

	var bucket_mat := StandardMaterial3D.new()
	bucket_mat.albedo_color = Color("8a7248")
	bucket_mat.roughness = 0.72

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color("b6c0c4")
	metal_mat.metallic = 0.7
	metal_mat.roughness = 0.35

	for spot in SPOTS:
		var stand_2d: Vector2 = spot["stand"]
		var water_2d: Vector2 = spot["water"]
		var stand := Vector3(stand_2d.x, 0.0, -stand_2d.y)
		stand.y = game.town.level(stand)
		var dir := Vector3(water_2d.x - stand_2d.x, 0.0, -(water_2d.y - stand_2d.y)).normalized()
		var side := dir.cross(Vector3.UP).normalized()

		var group := Node3D.new()
		group.position = stand + side * 1.15 - dir * 0.25
		_markers_root.add_child(group)

		var post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.055
		post_mesh.bottom_radius = 0.075
		post_mesh.height = 1.05
		post.mesh = post_mesh
		post.material_override = wood_mat
		post.position.y = 0.525
		group.add_child(post)

		var lantern_cap := MeshInstance3D.new()
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.085
		cap_mesh.bottom_radius = 0.085
		cap_mesh.height = 0.08
		lantern_cap.mesh = cap_mesh
		lantern_cap.material_override = metal_mat
		lantern_cap.position.y = 1.08
		group.add_child(lantern_cap)

		var bucket := MeshInstance3D.new()
		var b_mesh := CylinderMesh.new()
		b_mesh.top_radius = 0.16
		b_mesh.bottom_radius = 0.12
		b_mesh.height = 0.28
		bucket.mesh = b_mesh
		bucket.material_override = bucket_mat
		bucket.position = Vector3(-side.x * 0.34, 0.14, -side.z * 0.34)
		group.add_child(bucket)

		var lbl := Label3D.new()
		lbl.font = CN
		lbl.font_size = 44
		lbl.pixel_size = 0.0045
		lbl.outline_size = 8
		lbl.modulate = MINT
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(0.0, 1.52, 0.0)
		lbl.text = "栈桥垂钓"
		lbl.visibility_range_end = 26.0
		group.add_child(lbl)
		_spot_labels.append(lbl)


func _build_tackle_rig() -> void:
	add_child(_rod_root)
	var rod_mat := StandardMaterial3D.new()
	rod_mat.albedo_color = Color("5c3f26")
	rod_mat.roughness = 0.55

	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color("242b30")
	grip_mat.roughness = 0.8

	var shaft := MeshInstance3D.new()
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.006
	shaft_mesh.bottom_radius = 0.018
	shaft_mesh.height = 2.6
	shaft.mesh = shaft_mesh
	shaft.material_override = rod_mat
	shaft.position = Vector3(0.0, 1.3, 0.0)
	_rod_root.add_child(shaft)

	var grip := MeshInstance3D.new()
	var grip_mesh := CylinderMesh.new()
	grip_mesh.top_radius = 0.023
	grip_mesh.bottom_radius = 0.023
	grip_mesh.height = 0.42
	grip.mesh = grip_mesh
	grip.material_override = grip_mat
	grip.position = Vector3(0.0, 0.21, 0.0)
	_rod_root.add_child(grip)

	_rod_tip.position = Vector3(0.0, 2.58, 0.0)
	_rod_root.add_child(_rod_tip)
	_rod_root.visible = false

	_line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_mat.albedo_color = Color(0.95, 0.96, 0.98, 0.78)
	_line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line_mesh.mesh = _line_im
	_line_mesh.material_override = _line_mat
	_line_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line_mesh.visible = false
	add_child(_line_mesh)

	add_child(_bobber)
	var red_mat := StandardMaterial3D.new()
	red_mat.albedo_color = Color("e84c3d")
	red_mat.emission_enabled = true
	red_mat.emission = Color("a02a20")
	var white_mat := StandardMaterial3D.new()
	white_mat.albedo_color = Color("fff7ea")

	var lower := MeshInstance3D.new()
	var ls := SphereMesh.new()
	ls.radius = 0.065
	ls.height = 0.13
	lower.mesh = ls
	lower.material_override = white_mat
	lower.position.y = -0.02
	_bobber.add_child(lower)

	var upper := MeshInstance3D.new()
	var us := SphereMesh.new()
	us.radius = 0.058
	us.height = 0.1
	upper.mesh = us
	upper.material_override = red_mat
	upper.position.y = 0.04
	_bobber.add_child(upper)

	var mast := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.01
	mm.bottom_radius = 0.012
	mm.height = 0.22
	mast.mesh = mm
	mast.material_override = red_mat
	mast.position.y = 0.14
	_bobber.add_child(mast)
	_bobber.visible = false


static func rarity_name(rarity: int) -> String:
	match rarity:
		2: return "奇遇"
		1: return "稀有"
		_: return "常见"


static func rarity_color(rarity: int) -> Color:
	match rarity:
		2: return GOLD
		1: return MINT
		_: return Color("b7cad0")


func can_feed() -> bool:
	if fishing_active() or game.mode != "walk" or game.flight.active:
		return false
	return game.town.swans.can_feed(game.avatar.position)


func _pick_crumb_water_point(player: Vector3) -> Vector3:
	var swan_pos: Vector3 = game.town.swans.birds[0].position
	var best_dist: float = INF
	for bird in game.town.swans.birds:
		var d: float = player.distance_squared_to(bird.position)
		if d < best_dist:
			best_dist = d
			swan_pos = bird.position
	for frac in [0.62, 0.72, 0.50, 0.82, 0.90]:
		var cand := player.lerp(swan_pos, frac)
		if game.town.surface(cand) == 6:
			cand.y = game.town.level(cand) + 0.03
			return cand
	return Vector3(swan_pos.x, game.town.swans.CENTER.y, swan_pos.z)


func feed_swan() -> bool:
	if not can_feed():
		return false
	var player: Vector3 = game.avatar.position
	var target: Vector3 = _pick_crumb_water_point(player)
	if not game.town.swans.feed(player, target):
		return false

	var crumb_mat := StandardMaterial3D.new()
	crumb_mat.albedo_color = Color("d8a863")
	crumb_mat.roughness = 0.9
	var origin: Vector3 = player + Vector3.UP * 1.25 - Basis(Vector3.UP, game.heading).z * 0.35

	for i in 5:
		var mesh_inst := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = _rng.randf_range(0.032, 0.048)
		sp.height = sp.radius * 1.4
		mesh_inst.mesh = sp
		mesh_inst.material_override = crumb_mat
		add_child(mesh_inst)
		var jitter := Vector3(_rng.randf_range(-0.65, 0.65), 0.0, _rng.randf_range(-0.65, 0.65))
		var dst: Vector3 = target + jitter
		if game.town.surface(dst) != 6:
			dst = target
		_crumbs.append({
			"node": mesh_inst,
			"from": origin,
			"to": dst,
			"age": -float(i) * 0.06,
			"landed": false,
		})

	if manager:
		manager.play_sfx("splash", 1.15, -13.0)
	var fed: int = manager.store.record_swan_feed()
	var title: String = manager.store.swan_title()
	game.inform("投喂清湖天鹅  ·  累计 %d 次（%s）" % [fed, title])
	return true


func _spawn_ripple(pos: Vector3, max_radius := 1.4, duration := 1.25) -> void:
	var inst := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.88
	torus.outer_radius = 1.0
	torus.rings = 28
	torus.ring_segments = 6
	inst.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.95, 0.99, 1.0, 0.55)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	inst.material_override = mat
	inst.position = Vector3(pos.x, pos.y + 0.03, pos.z)
	inst.scale = Vector3(0.08, 0.04, 0.08)
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	_ripples.append({"node": inst, "mat": mat, "age": 0.0, "dur": duration, "max_r": max_radius})


func nearby_spot() -> int:
	if game.mode != "walk" or game.flight.active:
		return -1
	var p: Vector3 = game.avatar.position
	var p2 := Vector2(p.x, -p.z)
	for i in SPOTS.size():
		var stand: Vector2 = SPOTS[i]["stand"]
		if p2.distance_to(stand) <= PIER_REACH:
			return i
	return -1


func fishing_active() -> bool:
	return state != "idle"


func start_fishing(spot_idx: int) -> bool:
	if spot_idx < 0 or spot_idx >= SPOTS.size():
		return false
	if game.mode != "walk" or game.flight.active:
		return false
	active_spot = spot_idx
	var water_2d: Vector2 = SPOTS[spot_idx]["water"]
	var water_pt := Vector3(water_2d.x, 0.0, -water_2d.y)
	water_pt.y = game.town.level(water_pt) + 0.02
	game.heading = atan2(-(water_pt.x - game.avatar.position.x), -(water_pt.z - game.avatar.position.z))
	game.yaw = game.heading
	game.avatar.velocity = Vector3.ZERO
	game.speed = 0.0
	game.update_pose(0.0)
	_cast_from = game.avatar.position + Vector3.UP * 1.45
	_cast_to = water_pt + Vector3(_rng.randf_range(-0.8, 0.8), 0.0, _rng.randf_range(-0.8, 0.8))
	_bobber_pos = _cast_from
	_rod_root.visible = true
	_line_mesh.visible = true
	_bobber.visible = true
	_enter_state("casting")
	if game.climate.season == 3:
		_show_status("冬日冰钓开竿！静候鱼儿上钩……", 2.4)
	else:
		_show_status("抛竿入水，静候浮漂下沉……", 2.0)
	return true


func stop_fishing() -> void:
	state = "idle"
	active_spot = -1
	_reel_held = false
	_rod_root.visible = false
	_line_mesh.visible = false
	_bobber.visible = false
	_line_im.clear_surfaces()
	_status_timer = 0.0


func force_bite() -> void:
	if state in ["casting", "waiting"]:
		_bobber_pos = _cast_to
		_enter_state("biting")


func _enter_state(next: String) -> void:
	state = next
	_state_time = 0.0
	if next == "waiting":
		_wait_target = _rng.randf_range(2.2, 5.2)
		_spawn_ripple(_cast_to, 1.35, 1.2)
		if manager:
			manager.play_sfx("splash", 1.0, -12.0)
	elif next == "biting":
		_spawn_ripple(_cast_to, 1.85, 1.0)
		if manager:
			manager.play_sfx("splash", 0.82, -10.0)
		_show_status("咬钩了！按 空格 / 左键 提竿！", 2.4)
	elif next == "reeling":
		bar_pos = 0.35
		bar_vel = 0.0
		fish_pos = 0.45
		fish_target = _rng.randf_range(0.25, 0.78)
		fish_timer = 0.8
		reel_progress = 0.32
		_tick_cd = 0.0
		_show_status("按住 空格 / 左键 保持金条追住游鱼！", 2.2)
	elif next == "caught":
		_roll_catch()


func _roll_catch() -> void:
	var lake: String = String(SPOTS[active_spot]["lake"])
	var hour: float = game.climate.hour
	var is_dusk_night: bool = hour >= 17.5 or hour < 5.5
	var weights: Array[float] = []
	var total := 0.0
	for sp in SPECIES:
		var r: int = int(sp["rarity"])
		var w: float = 18.0 if r == 0 else (6.5 if r == 1 else 2.2)
		var sp_id: String = String(sp["id"])
		var sp_lake: String = String(sp["lake"])
		if sp_lake != "any" and sp_lake != lake:
			w *= 0.25
		if sp_id == "lotus_goldfish" and lake == "yanhu":
			w *= 2.4
		if sp_id == "night_blackcarp" and is_dusk_night:
			w *= 2.8
		if sp_id == "qinghu_koi" and game.climate.weather == 1:
			w *= 1.6
		weights.append(w)
		total += w
	var pick := _rng.randf() * total
	var acc := 0.0
	var chosen: Dictionary = SPECIES[0]
	for i in SPECIES.size():
		acc += weights[i]
		if pick <= acc:
			chosen = SPECIES[i]
			break

	last_catch = chosen
	var min_cm: float = float(chosen["min_cm"])
	var max_cm: float = float(chosen["max_cm"])
	last_cm = snappedf(_rng.randf_range(min_cm, max_cm), 0.1)
	last_meta = manager.store.record_fish(String(chosen["id"]), last_cm)
	if game.session:
		var reward: int = int(chosen["reward"])
		game.session.d.cash = int(game.session.d.cash) + reward
		game.session.changed()
		game.session.post("垂钓收获  ·  %s（%.1f cm） +%d 币" % [String(chosen["name"]), last_cm, reward])
	if manager:
		manager.play_sfx("race_finish", 1.12 if int(chosen["rarity"]) > 0 else 1.0, -11.0)


func _show_status(msg: String, dur := 2.0) -> void:
	_status_msg = msg
	_status_timer = dur


func _update_rod_and_line() -> void:
	if not fishing_active():
		return
	var player: Vector3 = game.avatar.position
	var fwd := Basis(Vector3.UP, game.heading)
	var hand: Vector3 = player + fwd * Vector3(0.32, 1.18, -0.25)
	var pitch_rod := -0.95
	if state == "casting":
		pitch_rod = lerpf(-0.25, -1.08, smoothstep(0.0, 1.0, _state_time / 0.65))
	elif state == "biting":
		pitch_rod = -0.82 + 0.14 * sin(_state_time * 26.0)
	elif state == "reeling":
		pitch_rod = -0.68 + 0.10 * sin(_state_time * 18.0)
	_rod_root.position = hand
	_rod_root.rotation = Vector3(pitch_rod, game.heading, -0.06)

	var bob_y_off := 0.0
	if state == "waiting":
		bob_y_off = 0.03 * sin(_state_time * 3.1)
		if _state_time > _wait_target - 0.8:
			bob_y_off -= 0.06 * absf(sin(_state_time * 11.0))
	elif state == "biting":
		bob_y_off = -0.14 + 0.06 * sin(_state_time * 24.0)
	elif state == "reeling":
		bob_y_off = -0.06 * sin(_state_time * 14.0)
	_bobber.position = _bobber_pos + Vector3(0.0, bob_y_off, 0.0)

	# Catenary line from rod tip to bobber.
	var tip: Vector3 = _rod_tip.global_position
	var dst: Vector3 = _bobber.position
	var sag := 0.35 if state == "waiting" else (0.04 if state in ["biting", "reeling"] else 0.22)
	_line_im.clear_surfaces()
	_line_im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _line_mat)
	for i in 15:
		var t: float = float(i) / 14.0
		var pt := tip.lerp(dst, t)
		pt.y -= sag * 4.0 * t * (1.0 - t)
		_line_im.surface_add_vertex(pt)
	_line_im.surface_end()


func tick(dt: float) -> void:
	_status_timer = maxf(0.0, _status_timer - dt)
	_markers_root.visible = game.hud.visible and not game.photo.active

	# Animate bread crumbs
	for i in range(_crumbs.size() - 1, -1, -1):
		var c: Dictionary = _crumbs[i]
		c["age"] = float(c["age"]) + dt
		var age: float = float(c["age"])
		var node: MeshInstance3D = c["node"]
		if age < 0.0:
			node.visible = false
			continue
		node.visible = true
		if age < 0.65:
			var t := age / 0.65
			var pos: Vector3 = (c["from"] as Vector3).lerp(c["to"], t)
			pos.y += 1.65 * 4.0 * t * (1.0 - t)
			node.position = pos
		else:
			if not bool(c["landed"]):
				c["landed"] = true
				_spawn_ripple(c["to"], 0.85, 1.0)
			var float_age := age - 0.65
			var dst: Vector3 = c["to"]
			node.position = Vector3(dst.x, dst.y + 0.025 * sin(float_age * 4.0 + float(i)), dst.z)
			if float_age > 5.5:
				node.queue_free()
				_crumbs.remove_at(i)

	# Animate water ripples
	for i in range(_ripples.size() - 1, -1, -1):
		var r: Dictionary = _ripples[i]
		r["age"] = float(r["age"]) + dt
		var u: float = float(r["age"]) / float(r["dur"])
		if u >= 1.0:
			(r["node"] as MeshInstance3D).queue_free()
			_ripples.remove_at(i)
			continue
		var rad: float = lerpf(0.08, float(r["max_r"]), 1.0 - pow(1.0 - u, 2.0))
		(r["node"] as MeshInstance3D).scale = Vector3(rad, 0.04, rad)
		(r["mat"] as StandardMaterial3D).albedo_color.a = 0.55 * (1.0 - u)

	if not fishing_active():
		return

	_state_time += dt
	match state:
		"casting":
			var u: float = clampf(_state_time / 0.65, 0.0, 1.0)
			_bobber_pos = _cast_from.lerp(_cast_to, u)
			_bobber_pos.y += 2.2 * 4.0 * u * (1.0 - u)
			if u >= 1.0:
				_bobber_pos = _cast_to
				_enter_state("waiting")
		"waiting":
			if _state_time >= _wait_target:
				_enter_state("biting")
		"biting":
			if _state_time >= 2.4:
				_show_status("鱼儿跑掉了，按 空格 / 左键 再抛一竿", 2.4)
				_enter_state("waiting")
		"reeling":
			_tick_cd = maxf(0.0, _tick_cd - dt)
			fish_timer -= dt
			if fish_timer <= 0.0:
				fish_timer = _rng.randf_range(0.55, 1.35)
				fish_target = _rng.randf_range(0.10, 0.90)
			fish_pos = move_toward(fish_pos, fish_target, dt * 0.42)
			var accel := 2.4 if _reel_held else -2.1
			bar_vel = clampf(bar_vel + accel * dt, -1.2, 1.2)
			bar_pos += bar_vel * dt
			var half_w := bar_width * 0.5
			if bar_pos < half_w:
				bar_pos = half_w
				bar_vel = maxf(0.0, bar_vel)
			elif bar_pos > 1.0 - half_w:
				bar_pos = 1.0 - half_w
				bar_vel = minf(0.0, bar_vel)
			var inside := absf(fish_pos - bar_pos) <= half_w + 0.025
			if inside:
				reel_progress = minf(1.0, reel_progress + dt * 0.30)
				if _tick_cd <= 0.0:
					_tick_cd = 0.22
					if manager:
						manager.play_sfx("reel_tick", 0.92 + 0.25 * reel_progress, -16.0)
			else:
				reel_progress = maxf(0.0, reel_progress - dt * 0.14)
			if reel_progress >= 1.0:
				_enter_state("caught")
			elif reel_progress <= 0.0:
				_show_status("脱钩啦！按 空格 / 左键 再试一次", 2.4)
				_enter_state("waiting")
		"caught":
			if _state_time >= 5.0:
				start_fishing(active_spot)
	_update_rod_and_line()


func handle_input(e: InputEvent) -> bool:
	if not fishing_active():
		return false
	if e is InputEventKey:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if e.pressed and not e.echo:
			if k == KEY_ESCAPE or k == KEY_E:
				stop_fishing()
				return true
			if k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER:
				if state == "biting":
					_reel_held = true
					_enter_state("reeling")
					return true
				if state == "reeling":
					_reel_held = true
					return true
				if state == "caught":
					start_fishing(active_spot)
					return true
		elif not e.pressed and k == KEY_SPACE:
			_reel_held = false
			return true
		return k in [KEY_W, KEY_A, KEY_S, KEY_D]
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if state == "biting":
				_reel_held = true
				_enter_state("reeling")
				return true
			if state == "reeling":
				_reel_held = true
				return true
			if state == "caught":
				start_fishing(active_spot)
				return true
		else:
			_reel_held = false
			return true
	return false


func draw_hud(canvas: Control) -> void:
	if not fishing_active():
		return
	var w: float = canvas.size.x
	var h: float = canvas.size.y
	var sb := StyleBoxFlat.new()
	sb.bg_color = GLASS
	sb.set_corner_radius_all(16)
	sb.border_color = Color(MINT, 0.55)
	sb.set_border_width_all(1)

	if state == "caught" and not last_catch.is_empty():
		var rcol: Color = rarity_color(int(last_catch["rarity"]))
		var card := Rect2(w * 0.5 - 235.0, h * 0.5 - 125.0, 470.0, 220.0)
		sb.border_color = rcol
		sb.set_border_width_all(2)
		canvas.draw_style_box(sb, card)
		var tag := "%s  ·  %s" % [rarity_name(int(last_catch["rarity"])), "新图鉴！" if bool(last_meta.get("is_new", false)) else ("破纪录！" if bool(last_meta.get("is_record", false)) else "已收录")]
		canvas.draw_string(CN, Vector2(card.position.x, card.position.y + 38.0), tag, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 19, rcol)
		canvas.draw_string(CN, Vector2(card.position.x, card.position.y + 84.0), String(last_catch["name"]), HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 34, PAPER)
		canvas.draw_string(NUM, Vector2(card.position.x, card.position.y + 118.0), "%.1f cm" % last_cm, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 24, GOLD)
		canvas.draw_string(CN, Vector2(card.position.x + 24.0, card.position.y + 154.0), String(last_catch["desc"]), HORIZONTAL_ALIGNMENT_CENTER, card.size.x - 48.0, 17, Color("d4e2df"))
		canvas.draw_string(CN, Vector2(card.position.x, card.position.y + 194.0), "空格 / 左键 再抛一竿    ·    E / Esc 收竿", HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 16, Color("9eb3b5"))
		return

	if state == "reeling":
		var gauge := Rect2(w * 0.5 - 240.0, h - 185.0, 480.0, 108.0)
		canvas.draw_style_box(sb, gauge)
		canvas.draw_string(CN, Vector2(gauge.position.x + 20.0, gauge.position.y + 28.0), "收线中  ·  按住 空格 / 左键 追住游鱼", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
		canvas.draw_string(NUM, Vector2(gauge.end.x - 95.0, gauge.position.y + 29.0), "%d%%" % roundi(reel_progress * 100.0), HORIZONTAL_ALIGNMENT_RIGHT, 75.0, 22, MINT)

		# Tension track
		var track := Rect2(gauge.position.x + 22.0, gauge.position.y + 42.0, gauge.size.x - 44.0, 26.0)
		canvas.draw_rect(track, Color(0.08, 0.14, 0.17, 0.95))
		var bx := track.position.x + (bar_pos - bar_width * 0.5) * track.size.x
		var bw := bar_width * track.size.x
		canvas.draw_rect(Rect2(bx, track.position.y, bw, track.size.y), Color(GOLD, 0.72))
		var fx := track.position.x + fish_pos * track.size.x
		canvas.draw_circle(Vector2(fx, track.position.y + track.size.y * 0.5), 9.0, MINT)
		canvas.draw_circle(Vector2(fx, track.position.y + track.size.y * 0.5), 5.0, INK)

		# Progress bar
		var ptrack := Rect2(gauge.position.x + 22.0, gauge.position.y + 79.0, gauge.size.x - 44.0, 11.0)
		canvas.draw_rect(ptrack, Color(0.08, 0.14, 0.17, 0.95))
		canvas.draw_rect(Rect2(ptrack.position, Vector2(ptrack.size.x * reel_progress, ptrack.size.y)), MINT)
		return

	var msg: String = _status_msg if _status_timer > 0.0 else ("咬钩了！按 空格 / 左键 提竿！" if state == "biting" else "垂钓中  ·  静候浮漂下沉")
	var accent: Color = GOLD if state == "biting" else MINT
	var box := Rect2(w * 0.5 - 245.0, h - 132.0, 490.0, 62.0)
	sb.border_color = accent
	canvas.draw_style_box(sb, box)
	canvas.draw_string(CN, Vector2(box.position.x, box.position.y + 30.0), msg, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 21, accent if state == "biting" else PAPER)
	canvas.draw_string(CN, Vector2(box.position.x, box.position.y + 52.0), "%s  ·  E / Esc 收竿" % String(SPOTS[active_spot]["name"]), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 15, Color("a9bec0"))
