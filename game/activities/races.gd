extends Node3D
## Multi-route ground/bike racing & aerial drone ring-course time trials.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const GOLD := Color("ffcc73")
const MINT := Color("71e5cf")
const SILVER := Color("d9e4ea")
const BRONZE := Color("d89b6a")
const PAPER := Color("fffaf0")
const INK := Color("101b22")
const GLASS := Color(0.024, 0.054, 0.074, 0.84)

const GROUND_PASS_RADIUS := 5.0
const DRONE_PASS_RADIUS := 6.2
const READY_GRACE := 0.5
const MAX_DURATION := 600.0

const COURSES := [
	{
		"id": "qinghu_sprint",
		"title": "清湖环湖冲刺赛",
		"mode": "foot",
		"mode_label": "徒步",
		"desc": "环绕南、北清湖与清湖桥一圈，考验快跑节奏。",
		"medals": [105.0, 135.0, 180.0],
		"rewards": [18, 12, 8],
		"points": [
			Vector2(70.5, 785.55), Vector2(111.3, 753.3), Vector2(120.5, 666.5),
			Vector2(119.9, 625.0), Vector2(123.5, 574.2), Vector2(61.0, 643.0),
			Vector2(10.0, 720.0), Vector2(54.1, 785.9),
		],
	},
	{
		"id": "south_sprint",
		"title": "运动场—敬信短跑",
		"mode": "foot",
		"mode_label": "徒步",
		"desc": "自中心运动场出发经湖畔南路冲向敬信楼北门。",
		"medals": [88.0, 115.0, 155.0],
		"rewards": [15, 10, 6],
		"points": [
			Vector2(-274.5, 689.0), Vector2(-180.0, 688.0), Vector2(-122.0, 688.0),
			Vector2(-89.0, 820.0), Vector2(-89.0, 905.0), Vector2(35.0, 876.0),
			Vector2(112.0, 813.0),
		],
	},
	{
		"id": "campus_bike",
		"title": "鼎新—东门单车速递",
		"mode": "bike",
		"mode_label": "骑行",
		"desc": "横贯鼎新南门、五月花广场直抵东门。",
		"medals": [225.0, 270.0, 330.0],
		"rewards": [22, 15, 10],
		"points": [
			Vector2(0.0, 286.0), Vector2(-290.0, 320.0), Vector2(-541.0, 643.0),
			Vector2(-852.0, 791.0), Vector2(-969.0, 1092.0), Vector2(-1091.2, 1035.6),
			Vector2(-1240.0, 1140.0), Vector2(-1385.4, 1238.0),
		],
	},
	{
		"id": "drone_rings",
		"title": "清湖—鼎新无人机穿越赛",
		"mode": "drone",
		"mode_label": "无人机",
		"desc": "自鼎新旗台起飞，穿越 10 道高空光环折返。",
		"medals": [78.0, 105.0, 145.0],
		"rewards": [20, 14, 9],
		"launch": Vector3(12.0, 268.0, 18.0),
		"rings": [
			Vector3(4.0, 325.0, 17.0), Vector3(18.0, 415.0, 16.0), Vector3(55.0, 495.0, 15.0),
			Vector3(92.0, 585.0, 12.0), Vector3(61.0, 643.0, 9.5), Vector3(68.0, 725.0, 14.0),
			Vector3(95.0, 670.0, 20.0), Vector3(125.0, 535.0, 24.0), Vector3(58.0, 405.0, 26.0),
			Vector3(6.0, 305.0, 24.0),
		],
	},
]

var game
var manager
var active_id := ""
var active_course: Dictionary = {}
var checkpoints: Array[Vector3] = []
var next_idx := 0
var elapsed := 0.0
var grace := 0.0
var _prev_pos := Vector3.INF
var _result_text := ""
var _result_sub := ""
var _result_timer := 0.0
var _spin := 0.0

var _visual_root := Node3D.new()
var _active_marker := Node3D.new()
var _next_marker := Node3D.new()
var _guide_line := MeshInstance3D.new()
var _ring_halo: MeshInstance3D
var _floor_halo: MeshInstance3D
var _gate_label := Label3D.new()


func _ready() -> void:
	add_child(_visual_root)
	_visual_root.add_child(_active_marker)
	_visual_root.add_child(_next_marker)
	_guide_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_visual_root.add_child(_guide_line)
	_gate_label.font = CN
	_gate_label.font_size = 64
	_gate_label.pixel_size = 0.011
	_gate_label.outline_size = 10
	_gate_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_gate_label.no_depth_test = true
	_gate_label.visibility_range_end = 220.0
	_visual_root.add_child(_gate_label)
	_visual_root.visible = false


static func course_by_id(id: String) -> Dictionary:
	for c in COURSES:
		if String(c["id"]) == id:
			return c
	return {}


static func medal_name(medal: int) -> String:
	match medal:
		3: return "金牌"
		2: return "银牌"
		1: return "铜牌"
		_: return "未完成"


static func medal_color(medal: int) -> Color:
	match medal:
		3: return GOLD
		2: return SILVER
		1: return BRONZE
		_: return Color("8fa3a8")


static func format_time(sec: float) -> String:
	var clamped: float = maxf(0.0, sec)
	var mins: int = int(clamped) / 60
	var rem: float = clamped - float(mins * 60)
	return "%02d:%05.2f" % [mins, rem]


func is_active() -> bool:
	return not active_id.is_empty()


func active_target_2d() -> Vector2:
	if not is_active() or next_idx >= checkpoints.size():
		return Vector2.INF
	var p: Vector3 = checkpoints[next_idx]
	return Vector2(p.x, -p.z)


func _world_ground_point(atlas_pt: Vector2) -> Vector3:
	var p := Vector3(atlas_pt.x, 0.0, -atlas_pt.y)
	p.y = game.town.level(p)
	return p


func _world_ring_point(ring_def: Vector3) -> Vector3:
	var base := Vector3(ring_def.x, 0.0, -ring_def.y)
	var floor_y: float = maxf(game.town.level(base), game.clearance.floor_y(game, base))
	base.y = minf(game.flight.CEILING - 5.0, floor_y + ring_def.z)
	return base


func _compute_medal(course: Dictionary, sec: float) -> int:
	var medals: Array = course["medals"]
	if sec <= float(medals[0]):
		return 3
	if sec <= float(medals[1]):
		return 2
	if sec <= float(medals[2]):
		return 1
	return 0


func _build_checkpoints(course: Dictionary) -> Array[Vector3]:
	var pts: Array[Vector3] = []
	if String(course["mode"]) == "drone":
		for r in course["rings"]:
			pts.append(_world_ring_point(r))
	else:
		for pt in course["points"]:
			pts.append(_world_ground_point(pt))
	return pts


func start_course(id: String, warp := true) -> bool:
	var course: Dictionary = course_by_id(id)
	if course.is_empty():
		return false
	if game.session and game.session.d.race != "":
		game.inform("请先结束当前清湖计时后再开始新挑战")
		return false

	active_id = id
	active_course = course
	checkpoints = _build_checkpoints(course)
	elapsed = 0.0
	grace = READY_GRACE
	_prev_pos = Vector3.INF
	_result_timer = 0.0

	var mode_str: String = String(course["mode"])
	if mode_str == "drone":
		next_idx = 0
		var launch_def: Vector3 = course["launch"]
		var launch_pt := Vector3(launch_def.x, 0.0, -launch_def.y)
		launch_pt.y = maxf(game.town.level(launch_pt), game.clearance.floor_y(game, launch_pt))
		var aim_pt: Vector3 = checkpoints[0]
		var yaw_to_ring: float = atan2(-(aim_pt.x - launch_pt.x), -(aim_pt.z - launch_pt.z))
		if not game.flight.active:
			if game.mode not in ["walk", "ride", "sit"]:
				game.begin("walk")
			game.flight.toggle(game)
		if game.flight.active:
			game.flight.place(game, launch_pt, yaw_to_ring, launch_def.z)
			var delta: Vector3 = aim_pt - game.cam.position
			var horiz: float = Vector2(delta.x, delta.z).length()
			game.flight.to_pitch = clampf(atan2(delta.y, maxf(horiz, 0.1)), -1.2, 1.2)
			game.flight.pitch = game.flight.to_pitch
			game.photo._stream()
			game.extras.update_local(0.016, game.cam.position, game.town)
		_prev_pos = game.cam.position
		game.inform("穿越赛开始  ·  穿越 10 道金色光环")
	else:
		if game.flight.active:
			game.flight.toggle(game)
		var start_2d: Vector2 = course["points"][0]
		var cp1_2d: Vector2 = course["points"][1]
		var start_yaw: float = atan2(-(cp1_2d.x - start_2d.x), -(start_2d.y - cp1_2d.y))
		# Check if warping in roam mode.
		if warp and not game.session:
			var dest := start_2d
			if mode_str == "bike" and game.mode != "ride":
				var best_dist: float = INF
				var best_bike := Vector2.INF
				for s in game.street.all:
					if s.is_bike and s.kind == "bike":
						var bp: Vector3 = s.pos()
						var b2 := Vector2(bp.x, -bp.z)
						var dist: float = b2.distance_to(start_2d)
						if dist < best_dist:
							best_dist = dist
							best_bike = b2
				if best_dist <= 28.0:
					dest = best_bike
			game.travel_to(dest, start_yaw)
			next_idx = 1 if Vector2(game.avatar.position.x, -game.avatar.position.z).distance_to(start_2d) <= 18.0 else 0
		else:
			var p2 := Vector2(game.avatar.position.x, -game.avatar.position.z)
			next_idx = 1 if p2.distance_to(start_2d) <= 14.0 else 0
		_prev_pos = game.avatar.position
		if mode_str == "bike" and game.mode != "ride":
			game.inform("单车速递开始  ·  按 E 骑上附近单车或直接冲刺")
		else:
			game.inform("%s开始  ·  按 R 重跑，Backspace 放弃" % String(course["title"]))

	_rebuild_markers()
	_visual_root.visible = true
	return true


func restart() -> void:
	if is_active():
		start_course(active_id, true)


func cancel(silent := false) -> void:
	if not is_active():
		return
	active_id = ""
	active_course = {}
	checkpoints.clear()
	next_idx = 0
	elapsed = 0.0
	_prev_pos = Vector3.INF
	_visual_root.visible = false
	_clear_group(_active_marker)
	_clear_group(_next_marker)
	_guide_line.mesh = null
	if not silent:
		game.inform("已退出竞速挑战")


func _clear_group(node: Node3D) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _make_emissive_mat(color: Color, alpha := 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _build_ground_gate(parent: Node3D, pos: Vector3, dir_to_next: Vector3, color: Color, is_active_gate: bool) -> void:
	parent.position = pos
	var flat := Vector3(dir_to_next.x, 0.0, dir_to_next.z)
	if flat.length_squared() > 0.001:
		parent.rotation.y = atan2(-flat.x, -flat.z)
	else:
		parent.rotation.y = 0.0

	var mat := _make_emissive_mat(color, 0.92 if is_active_gate else 0.42)
	var height: float = 4.6 if is_active_gate else 3.4
	var span: float = 4.8 if is_active_gate else 3.8
	var thick: float = 0.22 if is_active_gate else 0.14

	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(thick, height, thick)
		pillar.mesh = box
		pillar.material_override = mat
		pillar.position = Vector3(side * span * 0.5, height * 0.5, 0.0)
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(pillar)

	var bar := MeshInstance3D.new()
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(span + thick, thick, thick)
	bar.mesh = bar_mesh
	bar.material_override = mat
	bar.position = Vector3(0.0, height, 0.0)
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(bar)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = span * 0.52
	torus.outer_radius = span * 0.57
	torus.rings = 32
	torus.ring_segments = 10
	ring.mesh = torus
	ring.material_override = mat
	ring.position = Vector3(0.0, 0.16, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	if is_active_gate:
		_floor_halo = ring


func _build_aerial_ring(parent: Node3D, pos: Vector3, tangent: Vector3, color: Color, is_active_ring: bool) -> void:
	parent.position = pos
	var flat := tangent.normalized() if tangent.length_squared() > 0.001 else Vector3.FORWARD
	var look_target := pos + flat
	if absf(flat.y) < 0.98:
		parent.look_at(look_target, Vector3.UP)
	else:
		parent.look_at(look_target, Vector3.RIGHT)

	var mat := _make_emissive_mat(color, 0.94 if is_active_ring else 0.45)
	var torus_node := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 4.3 if is_active_ring else 3.6
	torus.outer_radius = 4.8 if is_active_ring else 4.0
	torus.rings = 48
	torus.ring_segments = 12
	torus_node.mesh = torus
	torus_node.material_override = mat
	torus_node.rotation.x = PI * 0.5
	torus_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(torus_node)

	if is_active_ring:
		var inner := MeshInstance3D.new()
		var inner_mesh := TorusMesh.new()
		inner_mesh.inner_radius = 3.55
		inner_mesh.outer_radius = 3.72
		inner_mesh.rings = 40
		inner_mesh.ring_segments = 8
		inner.mesh = inner_mesh
		inner.material_override = _make_emissive_mat(MINT, 0.65)
		inner.rotation.x = PI * 0.5
		inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(inner)
		_ring_halo = inner


func _rebuild_markers() -> void:
	_clear_group(_active_marker)
	_clear_group(_next_marker)
	_ring_halo = null
	_floor_halo = null
	_guide_line.mesh = null
	if not is_active() or next_idx >= checkpoints.size():
		return

	var is_drone: bool = String(active_course["mode"]) == "drone"
	var cur: Vector3 = checkpoints[next_idx]
	var prev_pt: Vector3 = checkpoints[next_idx - 1] if next_idx > 0 else (game.cam.position if is_drone else game.avatar.position)
	var fwd: Vector3 = cur - prev_pt
	if next_idx + 1 < checkpoints.size():
		fwd = checkpoints[next_idx + 1] - cur
	var is_finish: bool = next_idx == checkpoints.size() - 1
	var col: Color = Color("ff7a59") if is_finish else GOLD

	if is_drone:
		_build_aerial_ring(_active_marker, cur, fwd, col, true)
		_gate_label.position = cur + Vector3.UP * 5.8
		_gate_label.pixel_size = 0.022
	else:
		_build_ground_gate(_active_marker, cur, fwd, col, true)
		_gate_label.position = cur + Vector3.UP * 5.4
		_gate_label.pixel_size = 0.011

	_gate_label.modulate = col
	_gate_label.text = "终点" if is_finish else "%02d / %02d" % [next_idx + 1, checkpoints.size()]

	if next_idx + 1 < checkpoints.size():
		var nxt: Vector3 = checkpoints[next_idx + 1]
		var nxt_fwd: Vector3 = nxt - cur
		if is_drone:
			_build_aerial_ring(_next_marker, nxt, nxt_fwd, MINT, false)
		else:
			_build_ground_gate(_next_marker, nxt, nxt_fwd, MINT, false)
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_LINES, _make_emissive_mat(MINT, 0.55))
		var lift := Vector3.ZERO if is_drone else Vector3.UP * 2.2
		im.surface_add_vertex(cur + lift)
		im.surface_add_vertex(nxt + lift)
		im.surface_end()
		_guide_line.mesh = im


func _segment_dist_sq_2d(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ax := a.x
	var az := a.z
	var dx := b.x - ax
	var dz := b.z - az
	var len_sq := dx * dx + dz * dz
	if len_sq < 0.00001:
		return (p.x - ax) * (p.x - ax) + (p.z - az) * (p.z - az)
	var t := clampf(((p.x - ax) * dx + (p.z - az) * dz) / len_sq, 0.0, 1.0)
	var cx := ax + dx * t
	var cz := az + dz * t
	return (p.x - cx) * (p.x - cx) + (p.z - cz) * (p.z - cz)


func _segment_dist_sq_3d(a: Vector3, b: Vector3, p: Vector3) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.00001:
		return a.distance_squared_to(p)
	var t := clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	return (a + ab * t).distance_squared_to(p)


func _advance_checkpoint() -> void:
	next_idx += 1
	if next_idx >= checkpoints.size():
		_complete_race()
		return
	if manager:
		manager.play_sfx("gate_pass", 0.96 + 0.03 * float(next_idx), -11.0)
	_rebuild_markers()


func _complete_race() -> void:
	var final_time: float = elapsed
	var medal: int = _compute_medal(active_course, final_time)
	var rewards: Array = active_course["rewards"]
	var coin_reward: int = int(rewards[3 - medal]) if medal > 0 else 0
	var rec: Dictionary = manager.store.record_race(active_id, final_time, medal)
	var title: String = String(active_course["title"])
	var badge: String = medal_name(medal)
	var pb_tag: String = "  ·  新纪录！" if bool(rec["is_pb"]) else ""

	_result_text = "%s  ·  %s" % [title, badge]
	_result_sub = "用时 %s  ·  最佳 %s%s" % [format_time(final_time), format_time(float(rec["best"])), pb_tag]
	if game.session and coin_reward > 0:
		game.session.d.cash = int(game.session.d.cash) + coin_reward
		game.session.changed()
		game.session.post("%s完成  ·  %s  %s  +%d 币" % [title, format_time(final_time), badge, coin_reward])
		_result_sub += "  ·  +%d 币" % coin_reward
	elif coin_reward > 0:
		game.inform("%s完成  ·  %s  %s" % [title, format_time(final_time), badge])
	_result_timer = 5.2

	if manager:
		manager.play_sfx("race_finish", 1.0, -9.0)
	cancel(true)


func force_pass_current() -> void:
	if is_active():
		_advance_checkpoint()


func tick(dt: float) -> void:
	_result_timer = maxf(0.0, _result_timer - dt)
	_spin += dt
	if not is_active():
		return

	_visual_root.visible = game.hud.visible and not game.photo.active
	if is_instance_valid(_floor_halo):
		_floor_halo.rotation.y = _spin * 1.4
	if is_instance_valid(_ring_halo):
		_ring_halo.scale = Vector3.ONE * (0.94 + 0.08 * sin(_spin * 3.8))

	elapsed += dt
	if elapsed > MAX_DURATION:
		game.inform("竞速超时，已自动结束")
		cancel(true)
		return
	if grace > 0.0:
		grace = maxf(0.0, grace - dt)

	var is_drone: bool = String(active_course["mode"]) == "drone"
	var cur_pos: Vector3 = game.cam.position if is_drone else game.avatar.position
	if not _prev_pos.is_finite():
		_prev_pos = cur_pos

	if next_idx < checkpoints.size():
		var target: Vector3 = checkpoints[next_idx]
		var passed := false
		if is_drone:
			passed = _segment_dist_sq_3d(_prev_pos, cur_pos, target) <= DRONE_PASS_RADIUS * DRONE_PASS_RADIUS
		else:
			passed = _segment_dist_sq_2d(_prev_pos, cur_pos, target) <= GROUND_PASS_RADIUS * GROUND_PASS_RADIUS
		if passed and grace <= 0.0:
			_advance_checkpoint()
	_prev_pos = cur_pos


func handle_input(e: InputEvent) -> bool:
	if not is_active():
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if k == KEY_R:
			restart()
			return true
		if k == KEY_BACKSPACE:
			cancel(false)
			return true
	return false


func draw_hud(canvas: Control) -> void:
	var w: float = canvas.size.x
	var h: float = canvas.size.y
	if _result_timer > 0.0 and not is_active():
		var alpha: float = clampf(_result_timer, 0.0, 1.0)
		var card := Rect2(w * 0.5 - 290.0, 92.0, 580.0, 92.0)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(GLASS, 0.88 * alpha)
		sb.set_corner_radius_all(16)
		sb.border_color = Color(GOLD, 0.75 * alpha)
		sb.set_border_width_all(2)
		canvas.draw_style_box(sb, card)
		canvas.draw_string(CN, Vector2(card.position.x, card.position.y + 38.0), _result_text, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 26, Color(GOLD, alpha))
		canvas.draw_string(CN, Vector2(card.position.x, card.position.y + 72.0), _result_sub, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, 19, Color(PAPER, alpha))

	if not is_active() or game.photo.active or not game.hud.visible:
		return

	var is_drone: bool = String(active_course["mode"]) == "drone"
	var bar_y: float = 118.0 if is_drone else 42.0
	var bar := Rect2(w * 0.5 - 252.0, bar_y, 504.0, 84.0)
	var style := StyleBoxFlat.new()
	style.bg_color = GLASS
	style.set_corner_radius_all(16)
	style.border_color = Color(GOLD, 0.52)
	style.set_border_width_all(1)
	canvas.draw_style_box(style, bar)

	var gold_target: float = float(active_course["medals"][0])
	canvas.draw_string(CN, Vector2(bar.position.x + 22.0, bar.position.y + 31.0), String(active_course["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, GOLD)
	canvas.draw_string(NUM, Vector2(bar.position.x + 22.0, bar.position.y + 68.0), format_time(elapsed), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, PAPER)
	var cp_text := "%02d / %02d" % [mini(next_idx + 1, checkpoints.size()), checkpoints.size()]
	canvas.draw_string(NUM, Vector2(bar.end.x - 165.0, bar.position.y + 64.0), cp_text, HORIZONTAL_ALIGNMENT_RIGHT, 145.0, 28, MINT)
	canvas.draw_string(CN, Vector2(bar.end.x - 245.0, bar.position.y + 30.0), "金 %s  ·  R 重跑 · 退格放弃" % format_time(gold_target), HORIZONTAL_ALIGNMENT_RIGHT, 225.0, 15, Color("c4d4d2"))

	# Screen-space directional beacon to current checkpoint.
	if next_idx < checkpoints.size():
		var target_3d: Vector3 = checkpoints[next_idx] + (Vector3.ZERO if is_drone else Vector3.UP * 2.5)
		var origin_3d: Vector3 = game.cam.position if is_drone else game.avatar.position
		var dist_m: int = roundi(origin_3d.distance_to(checkpoints[next_idx]))
		var behind: bool = game.cam.is_position_behind(target_3d)
		var proj: Vector2 = game.cam.unproject_position(target_3d)
		if behind:
			proj = Vector2(w - proj.x, h - 100.0)
		var margin := 64.0
		var clamped := Vector2(clampf(proj.x, margin, w - margin), clampf(proj.y, margin + 60.0, h - margin - 40.0))
		var on_screen: bool = not behind and proj.x >= margin and proj.x <= w - margin and proj.y >= margin + 60.0 and proj.y <= h - margin - 40.0
		if on_screen:
			canvas.draw_arc(clamped, 14.0, 0.0, TAU, 24, GOLD, 2.0, true)
			canvas.draw_string(NUM, Vector2(clamped.x - 36.0, clamped.y + 32.0), "%d m" % dist_m, HORIZONTAL_ALIGNMENT_CENTER, 72.0, 18, GOLD)
		else:
			var center := Vector2(w * 0.5, h * 0.5)
			var dir := (clamped - center).normalized()
			var tip := clamped + dir * 8.0
			var side := dir.orthogonal() * 7.0
			canvas.draw_colored_polygon(PackedVector2Array([tip, clamped - dir * 8.0 + side, clamped - dir * 8.0 - side]), GOLD)
			canvas.draw_string(NUM, Vector2(clamped.x - 36.0, clamped.y + 26.0), "%d m" % dist_m, HORIZONTAL_ALIGNMENT_CENTER, 72.0, 17, PAPER)
