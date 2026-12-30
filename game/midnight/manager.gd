extends Node3D
## Coordinator for 《吉大午夜怪谈 · 23:47 的清湖回响》 (Phase 4–6 Complete).

signal return_to_title_requested

const Store := preload("res://midnight/store.gd")
const Codex := preload("res://midnight/codex.gd")
const Story := preload("res://midnight/story.gd")
const Atmosphere := preload("res://midnight/atmosphere.gd")
const Tools := preload("res://midnight/tools.gd")
const Board := preload("res://midnight/board.gd")
const Stalker := preload("res://midnight/stalker.gd")
const EndingUI := preload("res://midnight/ending.gd")
const Doors := preload("res://interiors/doors.gd")
const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")

const PAPER := Color("fff5e8")
const GOLD := Color("ffcc73")
const CRIMSON := Color("e05858")
const VIOLET := Color("b47bff")
const SPECTRAL := Color("6ef2ff")
const INK := Color("0a1017")
const GLASS := Color(0.032, 0.038, 0.062, 0.88)

const SFX_FILES := {
	"flashlight_click": preload("res://sound/flashlight_click.ogg"),
	"shutter_spectral": preload("res://sound/shutter_spectral.ogg"),
	"page_turn": preload("res://sound/page_turn.ogg"),
}

var game
var store = Store.new()
var atmosphere = Atmosphere.new()
var tools = Tools.new()
var board = Board.new()
var stalker
var ending_ui
var overlay := Control.new()
var _beacons_root := Node3D.new()
var _sfx: Dictionary = {}
var _autosave_timer := 0.0
var _last_chapter := 1


func setup(g, canvas_layer: CanvasLayer, gentle := false, continue_save := false) -> void:
	game = g
	store.setup()
	if continue_save and store.has_save():
		store.load_data()
	else:
		store.start_new(gentle)

	add_child(atmosphere)
	add_child(tools)
	atmosphere.setup(g, self)
	tools.setup(g, self)

	stalker = Stalker.new()
	add_child(stalker)
	stalker.setup(store)

	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	canvas_layer.add_child(overlay)

	board.game = g
	board.manager = self
	canvas_layer.add_child(board)

	ending_ui = EndingUI.new()
	ending_ui.game = g
	ending_ui.continue_roam.connect(func(): pass)
	ending_ui.return_to_title.connect(func():
		save_progress()
		return_to_title_requested.emit()
	)
	canvas_layer.add_child(ending_ui)

	add_child(_beacons_root)
	_build_door_beacons()

	for sfx_name in SFX_FILES:
		var player := AudioStreamPlayer.new()
		player.stream = SFX_FILES[sfx_name]
		player.volume_db = -11.0
		add_child(player)
		_sfx[sfx_name] = player

	_last_chapter = refresh_chapter(false)

	# Move player to saved position or Midnight starting plaza.
	var pp: Array = store.data.get("player_pos", [Codex.SPAWN_AT.x, Codex.SPAWN_AT.y])
	var start_at := Vector2(float(pp[0]), float(pp[1]))
	var start_yaw: float = float(store.data.get("player_yaw", Codex.SPAWN_YAW))
	if game.travel_to(start_at, start_yaw) < 0.0:
		game.travel_to(Codex.SPAWN_AT, Codex.SPAWN_YAW)
	if atmosphere.dawn_mode:
		game.inform("05:45 · 雾已散去，可在晨光中自由漫游校园或按 Tab 查阅档案")
	else:
		game.inform("23:47 · 清湖起雾了。1/F 手电与UV · 2/R 收音机 · 3/V 幽影相机 · Tab 线索手册")


func refresh_chapter(announce := true) -> int:
	var ch: int = Story.evaluate_chapter(store.data)
	var changed: bool = store.set_chapter(ch)
	if changed or ch > _last_chapter:
		_last_chapter = ch
		if announce and game != null:
			game.inform("进入" + Story.chapter_title(ch))
	return ch


func trigger_outdoor_chase() -> void:
	if stalker == null or stalker.active or atmosphere.dawn_mode:
		return
	var p: Vector3 = game.avatar.position
	var fwd: Vector3 = -game.cam.global_basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 0.01:
		fwd = Vector3(0, 0, -1)
	fwd = fwd.normalized()
	var spawn_p := p + fwd * 15.0
	spawn_p.y = game.town.level(spawn_p)
	var best_safe := Vector3(p.x, p.y, p.z)
	var best_d := INF
	for title in Doors.MIDNIGHT_SITES:
		var site: Array = Doors.MIDNIGHT_SITES[title]
		var sp := Vector3(float(site[2]), 0.0, -float(site[3]))
		sp.y = game.town.level(sp)
		var d: float = p.distance_to(sp)
		if d < best_d:
			best_d = d
			best_safe = sp
	stalker.start_chase(spawn_p, best_safe, "outdoor_chase", false, 3.8, 2.2)
	game.inform("雾中传来急促脚步声！快冲向最近的红色入口信标或用手电照射逼退！")


func play_sfx(sfx_name: String, pitch := 1.0, vol_db := -11.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _sfx.has(sfx_name):
		return
	var player: AudioStreamPlayer = _sfx[sfx_name]
	player.pitch_scale = pitch
	player.volume_db = vol_db
	player.play()


func apply_atmosphere(env: Environment, sun: DirectionalLight3D) -> void:
	atmosphere.apply_atmosphere(env, sun)


func blocks_movement() -> bool:
	return board.visible or (ending_ui != null and ending_ui.visible)


func handles_escape() -> bool:
	return board.visible or (ending_ui != null and ending_ui.visible) or tools.camera_open or tools.radio_open


func try_interact() -> bool:
	if blocks_movement():
		return false
	var uv_id: String = tools.nearby_uv_clue()
	if uv_id != "":
		return tools.inspect_uv_clue(uv_id)
	return false


func save_progress() -> void:
	store.data["sanity"] = atmosphere.sanity
	store.data["flashlight_mode"] = tools.flashlight_mode
	store.data["radio_freq"] = tools.radio_freq
	store.save_position(game.avatar.position, game.yaw)


func handle_input(e: InputEvent) -> bool:
	if game.waiting_for_intro or game.atlas.visible or game.photo.active:
		return false
	if ending_ui != null and ending_ui.visible:
		return ending_ui.handle_input(e)
	if board.visible:
		return board.handle_input(e)

	if e is InputEventMouseButton and e.pressed:
		if tools.camera_open and e.button_index == MOUSE_BUTTON_LEFT:
			tools.capture_spectral()
			return true
		if tools.radio_open and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			tools.tune_radio(0.1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -0.1)
			return true

	if e is InputEventKey and e.pressed and not e.echo:
		if e.ctrl_pressed or e.alt_pressed or e.meta_pressed:
			return false
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if k == KEY_ESCAPE:
			if tools.camera_open:
				tools.toggle_camera()
				return true
			if tools.radio_open:
				tools.toggle_radio()
				return true
		if k == KEY_TAB or k == KEY_C:
			board.open()
			return true
		if k == KEY_1 or k == KEY_F:
			tools.cycle_flashlight()
			return true
		if k == KEY_2 or k == KEY_R:
			tools.toggle_radio()
			return true
		if k == KEY_3 or k == KEY_V:
			tools.toggle_camera()
			return true
		if tools.camera_open and (k == KEY_SPACE or k == KEY_ENTER or k == KEY_KP_ENTER):
			tools.capture_spectral()
			return true
		if tools.radio_open:
			var step: float = 0.5 if e.shift_pressed else 0.1
			if k == KEY_Q or k == KEY_LEFT:
				tools.tune_radio(-step)
				return true
			if k == KEY_E or k == KEY_RIGHT:
				tools.tune_radio(step)
				return true
	return false


func tick(dt: float) -> void:
	atmosphere.tick(dt)
	tools.tick(dt)
	refresh_chapter(true)

	# Trigger one outdoor Fog Stalker encounter near western teaching zone during Ch.2–Ch.4
	if stalker != null:
		var ch_now: int = Story.evaluate_chapter(store.data)
		var encs: Array = store.data.get("encounters_cleared", [])
		if ch_now >= 2 and not atmosphere.dawn_mode and not encs.has("outdoor_chase") and not stalker.active and game.avatar.position.x < -780.0:
			trigger_outdoor_chase()
		var ev: Dictionary = stalker.tick(
			dt,
			game.avatar.position,
			game.cam,
			tools.flashlight_mode,
			func(p: Vector3): return game.town.level(p)
		)
		if not ev.is_empty():
			var kind: String = String(ev.get("event", ""))
			if kind == "stunned":
				game.inform("强光逼退了雾中黑影！趁现在拉开距离！")
			elif kind == "escaped":
				game.inform("你甩开了雾中追逐者，呼吸逐渐平复。")
			elif kind == "caught":
				var did_scare: bool = bool(ev.get("jumpscare", false))
				atmosphere.adjust_sanity(-18.0 if did_scare else -6.0)
				game.inform("黑影擦身掠过，理智骤降！" if did_scare else "黑影在身旁悄然消散，一阵寒意袭来。")

	_autosave_timer += dt
	if _autosave_timer >= 15.0:
		_autosave_timer = 0.0
		save_progress()
	if overlay.visible:
		overlay.queue_redraw()


func _draw_overlay() -> void:
	var w: float = overlay.size.x
	var h: float = overlay.size.y

	# Screen-edge dread vignette driven by composure/sanity
	var d_a: float = atmosphere.dread_alpha
	if d_a > 0.02:
		var edge := h * 0.16
		var col := Color(0.24, 0.02, 0.04, d_a * 0.42)
		overlay.draw_rect(Rect2(0, 0, w, edge), col)
		overlay.draw_rect(Rect2(0, h - edge, w, edge), col)
		overlay.draw_rect(Rect2(0, edge, edge, h - edge * 2.0), col)
		overlay.draw_rect(Rect2(w - edge, edge, edge, h - edge * 2.0), col)

	tools.draw_overlays(overlay)
	if stalker != null:
		stalker.draw_overlay(overlay)

	if board.visible or tools.camera_open or (ending_ui != null and ending_ui.visible) or (stalker != null and stalker.jumpscare_timer > 0.0):
		return

	# Top-left Midnight status & sanity bar (auto-sized to prevent overlap)
	var sb := StyleBoxFlat.new()
	sb.bg_color = GLASS
	sb.set_corner_radius_all(12)
	var dawn_on: bool = atmosphere.dawn_mode
	sb.border_color = Color(GOLD if dawn_on else CRIMSON, 0.45)
	sb.set_border_width_all(1)
	var gentle: bool = bool(store.data.get("gentle_horror", false))
	var ch_title: String = "05:45 · 雾散黎明" if dawn_on else Story.chapter_title(Story.evaluate_chapter(store.data))
	var mode_tag: String = "已通关" if dawn_on else ("温和模式" if gentle else "完整惊悚")
	var card_w: float = maxf(360.0, CN.get_string_size(ch_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 148.0)
	var card := Rect2(26, 26, card_w, 86)
	overlay.draw_style_box(sb, card)
	overlay.draw_string(CN, Vector2(44, 54), ch_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, PAPER)
	overlay.draw_string(CN, Vector2(card.end.x - 108, 53), mode_tag, HORIZONTAL_ALIGNMENT_RIGHT, 92.0, 14, GOLD if dawn_on else (SPECTRAL if gentle else CRIMSON))

	overlay.draw_string(CN, Vector2(44, 86), "理智", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("b8c5cc"))
	var bar_bg := Rect2(88, 74, card_w - 154.0, 12)
	overlay.draw_rect(bar_bg, Color(0.10, 0.12, 0.16, 0.96))
	var san: float = atmosphere.sanity
	var scol := GOLD if dawn_on else (SPECTRAL if san >= 65.0 else (GOLD if san >= 35.0 else CRIMSON))
	overlay.draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * (san / 100.0), bar_bg.size.y)), scol)
	overlay.draw_string(NUM, Vector2(bar_bg.end.x + 10, 86), "%d%%" % roundi(san), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, scol)

	# Compact dynamic objective pill directly beneath status card
	var obj_txt := "目标：" + Story.current_objective(store.data)
	var ow: float = maxf(card_w, CN.get_string_size(obj_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 32.0)
	var obj_r := Rect2(26, 120, ow, 32)
	sb.border_color = Color(GOLD if dawn_on else SPECTRAL, 0.35)
	overlay.draw_style_box(sb, obj_r)
	overlay.draw_string(CN, Vector2(42, 141), obj_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD if dawn_on else SPECTRAL)

	# Bottom-center investigation tool strip
	var fl_names := ["手电:关", "手电:暖白", "手电:UV"]
	var strip_w := 552.0
	var strip := Rect2(w * 0.5 - strip_w * 0.5, h - 54.0, strip_w, 38.0)
	sb.border_color = Color(PAPER, 0.2)
	overlay.draw_style_box(sb, strip)
	var items: Array = [
		["1/F " + fl_names[tools.flashlight_mode], VIOLET if tools.flashlight_mode == 2 else (GOLD if tools.flashlight_mode == 1 else Color("8f9da6"))],
		["2/R 收音机", SPECTRAL if tools.radio_open else PAPER],
		["3/V 幽影相机", SPECTRAL if tools.camera_open else PAPER],
		["Tab 线索(%d/%d)" % [(store.data.get("clues", []) as Array).size(), Codex.CLUES.size()], GOLD],
	]
	for i in items.size():
		var pair: Array = items[i]
		overlay.draw_string(CN, Vector2(strip.position.x + 14.0 + i * 134.0, strip.position.y + 25.0), String(pair[0]), HORIZONTAL_ALIGNMENT_CENTER, 126.0, 15, pair[1])

	# Contextual doorway or UV clue prompt
	if game.doorway != "":
		var d_txt: String = "R 收起收音机后按 E 互动" if tools.radio_open else "E  进入" + String(game.doorway)
		var dw: float = maxf(310.0, CN.get_string_size(d_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 48.0)
		var dr := Rect2(w * 0.5 - dw * 0.5, h - 142.0, dw, 48.0)
		sb.border_color = GOLD if tools.radio_open else CRIMSON
		overlay.draw_style_box(sb, dr)
		overlay.draw_string(CN, Vector2(dr.position.x, dr.position.y + 31.0), d_txt, HORIZONTAL_ALIGNMENT_CENTER, dr.size.x, 20, GOLD)
	else:
		var uv_id: String = tools.nearby_uv_clue()
		if uv_id != "":
			var u_txt: String = "R 收起收音机后按 E 互动" if tools.radio_open else "E  查验紫外痕迹"
			var uw: float = maxf(250.0, CN.get_string_size(u_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 48.0)
			var pr := Rect2(w * 0.5 - uw * 0.5, h - 142.0, uw, 48.0)
			sb.border_color = GOLD if tools.radio_open else VIOLET
			overlay.draw_style_box(sb, pr)
			overlay.draw_string(CN, Vector2(pr.position.x, pr.position.y + 31.0), u_txt, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 20, GOLD if tools.radio_open else VIOLET)


func _build_door_beacons() -> void:
	for c in _beacons_root.get_children():
		c.queue_free()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.92, 0.28, 0.28, 0.72)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for title in Doors.MIDNIGHT_SITES:
		var site: Array = Doors.MIDNIGHT_SITES[title]
		var pos := Vector3(float(site[2]), 0.0, -float(site[3]))
		pos.y = game.town.level(pos)
		var g := Node3D.new()
		g.position = pos
		_beacons_root.add_child(g)

		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.85
		tm.outer_radius = 1.02
		ring.mesh = tm
		ring.material_override = mat
		ring.position.y = 0.06
		ring.scale = Vector3(1.0, 0.12, 1.0)
		g.add_child(ring)

		var pillar := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.06
		cm.bottom_radius = 0.18
		cm.height = 2.6
		pillar.mesh = cm
		var p_mat := StandardMaterial3D.new()
		p_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		p_mat.albedo_color = Color(0.95, 0.30, 0.30, 0.22)
		pillar.material_override = p_mat
		pillar.position.y = 1.3
		g.add_child(pillar)

		var lbl := Label3D.new()
		lbl.font = CN
		lbl.font_size = 38
		lbl.pixel_size = 0.0042
		lbl.outline_size = 8
		lbl.modulate = Color("ff8888")
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position.y = 2.15
		lbl.text = String(title) + "\n[E 进入]"
		lbl.visibility_range_end = 42.0
		g.add_child(lbl)
