extends RefCounted
## Cinematic 8-landmark campus auto-tour with letterbox framing, captions,
## season preview (roam mode), and seamless Photo Mode handoff.

const CN := preload("res://ui/han.ttf")
const NUM := preload("res://ui/barlowcondensed.ttf")
const SCRIPT := preload("res://ui/yellowtail.ttf")
const PAPER := Color("fffaf0")
const GOLD := Color("ffcc73")
const MINT := Color("71e5cf")
const INK := Color("071115")

const STOPS := [
	{
		"title": "西北门 · 校名石",
		"en": "Northwest Gate",
		"caption": "晨光落在校门石刻之上，新的学期从这里出发。",
		"start_eye": Vector3(26.0, 16.0, 6.5),
		"end_eye": Vector3(12.0, 38.0, 4.8),
		"start_aim": Vector3(0.0, 34.0, 2.2),
		"end_aim": Vector3(0.0, 36.0, 2.0),
		"duration": 9.0,
		"fov": 48.0,
	},
	{
		"title": "鼎新楼 · 旗台与中轴",
		"en": "Dingxin Hall",
		"caption": "红旗迎风舒展，鼎新广场是中心校区最开阔的目光交汇处。",
		"start_eye": Vector3(24.0, 82.0, 11.0),
		"end_eye": Vector3(-16.0, 112.0, 18.0),
		"start_aim": Vector3(0.0, 186.0, 18.0),
		"end_aim": Vector3(0.0, 190.0, 20.0),
		"duration": 10.0,
		"fov": 50.0,
	},
	{
		"title": "北清湖 · 清湖桥与天鹅湾",
		"en": "North Qing Lake",
		"caption": "一池清波映着垂柳与拱桥，天鹅沿着芦苇岸缓缓游弋。",
		"start_eye": Vector3(74.0, 628.0, 9.0),
		"end_eye": Vector3(114.0, 616.0, 8.5),
		"start_aim": Vector3(98.0, 598.0, 1.2),
		"end_aim": Vector3(68.0, 640.0, 1.6),
		"duration": 11.0,
		"fov": 47.0,
	},
	{
		"title": "敬信楼与宋治平体育馆",
		"en": "Jingxin Hall",
		"caption": "下课铃响时，红砖阶梯与林荫道便盛满青春的脚步。",
		"start_eye": Vector3(86.0, 792.0, 14.0),
		"end_eye": Vector3(148.0, 766.0, 18.0),
		"start_aim": Vector3(122.0, 826.0, 6.0),
		"end_aim": Vector3(142.0, 790.0, 7.0),
		"duration": 9.5,
		"fov": 48.0,
	},
	{
		"title": "中心运动场",
		"en": "Athletics Field",
		"caption": "跑道环绕着晚风里的草坪，见证每一声呐喊与奔跑。",
		"start_eye": Vector3(-242.0, 690.0, 22.0),
		"end_eye": Vector3(-296.0, 756.0, 18.0),
		"start_aim": Vector3(-325.0, 717.0, 1.5),
		"end_aim": Vector3(-325.0, 705.0, 2.0),
		"duration": 9.5,
		"fov": 52.0,
	},
	{
		"title": "中心图书馆与五月花广场",
		"en": "Mayflower Plaza",
		"caption": "圆环花坛与图书馆长阶，是无数次并肩走过的校园坐标。",
		"start_eye": Vector3(-996.0, 1018.0, 20.0),
		"end_eye": Vector3(-1056.0, 1076.0, 16.0),
		"start_aim": Vector3(-940.0, 1068.0, 9.0),
		"end_aim": Vector3(-1068.0, 1024.0, 3.0),
		"duration": 10.5,
		"fov": 50.0,
	},
	{
		"title": "唐敖庆楼与晏湖荷塘",
		"en": "Yan Lake & Tang Hall",
		"caption": "夏日的荷叶铺满晏湖，玻璃幕墙将整片晴空收入怀中。",
		"start_eye": Vector3(-1292.0, 1044.0, 14.0),
		"end_eye": Vector3(-1348.0, 1106.0, 11.0),
		"start_aim": Vector3(-1168.0, 895.0, 14.0),
		"end_aim": Vector3(-1325.0, 1085.0, 1.2),
		"duration": 10.5,
		"fov": 49.0,
	},
	{
		"title": "东门 · 吉林大学",
		"en": "East Gate",
		"caption": "斜阳把校名石染成温暖的金色，愿此去山海皆有回音。",
		"start_eye": Vector3(-1402.0, 1254.0, 7.5),
		"end_eye": Vector3(-1362.0, 1244.0, 9.0),
		"start_aim": Vector3(-1379.0, 1228.0, 2.2),
		"end_aim": Vector3(-1379.0, 1224.0, 2.5),
		"duration": 9.5,
		"fov": 46.0,
	},
]

var game
var manager
var active := false
var paused := false
var stop_idx := 0
var progress := 0.0
var fade_alpha := 0.0
var _saved_cam := Transform3D.IDENTITY
var _saved_fov := 54.0
var _saved_hud := true
var _saved_hero := true
var _saved_mouse := Input.MOUSE_MODE_VISIBLE


func _to_world(atlas_agl: Vector3) -> Vector3:
	var base := Vector3(atlas_agl.x, 0.0, -atlas_agl.y)
	var floor_y: float = maxf(game.town.level(base), game.clearance.floor_y(game, base))
	base.y = minf(game.flight.CEILING - 2.0, floor_y + atlas_agl.z)
	return base


func _to_aim(atlas_agl: Vector3) -> Vector3:
	var base := Vector3(atlas_agl.x, 0.0, -atlas_agl.y)
	base.y = game.town.level(base) + atlas_agl.z
	return base


func start(index := 0) -> void:
	if active:
		jump(index)
		return
	if game.flight.active:
		game.flight.hover()
	_saved_cam = game.cam.transform
	_saved_fov = game.cam.fov
	_saved_hud = game.hud.visible
	_saved_hero = game.hero.visible
	_saved_mouse = Input.mouse_mode
	game.hud.hide()
	game.hero.hide()
	game.request = false
	active = true
	paused = false
	stop_idx = posmod(index, STOPS.size())
	progress = 0.0
	fade_alpha = 0.85
	if manager and manager.store:
		manager.store.mark_tour(stop_idx)
	_apply_pose()


func stop() -> void:
	if not active:
		return
	active = false
	paused = false
	fade_alpha = 0.0
	game.cam.transform = _saved_cam
	game.cam.fov = _saved_fov
	game.hud.visible = _saved_hud
	game.hero.visible = _saved_hero
	game.cam.reset_physics_interpolation()
	game.trees.update_view(game.cam.position)
	game.town.meadow.follow(game.cam.position)
	game.extras.update_local(0.016, game.avatar.position, game.town)
	if not game.headless_test and game.get_window().has_focus():
		Input.mouse_mode = _saved_mouse


func handoff_to_photo() -> void:
	if not active:
		return
	var tour_transform: Transform3D = game.cam.transform
	var tour_fov: float = game.cam.fov
	var saved_cam: Transform3D = _saved_cam
	var saved_fov: float = _saved_fov
	var saved_hud: bool = _saved_hud
	var saved_hero: bool = _saved_hero
	var saved_mouse: int = _saved_mouse
	active = false
	paused = false
	fade_alpha = 0.0
	game.cam.transform = tour_transform
	game.cam.fov = tour_fov
	game.hud.visible = saved_hud
	game.hero.visible = saved_hero
	game.photo.enter()
	if game.photo.active:
		game.photo.saved["pose"] = saved_cam
		game.photo.saved["angle"] = saved_fov
		game.photo.saved["hud"] = saved_hud
		game.photo.saved["hero"] = saved_hero
		game.photo.saved["mouse"] = saved_mouse


func jump(index: int) -> void:
	stop_idx = posmod(index, STOPS.size())
	progress = 0.0
	fade_alpha = 0.72
	if manager and manager.store:
		manager.store.mark_tour(stop_idx)
	_apply_pose()


func _apply_pose() -> void:
	var s: Dictionary = STOPS[stop_idx]
	var dur: float = float(s["duration"])
	var t: float = clampf(progress / maxf(dur, 0.1), 0.0, 1.0)
	var u: float = t * t * (3.0 - 2.0 * t)
	var eye: Vector3 = _to_world(s["start_eye"]).lerp(_to_world(s["end_eye"]), u)
	var aim: Vector3 = _to_aim(s["start_aim"]).lerp(_to_aim(s["end_aim"]), u)
	game.cam.position = eye
	game.cam.look_at(aim, Vector3.UP)
	game.cam.fov = float(s["fov"])
	game.cam.reset_physics_interpolation()
	game.trees.update_view(eye)
	game.town.meadow.follow(eye)


func tick(dt: float) -> void:
	if not active:
		return
	if not paused:
		progress += dt
		var dur: float = float(STOPS[stop_idx]["duration"])
		if progress >= dur:
			jump(stop_idx + 1)
			return
	var dur_cur: float = float(STOPS[stop_idx]["duration"])
	var edge_fade: float = 0.0
	if progress < 0.75:
		edge_fade = 1.0 - progress / 0.75
	elif progress > dur_cur - 0.75:
		edge_fade = (progress - (dur_cur - 0.75)) / 0.75
	fade_alpha = maxf(edge_fade * 0.65, move_toward(fade_alpha, 0.0, dt * 1.4))
	_apply_pose()
	game.extras.update_local(dt, game.cam.position, game.town)


func handle_input(e: InputEvent) -> bool:
	if not active:
		return false
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if k == KEY_ESCAPE or k == KEY_T:
			stop()
			return true
		if k == KEY_SPACE:
			paused = not paused
			return true
		if k == KEY_LEFT or k == KEY_A:
			jump(stop_idx - 1)
			return true
		if k == KEY_RIGHT or k == KEY_D:
			jump(stop_idx + 1)
			return true
		if k == KEY_P:
			handoff_to_photo()
			return true
		if not game.session and k >= KEY_1 and k <= KEY_4:
			var season_idx: int = int(k - KEY_1)
			game.climate.season = season_idx
			if game.climate.weather == 2 and season_idx != 3:
				game.climate.weather = 0
			game.climate.apply(0.0, true)
			return true
	return false


func draw_hud(canvas: Control) -> void:
	if not active:
		return
	var w: float = canvas.size.x
	var h: float = canvas.size.y
	if fade_alpha > 0.01:
		canvas.draw_rect(Rect2(0.0, 0.0, w, h), Color(INK, fade_alpha * 0.72))

	# Cinema letterbox bars.
	var bar_h: float = clampf(h * 0.088, 52.0, 96.0)
	canvas.draw_rect(Rect2(0.0, 0.0, w, bar_h), Color(INK, 0.94))
	canvas.draw_rect(Rect2(0.0, h - bar_h, w, bar_h), Color(INK, 0.94))

	var s: Dictionary = STOPS[stop_idx]
	var dur: float = float(s["duration"])
	var ratio: float = clampf(progress / maxf(dur, 0.1), 0.0, 1.0)
	canvas.draw_rect(Rect2(0.0, h - bar_h, w * ratio, 3.0), GOLD)

	# Top bar: mode badge & stop counter.
	canvas.draw_string(CN, Vector2(44.0, bar_h * 0.62), "校园电影巡礼", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, GOLD)
	if paused:
		canvas.draw_string(CN, Vector2(194.0, bar_h * 0.62), "·  已暂停", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, MINT)
	canvas.draw_string(NUM, Vector2(w - 130.0, bar_h * 0.63), "%02d / %02d" % [stop_idx + 1, STOPS.size()], HORIZONTAL_ALIGNMENT_RIGHT, 86.0, 24, PAPER)

	# Bottom-left landmark title & caption.
	var text_y: float = h - bar_h - 68.0
	canvas.draw_string_outline(CN, Vector2(46.0, text_y), String(s["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 4, Color(0, 0, 0, 0.75))
	canvas.draw_string(CN, Vector2(46.0, text_y), String(s["title"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 34, PAPER)
	canvas.draw_string(SCRIPT, Vector2(48.0, text_y - 40.0), String(s["en"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(GOLD, 0.92))
	canvas.draw_string_outline(CN, Vector2(46.0, text_y + 34.0), String(s["caption"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 3, Color(0, 0, 0, 0.75))
	canvas.draw_string(CN, Vector2(46.0, text_y + 34.0), String(s["caption"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color("eef4f2"))

	# Bottom-right control hints inside letterbox bar.
	var hints := "← → 切换   ·   空格 暂停   ·   P 拍照   ·   "
	if not game.session:
		hints += "1–4 四季   ·   "
	hints += "T / Esc 退出"
	canvas.draw_string(CN, Vector2(w - 620.0, h - bar_h * 0.36), hints, HORIZONTAL_ALIGNMENT_RIGHT, 576.0, 17, Color("cad7d5"))
