extends Node
## Coordinator for Phase 1 outdoor activities: racing, cinematic tour,
## swan feeding, pier fishing, and the Activities Hub UI.

const Store := preload("res://activities/store.gd")
const Bindings := preload("res://ui/bindings.gd")
const Races := preload("res://activities/races.gd")
const Tour := preload("res://activities/tour.gd")
const Lake := preload("res://activities/lake_life.gd")
const Hub := preload("res://activities/hub.gd")

const SFX_FILES := {
	"gate_pass": preload("res://sound/gate_pass.ogg"),
	"race_finish": preload("res://sound/race_finish.ogg"),
	"splash": preload("res://sound/splash.ogg"),
	"reel_tick": preload("res://sound/reel_tick.ogg"),
}

var game
var store = Store.new()
var races = Races.new()
var tour = Tour.new()
var lake_life = Lake.new()
var hub = Hub.new()
var overlay := Control.new()
var _sfx: Dictionary = {}


func setup(g, canvas_layer: CanvasLayer) -> void:
	game = g
	store.setup()

	races.game = g
	races.manager = self
	g.add_child(races)

	tour.game = g
	tour.manager = self

	lake_life.game = g
	lake_life.manager = self
	g.add_child(lake_life)
	lake_life.setup_world()

	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	canvas_layer.add_child(overlay)

	hub.game = g
	hub.manager = self
	canvas_layer.add_child(hub)

	for sfx_name in SFX_FILES:
		var player := AudioStreamPlayer.new()
		player.stream = SFX_FILES[sfx_name]
		player.volume_db = -12.0
		add_child(player)
		_sfx[sfx_name] = player


func play_sfx(sfx_name: String, pitch := 1.0, vol_db := -12.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _sfx.has(sfx_name):
		return
	var player: AudioStreamPlayer = _sfx[sfx_name]
	player.pitch_scale = pitch
	player.volume_db = vol_db
	player.play()


func blocks_movement() -> bool:
	return hub.visible or tour.active or lake_life.fishing_active()


func handles_escape() -> bool:
	return hub.visible or tour.active or lake_life.fishing_active()


func try_feed_swan() -> bool:
	if blocks_movement():
		return false
	return lake_life.feed_swan()


func try_interact() -> bool:
	if blocks_movement():
		return false
	var idx: int = lake_life.nearby_spot()
	if idx >= 0:
		return lake_life.start_fishing(idx)
	return false


func _is_core_bound(k: Key) -> bool:
	for action in Bindings.ACTIONS:
		if Bindings.code(action) == k:
			return true
	return false


func handle_input(e: InputEvent) -> bool:
	if game.waiting_for_intro or game.atlas.visible or game.photo.active or game.folio.visible:
		return false
	if game.session and game.session.phone_open():
		return false

	if hub.visible:
		return hub.handle_input(e)
	if tour.active:
		return tour.handle_input(e)
	if lake_life.fishing_active():
		return lake_life.handle_input(e)
	if races.is_active() and races.handle_input(e):
		return true

	if e is InputEventKey and e.pressed and not e.echo:
		if e.ctrl_pressed or e.alt_pressed or e.meta_pressed:
			return false
		var k: Key = e.physical_keycode if e.physical_keycode else e.keycode
		if game.session and game.session.weapons and (game.session.weapons.wheel or game.session.weapons.scoped()):
			return false
		if k == KEY_K and not _is_core_bound(k):
			hub.open()
			return true
		if k == KEY_T and not _is_core_bound(k):
			tour.start(0)
			return true
	return false


func tick(dt: float) -> void:
	races.tick(dt)
	tour.tick(dt)
	lake_life.tick(dt)
	if overlay.visible:
		overlay.queue_redraw()


func _draw_overlay() -> void:
	if tour.active:
		tour.draw_hud(overlay)
		return
	races.draw_hud(overlay)
	lake_life.draw_hud(overlay)
