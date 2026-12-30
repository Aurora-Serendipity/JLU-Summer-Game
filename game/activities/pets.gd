extends Node3D
## Procedural articulated campus companion pets (cat & dog) with terrain following,
## rain sheltering, swan watching, petting/treats, and floating heart particles.
## Zero physics colliders so existing navigation & regression checks are unaffected.

const CN := preload("res://ui/han.ttf")
const PAPER := Color("fffaf0")
const GOLD := Color("ffcc73")
const MINT := Color("71e5cf")
const PINK := Color("ff8fb3")

const PET_REACH := 3.2
const SWAN_WATCH_DIST := 20.0
const FOLLOW_DIST := 1.85
const RAIN_DIST := 1.15
const LEASH_SNAP_DIST := 35.0

const PET_SPECS := {
	"cat": {
		"id": "cat",
		"name": "大橘",
		"species": "吉大橘猫",
		"home": Vector2(14.0, 274.0),
		"desc": "常在鼎新广场晒太阳的胖橘猫，爱看清湖天鹅。",
		"color": Color("ffcb7d"),
	},
	"dog": {
		"id": "dog",
		"name": "阿黄",
		"species": "校园校犬",
		"home": Vector2(-12.0, 286.0),
		"desc": "亲人又忠诚的校园大黄狗，散步骑车都爱跟着你。",
		"color": Color("ffd98a"),
	},
}
const PET_ORDER := ["cat", "dog"]

var game
var manager
var _pets: Dictionary = {}
var _hearts: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func setup_world() -> void:
	for k in _pets:
		var old_root: Node3D = _pets[k]["root"]
		if is_instance_valid(old_root):
			old_root.queue_free()
	_pets.clear()

	for kind in PET_ORDER:
		var spec: Dictionary = PET_SPECS[kind]
		var home_2d: Vector2 = spec["home"]
		var pos := Vector3(home_2d.x, 0.0, -home_2d.y)
		pos.y = game.town.level(pos)
		var rig: Dictionary = _build_cat_rig() if kind == "cat" else _build_dog_rig()
		var root: Node3D = rig["root"]
		root.position = pos
		root.rotation.y = 0.0 if kind == "cat" else 0.4
		add_child(root)
		rig["kind"] = kind
		rig["pos"] = pos
		rig["yaw"] = root.rotation.y
		rig["state"] = "rest"
		rig["state_time"] = 0.0
		rig["happy_timer"] = 0.0
		rig["idle_near_time"] = 0.0
		rig["gait"] = 0.0
		rig["speed"] = 0.0
		rig["shore_target"] = Vector3.INF
		_pets[kind] = rig

	var active_kind: String = manager.store.active_pet() if manager else ""
	if active_kind != "" and _pets.has(active_kind):
		_place_near_player(active_kind, 2.1)


func _make_mat(hex: String, rough := 0.82, metal := 0.0, emissive := "") -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = rough
	mat.metallic = metal
	if emissive != "":
		mat.emission_enabled = true
		mat.emission = Color(emissive)
		mat.emission_energy_multiplier = 0.65
	return mat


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


func _add_sphere(parent: Node3D, rad: float, pos: Vector3, mat: StandardMaterial3D, scl := Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = rad
	sm.height = rad * 2.0
	sm.radial_segments = 14
	sm.rings = 10
	m.mesh = sm
	m.material_override = mat
	m.position = pos
	m.scale = scl
	parent.add_child(m)
	return m


func _add_cyl(parent: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, mat: StandardMaterial3D, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = h
	cm.radial_segments = 12
	m.mesh = cm
	m.material_override = mat
	m.position = pos
	m.rotation = rot
	parent.add_child(m)
	return m


func _build_nametag(parent: Node3D, text: String, col: Color, y: float) -> Label3D:
	var lbl := Label3D.new()
	lbl.font = CN
	lbl.font_size = 34
	lbl.pixel_size = 0.0028
	lbl.outline_size = 6
	lbl.modulate = col
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.position = Vector3(0.0, y, 0.0)
	lbl.text = text
	lbl.visibility_range_end = 15.0
	parent.add_child(lbl)
	return lbl


func _build_cat_rig() -> Dictionary:
	# Orange tabby cat (~0.32 m shoulder height, ~0.52 m body length), facing -Z.
	var root := Node3D.new()
	var orange := _make_mat("e89444", 0.85)
	var stripe := _make_mat("c46d25", 0.88)
	var cream := _make_mat("fff3de", 0.84)
	var pink := _make_mat("f2a7a7", 0.72)
	var eye_mat := _make_mat("201b16", 0.25)
	var eye_glow := _make_mat("b5d979", 0.2, 0.0, "6f9142")
	var collar := _make_mat("5fd4c2", 0.45)
	var bell := _make_mat("ffd166", 0.25, 0.75)

	var body := Node3D.new()
	body.position = Vector3(0.0, 0.25, 0.0)
	root.add_child(body)

	# Torso + cream belly + snug tabby back stripes
	_add_sphere(body, 0.145, Vector3(0.0, 0.02, 0.0), orange, Vector3(0.88, 0.82, 1.85))
	_add_sphere(body, 0.115, Vector3(0.0, -0.025, -0.02), cream, Vector3(0.82, 0.65, 1.65))
	for z_off in [-0.10, -0.01, 0.08]:
		_add_sphere(body, 0.118, Vector3(0.0, 0.055, z_off), stripe, Vector3(1.06, 0.62, 0.34))
	# Collar + bell
	_add_cyl(body, 0.085, 0.092, 0.032, Vector3(0.0, 0.065, -0.20), collar, Vector3(0.45, 0.0, 0.0))
	_add_sphere(body, 0.022, Vector3(0.0, 0.018, -0.255), bell)

	# Head pivot (facing -Z)
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.10, -0.24)
	body.add_child(head)
	_add_sphere(head, 0.125, Vector3(0.0, 0.02, -0.05), orange, Vector3(1.06, 0.94, 0.98))
	_add_sphere(head, 0.058, Vector3(0.0, -0.025, -0.145), cream, Vector3(1.18, 0.72, 0.76))
	_add_sphere(head, 0.017, Vector3(0.0, -0.008, -0.185), pink, Vector3(1.2, 0.8, 0.8))
	# Stripes on forehead
	_add_box(head, Vector3(0.024, 0.03, 0.07), Vector3(-0.028, 0.105, -0.085), stripe)
	_add_box(head, Vector3(0.024, 0.03, 0.07), Vector3(0.028, 0.105, -0.085), stripe)
	# Eyes
	for sx in [-1.0, 1.0]:
		_add_sphere(head, 0.024, Vector3(sx * 0.048, 0.032, -0.148), eye_glow, Vector3(1.0, 1.0, 0.65))
		_add_sphere(head, 0.013, Vector3(sx * 0.048, 0.032, -0.160), eye_mat, Vector3(0.55, 1.0, 0.5))
		# Pointed ears
		_add_cyl(head, 0.004, 0.038, 0.085, Vector3(sx * 0.072, 0.132, -0.035), orange, Vector3(0.12, 0.0, -sx * 0.24))
		_add_cyl(head, 0.003, 0.022, 0.055, Vector3(sx * 0.072, 0.126, -0.052), pink, Vector3(0.12, 0.0, -sx * 0.24))

	# 4 articulated legs
	var legs: Dictionary = {}
	var leg_offsets: Dictionary = {
		"fl": Vector3(-0.075, -0.04, -0.145),
		"fr": Vector3(0.075, -0.04, -0.145),
		"bl": Vector3(-0.078, -0.035, 0.155),
		"br": Vector3(0.078, -0.035, 0.155),
	}
	for lname in leg_offsets:
		var pivot := Node3D.new()
		pivot.position = leg_offsets[lname]
		body.add_child(pivot)
		_add_cyl(pivot, 0.036, 0.028, 0.18, Vector3(0.0, -0.09, 0.0), orange)
		_add_sphere(pivot, 0.033, Vector3(0.0, -0.185, -0.018), cream, Vector3(1.0, 0.72, 1.25))
		legs[lname] = pivot

	# Articulated tail
	var tail_base := Node3D.new()
	tail_base.position = Vector3(0.0, 0.06, 0.235)
	body.add_child(tail_base)
	_add_cyl(tail_base, 0.024, 0.030, 0.22, Vector3(0.0, 0.09, 0.06), orange, Vector3(0.55, 0.0, 0.0))
	var tail_tip := Node3D.new()
	tail_tip.position = Vector3(0.0, 0.175, 0.12)
	tail_base.add_child(tail_tip)
	_add_cyl(tail_tip, 0.019, 0.024, 0.18, Vector3(0.0, 0.08, 0.03), stripe, Vector3(0.28, 0.0, 0.0))
	_add_sphere(tail_tip, 0.024, Vector3(0.0, 0.165, 0.052), cream)

	var tag: Label3D = _build_nametag(root, "大橘  ·  E 抚摸", Color("ffcb7d"), 0.86)
	return {
		"root": root,
		"body": body,
		"body_y": 0.25,
		"head": head,
		"legs": legs,
		"tail_base": tail_base,
		"tail_tip": tail_tip,
		"tag": tag,
	}


func _build_dog_rig() -> Dictionary:
	# Campus yellow dog (~0.54 m shoulder height, ~0.82 m body length), facing -Z.
	var root := Node3D.new()
	var ochre := _make_mat("d9a04e", 0.85)
	var dark_fur := _make_mat("a66f2a", 0.88)
	var cream := _make_mat("f7e6c4", 0.84)
	var nose_mat := _make_mat("2a221d", 0.28)
	var tongue := _make_mat("f07b8a", 0.55)
	var collar := _make_mat("d94f3d", 0.45)
	var bell := _make_mat("ffd166", 0.24, 0.78)

	var body := Node3D.new()
	body.position = Vector3(0.0, 0.42, 0.0)
	root.add_child(body)

	# Muscular torso + cream chest + soft saddle fur
	_add_sphere(body, 0.195, Vector3(0.0, 0.03, -0.02), ochre, Vector3(0.92, 0.88, 1.98))
	_add_sphere(body, 0.165, Vector3(0.0, 0.01, -0.24), cream, Vector3(0.86, 0.88, 0.92))
	_add_sphere(body, 0.165, Vector3(0.0, 0.095, 0.04), dark_fur, Vector3(0.92, 0.62, 1.52))
	# Red collar + gold tag
	_add_cyl(body, 0.118, 0.128, 0.046, Vector3(0.0, 0.095, -0.32), collar, Vector3(0.42, 0.0, 0.0))
	_add_sphere(body, 0.028, Vector3(0.0, 0.028, -0.395), bell)

	# Head pivot
	var head := Node3D.new()
	head.position = Vector3(0.0, 0.15, -0.36)
	body.add_child(head)
	_add_sphere(head, 0.145, Vector3(0.0, 0.03, -0.06), ochre, Vector3(0.98, 0.94, 1.08))
	_add_box(head, Vector3(0.11, 0.09, 0.15), Vector3(0.0, -0.015, -0.19), cream)
	_add_sphere(head, 0.028, Vector3(0.0, 0.012, -0.268), nose_mat, Vector3(1.25, 0.85, 0.85))
	_add_box(head, Vector3(0.038, 0.014, 0.055), Vector3(0.0, -0.055, -0.22), tongue, Vector3(0.35, 0.0, 0.0))
	for sx in [-1.0, 1.0]:
		_add_sphere(head, 0.024, Vector3(sx * 0.062, 0.065, -0.175), nose_mat)
		# Floppy folded ears
		_add_box(head, Vector3(0.055, 0.125, 0.095), Vector3(sx * 0.132, 0.065, -0.045), dark_fur, Vector3(0.18, 0.0, sx * 0.34))

	# 4 articulated legs
	var legs: Dictionary = {}
	var leg_offsets: Dictionary = {
		"fl": Vector3(-0.11, -0.055, -0.245),
		"fr": Vector3(0.11, -0.055, -0.245),
		"bl": Vector3(-0.115, -0.05, 0.25),
		"br": Vector3(0.115, -0.05, 0.25),
	}
	for lname in leg_offsets:
		var pivot := Node3D.new()
		pivot.position = leg_offsets[lname]
		body.add_child(pivot)
		_add_cyl(pivot, 0.048, 0.038, 0.33, Vector3(0.0, -0.165, 0.0), ochre)
		_add_sphere(pivot, 0.044, Vector3(0.0, -0.34, -0.022), cream, Vector3(1.0, 0.65, 1.3))
		legs[lname] = pivot

	# Curled happy tail
	var tail_base := Node3D.new()
	tail_base.position = Vector3(0.0, 0.11, 0.345)
	body.add_child(tail_base)
	_add_cyl(tail_base, 0.032, 0.040, 0.26, Vector3(0.0, 0.11, 0.075), ochre, Vector3(0.62, 0.0, 0.0))
	var tail_tip := Node3D.new()
	tail_tip.position = Vector3(0.0, 0.215, 0.145)
	tail_base.add_child(tail_tip)
	_add_cyl(tail_tip, 0.022, 0.032, 0.21, Vector3(0.0, 0.09, 0.035), cream, Vector3(0.26, 0.0, 0.0))

	var tag: Label3D = _build_nametag(root, "阿黄  ·  E 抚摸", Color("ffd98a"), 1.15)
	return {
		"root": root,
		"body": body,
		"body_y": 0.42,
		"head": head,
		"legs": legs,
		"tail_base": tail_base,
		"tail_tip": tail_tip,
		"tag": tag,
	}


func get_pet_pos(kind: String) -> Vector3:
	if _pets.has(kind):
		return _pets[kind]["pos"]
	return Vector3.INF


func get_pet_state(kind: String) -> String:
	if _pets.has(kind):
		return String(_pets[kind]["state"])
	return ""


func _is_walkable(p: Vector3) -> bool:
	return game.town.surface(p) in [1, 2, 3]


func _find_walkable_near(anchor: Vector3, pref_dir: Vector3, radius := 2.0) -> Vector3:
	var base_dir := Vector3(pref_dir.x, 0.0, pref_dir.z)
	if base_dir.length_squared() < 0.001:
		base_dir = Vector3.RIGHT
	base_dir = base_dir.normalized()
	for ang in [0.0, 0.55, -0.55, 1.1, -1.1, 1.8, -1.8, PI]:
		var d: Vector3 = base_dir.rotated(Vector3.UP, ang)
		var cand: Vector3 = anchor + d * radius
		if _is_walkable(cand):
			cand.y = game.town.level(cand)
			return cand
	for dist in [3.5, 5.5, 8.0]:
		for i in 12:
			var ang: float = TAU * float(i) / 12.0
			var cand: Vector3 = anchor + Vector3(cos(ang), 0.0, sin(ang)) * dist
			if _is_walkable(cand):
				cand.y = game.town.level(cand)
				return cand
	return Vector3.INF


func _place_near_player(kind: String, dist := 2.0) -> void:
	if not _pets.has(kind):
		return
	var p: Vector3 = game.avatar.position
	if not _is_walkable(p):
		return
	var fwd := Basis(Vector3.UP, game.heading)
	var flank: Vector3 = fwd * Vector3(1.0, 0.0, 0.35)
	var target: Vector3 = _find_walkable_near(p, flank, dist)
	if not target.is_finite():
		return
	var rig: Dictionary = _pets[kind]
	rig["pos"] = target
	rig["yaw"] = game.heading
	rig["state"] = "sit"
	rig["state_time"] = 0.0
	rig["shore_target"] = Vector3.INF
	(rig["root"] as Node3D).position = target
	(rig["root"] as Node3D).rotation.y = game.heading


func summon_pet(kind: String) -> void:
	manager.store.set_active_pet(kind)
	if kind == "":
		game.inform("已让小伙伴先回鼎新广场休息啦")
		return
	if _pets.has(kind):
		_place_near_player(kind, 2.05)
		var spec: Dictionary = PET_SPECS[kind]
		var sfx_name := "cat_meow" if kind == "cat" else "dog_bark"
		manager.play_sfx(sfx_name, 1.0, -11.0)
		_spawn_hearts(_pets[kind]["pos"] + Vector3.UP * (0.65 if kind == "cat" else 0.92), 3)
		game.inform("%s「%s」已来到身边陪你逛吉大！" % [String(spec["species"]), String(spec["name"])])


func nearby_pet() -> String:
	if game.mode != "walk" or game.flight.active:
		return ""
	if manager and manager.vehicles.is_active():
		return ""
	var p: Vector3 = game.avatar.position
	var best_kind := ""
	var best_d2: float = PET_REACH * PET_REACH
	for kind in PET_ORDER:
		if not _pets.has(kind):
			continue
		var pet_p: Vector3 = _pets[kind]["pos"]
		var d2: float = p.distance_squared_to(pet_p)
		if d2 <= best_d2:
			best_d2 = d2
			best_kind = kind
	return best_kind


func pet_nearby(treat := false) -> bool:
	var kind: String = nearby_pet()
	if kind == "":
		return false
	return interact_pet(kind, treat)


func interact_pet(kind: String, treat := false) -> bool:
	if not _pets.has(kind):
		return false
	var rig: Dictionary = _pets[kind]
	var spec: Dictionary = PET_SPECS[kind]
	var res: Dictionary = manager.store.record_pet_interaction(kind, treat)
	rig["state"] = "happy"
	rig["state_time"] = 0.0
	rig["happy_timer"] = 0.95
	var sfx_name := "cat_meow" if kind == "cat" else "dog_bark"
	manager.play_sfx(sfx_name, 1.08 if treat else 1.0, -10.0)
	_spawn_hearts((rig["pos"] as Vector3) + Vector3.UP * (0.65 if kind == "cat" else 0.92), 5 if treat else 4)

	var pet_name: String = String(spec["name"])
	if bool(res["newly_adopted"]):
		game.inform("已领养%s「%s」！它会一直陪你逛吉大" % [String(spec["species"]), pet_name])
	elif treat:
		game.inform("投喂%s小零食  ·  亲密度 %d（Lv.%d %s）" % [pet_name, int(res["affinity"]), int(res["level"]), String(res["title"])])
	else:
		game.inform("抚摸%s  ·  亲密度 %d（Lv.%d %s）" % [pet_name, int(res["affinity"]), int(res["level"]), String(res["title"])])
	return true


func _spawn_hearts(origin: Vector3, count := 4) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = PINK
	var gold_mat := StandardMaterial3D.new()
	gold_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gold_mat.albedo_color = GOLD
	for i in count:
		var node := Node3D.new()
		var use_mat: StandardMaterial3D = gold_mat if (i % 2 == 1) else mat
		_add_sphere(node, 0.042, Vector3(-0.028, 0.015, 0.0), use_mat)
		_add_sphere(node, 0.042, Vector3(0.028, 0.015, 0.0), use_mat)
		_add_box(node, Vector3(0.056, 0.056, 0.042), Vector3(0.0, -0.015, 0.0), use_mat, Vector3(0.0, 0.0, PI * 0.25))
		var jitter := Vector3(_rng.randf_range(-0.28, 0.28), _rng.randf_range(-0.04, 0.14), _rng.randf_range(-0.28, 0.28))
		node.position = origin + jitter
		add_child(node)
		_hearts.append({
			"node": node,
			"vel": Vector3(_rng.randf_range(-0.18, 0.18), _rng.randf_range(0.68, 1.05), _rng.randf_range(-0.18, 0.18)),
			"age": 0.0,
			"dur": _rng.randf_range(1.1, 1.55),
		})


func _nearest_swan_pos(p: Vector3) -> Vector3:
	if not game.town or not game.town.swans:
		return Vector3.INF
	var best: Vector3 = Vector3.INF
	var best_d2: float = SWAN_WATCH_DIST * SWAN_WATCH_DIST
	for bird in game.town.swans.birds:
		var d2: float = p.distance_squared_to(bird.position)
		if d2 < best_d2:
			best_d2 = d2
			best = bird.position
	return best


func tick(dt: float) -> void:
	var hide_all: bool = manager and (manager.tour.active or manager.air_sports.glider_active)
	var show_tags: bool = game.hud.visible and not game.photo.active
	var active_kind: String = manager.store.active_pet() if manager else ""
	var player_pos: Vector3 = game.avatar.position
	var player_on_water: bool = game.town.surface(player_pos) == 6
	var player_moving: bool = absf(game.speed) > 0.35
	var raining: bool = game.climate and game.climate.weather == 1

	# Update floating heart particles
	for i in range(_hearts.size() - 1, -1, -1):
		var h: Dictionary = _hearts[i]
		h["age"] = float(h["age"]) + dt
		var u: float = float(h["age"]) / float(h["dur"])
		var node: Node3D = h["node"]
		if u >= 1.0:
			node.queue_free()
			_hearts.remove_at(i)
			continue
		node.position += (h["vel"] as Vector3) * dt
		node.rotation.y += dt * 2.2
		var sc: float = (1.0 + 0.25 * sin(u * PI)) * (1.0 - smoothstep(0.65, 1.0, u))
		node.scale = Vector3.ONE * maxf(0.01, sc)

	for kind in PET_ORDER:
		if not _pets.has(kind):
			continue
		var rig: Dictionary = _pets[kind]
		var root: Node3D = rig["root"]
		root.visible = not hide_all
		var tag: Label3D = rig["tag"]
		tag.visible = show_tags and not hide_all
		if hide_all:
			continue

		var adopted: bool = manager.store.is_pet_adopted(kind)
		var spec: Dictionary = PET_SPECS[kind]
		tag.text = "%s  ·  E %s" % [String(spec["name"]), "抚摸" if adopted else "领养"]

		var pos: Vector3 = rig["pos"]
		var yaw: float = float(rig["yaw"])
		var state: String = String(rig["state"])
		var st_time: float = float(rig["state_time"]) + dt
		var happy_t: float = maxf(0.0, float(rig["happy_timer"]) - dt)
		rig["happy_timer"] = happy_t

		var desired_speed := 0.0
		var look_target := Vector3.INF
		var is_active: bool = (kind == active_kind)

		if happy_t > 0.0:
			state = "happy"
			look_target = player_pos
		elif is_active:
			var dist_to_player: float = Vector2(pos.x - player_pos.x, pos.z - player_pos.z).length()
			if dist_to_player > LEASH_SNAP_DIST and not player_on_water and _is_walkable(player_pos):
				_place_near_player(kind, 2.2)
				pos = rig["pos"]
				yaw = float(rig["yaw"])

			var target_pos: Vector3 = pos
			if player_on_water:
				# Keep pet dry on the shoreline/dock watching the player on the lake.
				var shore: Vector3 = rig["shore_target"]
				if not shore.is_finite() or shore.distance_to(player_pos) > 36.0:
					if manager.vehicles.is_active():
						var dock_2d: Vector2 = manager.vehicles.active_dock_stand()
						var dock_pt := Vector3(dock_2d.x, 0.0, -dock_2d.y)
						dock_pt.y = game.town.level(dock_pt)
						shore = dock_pt
					else:
						shore = _find_walkable_near(pos, Vector3.ZERO, 0.5)
					rig["shore_target"] = shore
				target_pos = shore if shore.is_finite() else pos
				look_target = player_pos
			else:
				rig["shore_target"] = Vector3.INF
				var follow_r: float = RAIN_DIST if raining else FOLLOW_DIST
				var fwd := Basis(Vector3.UP, game.heading)
				var flank: Vector3 = fwd * Vector3(1.0, 0.0, 0.35)
				var cand: Vector3 = player_pos + flank * follow_r
				if not _is_walkable(cand):
					cand = _find_walkable_near(player_pos, flank, follow_r)
				target_pos = cand if cand.is_finite() else player_pos

			var delta := Vector3(target_pos.x - pos.x, 0.0, target_pos.z - pos.z)
			var dist := delta.length()
			var follow_thresh: float = 0.72 if raining else 0.92
			if dist > follow_thresh:
				var move_dir := delta.normalized()
				var max_spd: float = clampf(dist * 2.1, 1.9, 11.2)
				if absf(game.speed) > 4.0 and dist > 2.2:
					max_spd = maxf(max_spd, absf(game.speed) * 1.08)
				var step_p: Vector3 = pos + move_dir * minf(dist, max_spd * dt)
				if _is_walkable(step_p):
					pos = step_p
					desired_speed = max_spd
				elif _is_walkable(Vector3(step_p.x, pos.y, pos.z)):
					pos.x = step_p.x
					desired_speed = max_spd * 0.7
				elif _is_walkable(Vector3(pos.x, pos.y, step_p.z)):
					pos.z = step_p.z
					desired_speed = max_spd * 0.7
				yaw = rotate_toward(yaw, atan2(-move_dir.x, -move_dir.z), dt * 7.8)
				state = "follow"
				rig["idle_near_time"] = 0.0
			else:
				var idle_t: float = float(rig["idle_near_time"]) + dt
				rig["idle_near_time"] = idle_t
				var swan_p: Vector3 = _nearest_swan_pos(pos)
				if raining:
					state = "rain_shelter"
					look_target = player_pos
				elif (player_on_water or swan_p.is_finite()) and not player_moving:
					state = "swan_watch"
					look_target = player_pos if player_on_water else swan_p
				elif idle_t > 2.6:
					var cycle: float = fposmod(idle_t - 2.6, 11.0)
					state = "stretch" if cycle > 8.6 else "sit"
				else:
					state = "rest"
		else:
			# Non-active pet idles around its campus home spot, glancing at swans/player.
			var home_2d: Vector2 = spec["home"]
			var home_p := Vector3(home_2d.x, 0.0, -home_2d.y)
			var delta_h := Vector3(home_p.x - pos.x, 0.0, home_p.z - pos.z)
			if delta_h.length() > 1.2:
				var dh := delta_h.normalized()
				var step_h: Vector3 = pos + dh * minf(delta_h.length(), 2.4 * dt)
				if _is_walkable(step_h):
					pos = step_h
					desired_speed = 2.4
					yaw = rotate_toward(yaw, atan2(-dh.x, -dh.z), dt * 5.0)
					state = "follow"
			else:
				var dist_p: float = pos.distance_to(player_pos)
				if dist_p < 7.0:
					look_target = player_pos
				if raining:
					state = "rain_shelter"
				else:
					state = "rest" if fmod(game.clock, 9.0) < 6.0 else "sit"

		if look_target.is_finite() and desired_speed < 0.1:
			var ld := Vector3(look_target.x - pos.x, 0.0, look_target.z - pos.z)
			if ld.length_squared() > 0.04:
				yaw = rotate_toward(yaw, atan2(-ld.x, -ld.z), dt * 4.2)

		var target_y: float = game.town.level(pos)
		pos.y = lerpf(pos.y, target_y, 1.0 - exp(-22.0 * dt))
		rig["pos"] = pos
		rig["yaw"] = yaw
		rig["speed"] = desired_speed
		if state != String(rig["state"]):
			st_time = 0.0
		rig["state"] = state
		rig["state_time"] = st_time
		rig["gait"] = fposmod(float(rig["gait"]) + dt * (2.6 + desired_speed * 2.4), TAU)

		root.position = pos
		root.rotation.y = yaw
		_animate_rig(rig, dt)


func _animate_rig(rig: Dictionary, _dt: float) -> void:
	var kind: String = String(rig["kind"])
	var state: String = String(rig["state"])
	var gait: float = float(rig["gait"])
	var spd: float = float(rig["speed"])
	var t: float = float(rig["state_time"]) + game.clock * 0.15
	var body: Node3D = rig["body"]
	var head: Node3D = rig["head"]
	var tail_base: Node3D = rig["tail_base"]
	var tail_tip: Node3D = rig["tail_tip"]
	var legs: Dictionary = rig["legs"]
	var base_y: float = float(rig["body_y"])

	var fl: Node3D = legs["fl"]
	var fr: Node3D = legs["fr"]
	var bl: Node3D = legs["bl"]
	var br: Node3D = legs["br"]

	var body_pitch := 0.0
	var body_y := base_y
	var head_pitch := 0.0
	var head_yaw := 0.0
	var tail_wag := 0.0
	var tail_lift := 0.0

	if state == "follow":
		var stride_amp: float = clampf(0.28 + spd * 0.06, 0.28, 0.68)
		fl.rotation.x = sin(gait) * stride_amp
		br.rotation.x = sin(gait) * stride_amp
		fr.rotation.x = sin(gait + PI) * stride_amp
		bl.rotation.x = sin(gait + PI) * stride_amp
		body_y = base_y + absf(sin(gait)) * (0.025 if kind == "cat" else 0.042)
		tail_wag = sin(game.clock * (7.5 if kind == "dog" else 4.2)) * (0.48 if kind == "dog" else 0.24)
		tail_lift = 0.25 if kind == "cat" else 0.35
	elif state == "happy":
		var hop: float = absf(sin(float(rig["state_time"]) * 12.0)) * (0.14 if kind == "cat" else 0.20)
		body_y = base_y + hop
		fl.rotation.x = -0.35
		fr.rotation.x = -0.35
		bl.rotation.x = 0.22
		br.rotation.x = 0.22
		head_pitch = 0.22
		tail_wag = sin(game.clock * 14.0) * 0.68
		tail_lift = 0.55
	elif state == "sit" or state == "rain_shelter":
		body_y = base_y - (0.045 if kind == "cat" else 0.08)
		body_pitch = 0.24 if state == "sit" else 0.08
		fl.rotation.x = -0.18
		fr.rotation.x = -0.18
		bl.rotation.x = 0.62
		br.rotation.x = 0.62
		head_pitch = -0.12 if state == "rain_shelter" else 0.04 * sin(t * 2.1)
		tail_wag = sin(game.clock * 3.8) * (0.34 if kind == "dog" else 0.16)
		tail_lift = -0.15 if state == "rain_shelter" else 0.05
	elif state == "stretch":
		body_y = base_y - 0.035
		body_pitch = -0.28
		fl.rotation.x = -0.78
		fr.rotation.x = -0.78
		bl.rotation.x = 0.18
		br.rotation.x = 0.18
		head_pitch = 0.28
		tail_lift = 0.45
		tail_wag = sin(game.clock * 3.0) * 0.12
	elif state == "swan_watch":
		body_y = base_y - (0.03 if kind == "cat" else 0.06)
		body_pitch = 0.14
		fl.rotation.x = -0.08
		fr.rotation.x = -0.08
		bl.rotation.x = 0.42
		br.rotation.x = 0.42
		head_pitch = 0.12
		head_yaw = 0.22 * sin(game.clock * 1.4)
		tail_wag = sin(game.clock * 6.0) * (0.45 if kind == "dog" else 0.22)
		tail_lift = 0.28
	else:
		# Calm breathing rest
		body_y = base_y + 0.006 * sin(game.clock * 2.4)
		fl.rotation.x = 0.0
		fr.rotation.x = 0.0
		bl.rotation.x = 0.0
		br.rotation.x = 0.0
		head_yaw = 0.18 * sin(game.clock * 0.9)
		tail_wag = sin(game.clock * 2.8) * (0.28 if kind == "dog" else 0.14)

	body.position.y = body_y
	body.rotation.x = body_pitch
	head.rotation = Vector3(head_pitch, head_yaw, 0.0)
	tail_base.rotation = Vector3(tail_lift, tail_wag, 0.0)
	tail_tip.rotation = Vector3(tail_lift * 0.35, tail_wag * 0.65, 0.0)
