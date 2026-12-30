extends Node3D
const Solar=preload("res://world/solar.gd")
var env:=Environment.new()
var sky:=ProceduralSkyMaterial.new()
var sun:=DirectionalLight3D.new()
var visit:Dictionary
var rotation_to_world:float
var last_season:=-1
var garden=preload("res://interiors/garden.gd").new()
var weather_fx:MultiMeshInstance3D
var rain:AudioStreamPlayer
var lamps:Array[SpotLight3D]=[]
var _horror_mode:=false
var _flicker_seed:=0.
var _emergency_lights:Array[OmniLight3D]=[]
var _base_energies:Array[float]=[]
var _override_red:=false

func setup(site:Array,bounds:AABB,state:Dictionary):
	visit=state
	rotation_to_world=deg_to_rad(site[5])
	var world:=WorldEnvironment.new()
	env.background_mode=Environment.BG_SKY
	env.sky=Sky.new()
	env.sky.sky_material=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution=.08
	env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode=Environment.TONE_MAPPER_ACES
	env.tonemap_white=5.6
	env.ssao_enabled=true
	env.ssao_radius=1.05
	env.ssao_intensity=3.6
	env.ssao_power=1.65
	env.ssao_detail=.76
	env.ssil_enabled=true
	env.ssil_radius=2.
	env.ssil_intensity=.44
	env.ssr_enabled=true
	env.ssr_max_steps=72
	env.glow_enabled=true
	env.glow_intensity=.28
	env.glow_hdr_threshold=1.3
	world.environment=env
	add_child(world)
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=50.
	sun.shadow_bias=.023
	sun.shadow_normal_bias=.53
	sun.directional_shadow_blend_splits=true
	add_child(sun)
	var nx:=maxi(1,roundi(bounds.size.x/5.9))
	var nz:=maxi(1,roundi(bounds.size.z/5.9))
	for x in nx:
		for z in nz:
			var lamp:=SpotLight3D.new()
			lamp.position=bounds.position+bounds.size*Vector3((x+.5)/nx,1.,(z+.5)/nz)
			lamp.position.y-=.89
			lamp.rotation.x=-PI*.5
			lamp.light_color=Color("fff0dd")
			lamp.light_energy=.8 if site[0]=="dingxin" and lamp.position.x<7. else 1.65
			lamp.light_specular=.32
			lamp.spot_attenuation=.86
			lamp.spot_range=8.3
			lamp.spot_angle=73.
			lamp.spot_angle_attenuation=.45
			lamp.shadow_enabled=(x+z)%2==0
			lamp.shadow_blur=2.7
			add_child(lamp)
			lamps.append(lamp)
	_horror_mode=bool(visit.get("midnight",false))
	if _horror_mode:
		_setup_horror_lights(site,bounds)
	if site[0]=="law":
		# Bounce from the long strip under the timber wall units.
		for z in [-7.8,-4.4,-1.,1.3,5.,8.]:
			var wash:=OmniLight3D.new()
			wash.position=Vector3(2.97,2.15,z)
			wash.light_color=Color("ffbc6a")
			wash.light_energy=.64
			wash.omni_range=2.45
			wash.light_specular=.17
			add_child(wash)
	add_child(garden)
	garden.setup(site,bounds)
	if (visit.weather or visit.get("forecast",false)) and site[0]!="yifu" and DisplayServer.get_name()!="headless":
		weather_fx=preload("res://world/precipitation.gd").new()
		weather_fx.position=bounds.get_center()
		weather_fx.extra_cull_margin=bounds.size.length()
		add_child(weather_fx)
		var cover:=bounds.grow(.3)
		weather_fx.material_override.set_shader_parameter("shelter",
			Vector4(cover.position.x,cover.position.z,cover.end.x,cover.end.z))
		weather_fx.material_override.set_shader_parameter("ground_y",-float(site[6]))
		if visit.weather==1 or visit.get("forecast",false):
			rain=AudioStreamPlayer.new()
			rain.stream=preload("res://sound/rain.ogg")
			rain.volume_db=-34.
			add_child(rain)
	set_time(visit.hour)

func set_time(hour:float):
	var weights:=Vector4.ZERO
	weights[visit.season]=1.
	var direction:=Solar.direction(hour,weights).rotated(Vector3.UP,-rotation_to_world)
	var day:=smoothstep(-.16,.11,direction.y)
	if weather_fx:weather_fx.visible=visit.weather!=0
	if rain and rain.playing!=(visit.weather==1):
		if visit.weather==1:rain.play()
		else:rain.stop()
	garden.daylight(day)
	var cloud:=float(visit.weather!=0)
	var beam:=smoothstep(-.02,.2,direction.y)*(1.-.9*cloud)
	var warm:=(1.-smoothstep(.03,.47,direction.y))*day*(1.-cloud)
	RenderingServer.global_shader_parameter_set("campus_sun",Vector4(direction.x,direction.y,direction.z,beam))
	RenderingServer.global_shader_parameter_set("campus_season",weights)
	RenderingServer.global_shader_parameter_set("campus_air",Vector4(float(visit.weather==1),float(visit.weather==2),1.-day,.28))
	sun.look_at(-direction,Vector3.UP)
	sun.light_color=Color("fff1de").lerp(Color("ffb16a"),warm)
	sun.light_energy=2.45*beam
	sun.shadow_enabled=beam>.03
	env.ambient_light_color=Color("ffdfbd").lerp(Color("fffaf5"),day)
	env.ambient_light_energy=lerpf(.28,.39,day)
	env.tonemap_exposure=.91*pow(2.,visit.ev)
	sky.sky_top_color=Color("0b1426").lerp(Color("6aabde").lerp(Color("9dadbe"),cloud),day)
	var horizon:=Color("eaf5ff").lerp(Color("ffcf93"),warm).lerp(Color("b7c4d2"),cloud)
	sky.sky_horizon_color=Color("344057").lerp(horizon,day)
	sky.ground_horizon_color=sky.sky_horizon_color
	sky.sky_energy_multiplier=1.+day*.42
	if last_season!=visit.season:
		last_season=visit.season
		garden.season_changed(last_season)
	if _horror_mode:
		_apply_horror_env()

func _setup_horror_lights(site:Array,bounds:AABB):
	for lamp in lamps:
		lamp.light_color=Color("9eb8d6")
		lamp.light_energy=.68 if site[0]=="loop_hall" else .58
		lamp.spot_range=11.0
	var id:String=site[0]
	var specs:Array=[]
	if id=="radio_studio":
		specs=[
			[Vector3(0.,2.55,-2.75),Color("ff4444"),1.55,6.2],
			[Vector3(0.,1.55,-0.25),Color("ffba6b"),1.25,5.0],
			[Vector3(0.,2.25,5.2),Color("ff5544"),0.65,4.2],
		]
	elif id=="archive_b1":
		specs=[
			[Vector3(0.,2.55,-8.1),Color("ff4242"),1.45,7.2],
			[Vector3(-3.8,1.95,6.2),Color("62eb96"),0.85,4.6],
			[Vector3(0.,2.25,7.8),Color("ff4a4a"),0.65,4.2],
		]
	elif id=="loop_hall":
		specs=[
			[Vector3(0.,2.7,-15.6),Color("ff3d3d"),1.55,8.0],
			[Vector3(0.,2.7,15.6),Color("4ee09e"),0.95,6.0],
		]
	elif id=="lab_b1":
		specs=[
			[Vector3(0.,2.9,-4.2),Color("ff3b3b"),1.55,7.6],
			[Vector3(-2.4,1.35,0.2),Color("52f59a"),0.85,4.8],
			[Vector3(2.4,1.35,0.2),Color("52f59a"),0.85,4.8],
		]
	for sp in specs:
		var omni:=OmniLight3D.new()
		omni.position=sp[0]
		omni.light_color=sp[1]
		omni.light_energy=sp[2]
		omni.omni_range=sp[3]
		omni.light_specular=.22
		add_child(omni)
		_emergency_lights.append(omni)
		_base_energies.append(float(sp[2]))

func _apply_horror_env():
	sun.light_energy=0.
	sun.shadow_enabled=false
	env.ambient_light_color=Color("425474")
	env.ambient_light_energy=.22
	env.tonemap_exposure=.92
	env.fog_enabled=true
	env.fog_density=.018
	env.fog_light_color=Color("1c080c") if _override_red else Color("111b2a")
	env.fog_light_energy=.24
	env.glow_intensity=.58
	env.glow_hdr_threshold=.95
	sky.sky_top_color=Color("070a12")
	sky.sky_horizon_color=Color("141a26")
	sky.ground_horizon_color=Color("0a0d14")
	sky.sky_energy_multiplier=.2

func set_anomaly_red_flood(enabled:bool):
	_override_red=enabled
	if not _horror_mode:return
	for lamp in lamps:
		lamp.light_color=Color("ff3b3b") if enabled else Color("9eb8d6")
		lamp.light_energy=.82 if enabled else .68
	_apply_horror_env()

func _process(dt:float):
	if not _horror_mode:return
	_flicker_seed+=dt
	for i in lamps.size():
		var wave:float=sin(_flicker_seed*3.7+float(i)*2.1)*0.5+0.5
		var dip:float=0.68 if sin(_flicker_seed*11.3+float(i)*4.3)>0.92 else 1.0
		var base_e:float=0.82 if _override_red else (0.68 if visit.get("title","")=="第三教学楼回廊" else 0.58)
		lamps[i].light_energy=base_e*(0.86+0.14*wave)*dip
	for j in _emergency_lights.size():
		var pulse:float=0.80+0.20*sin(_flicker_seed*2.4+float(j)*1.7)
		_emergency_lights[j].light_energy=_base_energies[j]*pulse
