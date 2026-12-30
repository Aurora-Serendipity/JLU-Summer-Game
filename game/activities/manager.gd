extends Node
## Coordinator for Phase 1 outdoor activities: racing, cinematic tour,
## swan feeding, pier fishing, and the Activities Hub UI.

const Store := preload("res://activities/store.gd")
const Bindings := preload("res://ui/bindings.gd")
const Races := preload("res://activities/races.gd")
const Tour := preload("res://activities/tour.gd")
const Lake := preload("res://activities/lake_life.gd")
const Court := preload("res://activities/court_game.gd")
const Air := preload("res://activities/air_sports.gd")
const Pets := preload("res://activities/pets.gd")
const Vehicles := preload("res://activities/vehicles.gd")
const Hub := preload("res://activities/hub.gd")

const SFX_FILES := {
	"gate_pass": preload("res://sound/gate_pass.ogg"),
	"race_finish": preload("res://sound/race_finish.ogg"),
	"splash": preload("res://sound/splash.ogg"),
	"reel_tick": preload("res://sound/reel_tick.ogg"),
	"swish": preload("res://sound/swish.ogg"),
	"rim_clank": preload("res://sound/rim_clank.ogg"),
	"whoosh": preload("res://sound/whoosh.ogg"),
	"page_turn": preload("res://sound/page_turn.ogg"),
	"meal_bell": preload("res://sound/meal_bell.ogg"),
	"cat_meow": preload("res://sound/cat_meow.ogg"),
	"dog_bark": preload("res://sound/dog_bark.ogg"),
	"oar_splash": preload("res://sound/oar_splash.ogg"),
	"ice_skate": preload("res://sound/ice_skate.ogg"),
	"scooter_hum": preload("res://sound/scooter_hum.ogg"),
}

var game
var store = Store.new()
var races = Races.new()
var tour = Tour.new()
var lake_life = Lake.new()
var court_game = Court.new()
var air_sports = Air.new()
var pets = Pets.new()
var vehicles = Vehicles.new()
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

	court_game.game = g
	court_game.manager = self
	g.add_child(court_game)
	court_game.setup_world()

	air_sports.game = g
	air_sports.manager = self
	g.add_child(air_sports)
	air_sports.setup_world()

	pets.game = g
	pets.manager = self
	g.add_child(pets)
	pets.setup_world()

	vehicles.game = g
	vehicles.manager = self
	g.add_child(vehicles)
	vehicles.setup_world()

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


func speed_multiplier() -> float:
	return store.speed_multiplier()


func blocks_movement() -> bool:
	return hub.visible or tour.active or lake_life.fishing_active() or court_game.active or air_sports.blocks_movement() or vehicles.is_active()


func handles_escape() -> bool:
	return hub.visible or tour.active or lake_life.fishing_active() or court_game.active or air_sports.handles_escape() or vehicles.is_active()


func try_feed_swan() -> bool:
	if blocks_movement():
		return false
	if lake_life.feed_swan():
		return true
	return pets.pet_nearby(true)


func try_interact() -> bool:
	if blocks_movement():
		return false
	var idx: int = lake_life.nearby_spot()
	if idx >= 0:
		return lake_life.start_fishing(idx)
	var court_idx: int = court_game.nearby_spot()
	if court_idx >= 0:
		return court_game.start_game(court_idx)
	var pad_idx: int = air_sports.nearby_pad()
	if pad_idx >= 0:
		return air_sports.start_glider(pad_idx)
	var dock_idx: int = vehicles.nearby_dock()
	if dock_idx >= 0:
		return vehicles.start_dock_activity(dock_idx)
	var pet_kind: String = pets.nearby_pet()
	if pet_kind != "":
		return pets.interact_pet(pet_kind, false)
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
	if court_game.active:
		return court_game.handle_input(e)
	if air_sports.blocks_movement() and air_sports.handle_input(e):
		return true
	if vehicles.is_active() and vehicles.handle_input(e):
		return true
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
		if air_sports.paper_active and air_sports.handle_input(e):
			return true
		if k == KEY_G and not _is_core_bound(k) and game.mode == "walk" and not game.flight.active:
			air_sports.throw_paper_plane()
			return true
		if k == KEY_Z and not _is_core_bound(k) and game.mode == "walk":
			air_sports.start_glider(0)
			return true
		if k == KEY_X and not _is_core_bound(k) and game.mode == "walk" and not game.flight.active:
			return vehicles.toggle_scooter()
	return false


func tick(dt: float) -> void:
	races.tick(dt)
	tour.tick(dt)
	lake_life.tick(dt)
	court_game.tick(dt)
	air_sports.tick(dt)
	vehicles.tick(dt)
	pets.tick(dt)
	if overlay.visible:
		overlay.queue_redraw()


func _draw_overlay() -> void:
	if tour.active:
		tour.draw_hud(overlay)
		return
	if court_game.active:
		court_game.draw_hud(overlay)
		return
	if air_sports.glider_active:
		air_sports.draw_hud(overlay)
		return
	if vehicles.is_active():
		vehicles.draw_hud(overlay)
		return
	races.draw_hud(overlay)
	lake_life.draw_hud(overlay)
	air_sports.draw_hud(overlay)
