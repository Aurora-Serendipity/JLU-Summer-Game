extends Node3D
## 23:47 autumn-fog atmosphere controller & sanity/composure dread loop.

const Codex := preload("res://midnight/codex.gd")

var game
var manager
var dawn_mode := false
var sanity := 100.0
var dread_alpha := 0.0
var _hb_timer := 0.0
var _hb_player: AudioStreamPlayer


func setup(g, mgr) -> void:
	game = g
	manager = mgr
	sanity = float(manager.store.data.get("sanity", 100.0))
	dawn_mode = bool(manager.store.data.get("dawn_broken", false))

	if DisplayServer.get_name() != "headless":
		_hb_player = AudioStreamPlayer.new()
		_hb_player.stream = preload("res://sound/heartbeat_low.ogg")
		_hb_player.volume_db = -14.0
		add_child(_hb_player)

	if dawn_mode:
		set_dawn_mode(true)
	else:
		# Lock climate to autumn midnight (23:47 = 23 + 47/60).
		game.climate.season = 2
		game.climate.hour = 23.7833
		game.climate.weather = 0
		game.climate.rate = 0.0
		game.climate.auto_season = false
		game.climate.apply(0.0, true)


func set_dawn_mode(enabled: bool) -> void:
	dawn_mode = enabled
	if enabled:
		sanity = 100.0
		dread_alpha = 0.0
		if _hb_player:
			_hb_player.stop()
		game.climate.season = 2
		game.climate.hour = 5.75
		game.climate.weather = 0
		game.climate.rate = 0.0
		game.climate.auto_season = false
	else:
		game.climate.season = 2
		game.climate.hour = 23.7833
		game.climate.weather = 0
		game.climate.rate = 0.0
		game.climate.auto_season = false
	game.climate.apply(0.0, true)


func apply_atmosphere(env: Environment, sun: DirectionalLight3D) -> void:
	if dawn_mode:
		env.fog_enabled = true
		env.fog_density = 0.0024
		env.fog_light_color = Color("ffd8b0")
		env.fog_light_energy = 0.45
		env.fog_sky_affect = 0.16
		env.fog_sun_scatter = 0.18

		env.ambient_light_color = Color("ffe6c9")
		env.ambient_light_energy = 0.42
		env.background_energy_multiplier = 0.88
		env.tonemap_exposure = 1.0
		env.adjustment_contrast = 1.03
		env.adjustment_saturation = 1.02
		env.glow_intensity = 0.34
		env.glow_hdr_threshold = 1.08

		env.volumetric_fog_enabled = false

		sun.light_color = Color("ffc27a")
		sun.light_energy = 1.95
		sun.shadow_enabled = true
		return

	# Deep moody autumn-fog midnight that keeps flashlight beams legible & dramatic.
	env.fog_enabled = true
	env.fog_density = 0.0115
	env.fog_light_color = Color("18283e")
	env.fog_light_energy = 0.26
	env.fog_sky_affect = 0.48
	env.fog_sun_scatter = 0.0

	env.ambient_light_color = Color("6b84b3")
	env.ambient_light_energy = 0.19
	env.background_energy_multiplier = 0.36
	env.tonemap_exposure = 0.88
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = lerpf(0.68, 0.94, sanity / 100.0)
	env.glow_intensity = 0.54
	env.glow_hdr_threshold = 0.92

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color("243652")
	env.volumetric_fog_ambient_inject = 0.18
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_sky_affect = 0.35

	sun.light_color = Color("7b9cd6")
	sun.light_energy = 0.14
	sun.shadow_enabled = false
	sun.light_volumetric_fog_energy = 0.45


func adjust_sanity(delta: float) -> void:
	var gentle: bool = bool(manager.store.data.get("gentle_horror", false))
	var floor_val: float = 25.0 if gentle else 5.0
	sanity = clampf(sanity + delta, floor_val, 100.0)
	manager.store.set_sanity(sanity)


func tick(dt: float) -> void:
	if dawn_mode:
		sanity = 100.0
		dread_alpha = 0.0
		return
	var gentle: bool = bool(manager.store.data.get("gentle_horror", false))
	var fl_mode: int = manager.tools.flashlight_mode if manager.tools else 1
	var near_anomaly := false
	var p: Vector3 = game.avatar.position
	var captured: Array = manager.store.data.get("anomalies_captured", [])
	for spec in Codex.SPECTRAL_MARKS:
		if captured.has(String(spec["id"])):
			continue
		var a2: Vector2 = spec["at"]
		if Vector2(p.x, -p.z).distance_to(a2) < 12.0:
			near_anomaly = true
			break

	var drain := 0.0
	if fl_mode == 0:
		drain += 0.5 if gentle else 1.2
	if near_anomaly:
		drain += 0.4 if gentle else 1.1
	if drain > 0.0:
		adjust_sanity(-drain * dt)
	else:
		adjust_sanity(1.6 * dt)

	var target_dread: float = clampf((70.0 - sanity) / 60.0, 0.0, 1.0)
	if gentle:
		target_dread *= 0.55
	dread_alpha = lerpf(dread_alpha, target_dread, 1.0 - exp(-dt * 2.5))

	if sanity < 65.0 and _hb_player and DisplayServer.get_name() != "headless":
		_hb_timer -= dt
		if _hb_timer <= 0.0:
			var norm: float = clampf((65.0 - sanity) / 60.0, 0.0, 1.0)
			_hb_timer = lerpf(1.4, 0.65, norm)
			_hb_player.volume_db = lerpf(-22.0, -9.0 if not gentle else -15.0, norm)
			_hb_player.play()
