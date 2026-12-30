extends Node3D
signal leaving
signal return_to_title
const Bindings=preload("res://ui/bindings.gd")
const Doors=preload("res://interiors/doors.gd")
const Steps=[preload("res://sound/tile0.wav"),preload("res://sound/tile1.wav"),
	preload("res://sound/tile2.wav"),preload("res://sound/tile3.wav")]
const EYE=1.62
const PACE_SPEEDS := [1.68, 3.15, 4.6]
const PACE_STRIDES := [0.72, 1.05, 1.35]
const PACE_LABELS := ["步行", "慢跑", "疾跑"]
var pace_tier := 0
var _run_held := false
var _flight_held := false
var notice := ""
var notice_time := 0.
var visit:Dictionary
var session
var site:Array
var prefs
var geometry=preload("res://interiors/geometry.gd").new()
var light=preload("res://interiors/daylight.gd").new()
var cam:=Camera3D.new()
var avatar:=CharacterBody3D.new()
var hud=preload("res://interiors/sign.gd").new()
var indoor_life
var indoor_horror
var score:=AudioStreamPlayer.new()
var foot:=AudioStreamPlayer.new()
var active:=false
var yaw:=0.
var pitch:=0.
var sensitivity:=1.
var distance:=0.
var step:=0
var exits:Array[Vector3]=[]
var checking:=OS.get_cmdline_user_args().has("--check")

func prepare(state:Dictionary,settings)->bool:
	visit=state
	prefs=settings
	pace_tier=clampi(int(visit.get("pace_tier",0)),0,PACE_SPEEDS.size()-1)
	site=Doors.site_for(visit.title)
	if not site.is_empty() and geometry.read_file(site[0]):return true
	for child in [geometry,light,cam,avatar,hud,score,foot]:child.free()
	return false

func _ready():
	add_child(geometry)
	add_child(light)
	light.setup(site,geometry.bounds,visit)
	var collision:=CollisionShape3D.new()
	var shape:=CapsuleShape3D.new()
	shape.height=1.51
	shape.radius=.255
	collision.shape=shape
	# Leave one riser below the capsule. A vertical ray below the centre
	# resolves exact floor height, including the edges of successive steps.
	collision.position.y=.23+shape.height*.5
	avatar.add_child(collision)
	avatar.motion_mode=CharacterBody3D.MOTION_MODE_FLOATING
	avatar.wall_min_slide_angle=.015
	avatar.collision_layer=2
	add_child(avatar)
	add_child(cam)
	cam.current=true
	cam.near=.042
	cam.far=145.
	cam.fov=geometry.data.fov
	place_camera(0)
	for door in [geometry.data.door]+geometry.data.extra_exits:
		exits.append(Vector3(door[0],door[1],door[2]))
	var layer:=CanvasLayer.new()
	add_child(layer)
	hud.room=self
	layer.add_child(hud)
	hud.visible=visit.hud
	if visit.get("midnight",false):
		indoor_horror=preload("res://midnight/indoor_horror.gd").new()
		add_child(indoor_horror)
		indoor_horror.setup(self,layer)
	else:
		indoor_life=preload("res://activities/indoor_life.gd").new()
		add_child(indoor_life)
		indoor_life.setup(self,layer)
	add_child(foot)
	foot.volume_db=-21.
	add_child(score)
	score.stream=preload("res://sound/score.ogg")
	score.volume_db=-20.
	apply_settings()
	_update_clock()

func place_camera(index:int):
	var view=geometry.data.views[index]
	var eye=view[0]
	var aim=view[1]
	cam.position=Vector3(eye[0],eye[1],eye[2])
	cam.look_at(Vector3(aim[0],aim[1],aim[2]))
	yaw=cam.rotation.y
	pitch=cam.rotation.x
	avatar.position=cam.position-Vector3.UP*EYE

func apply_settings():
	sensitivity=prefs.SPEEDS[prefs.values[5]]
	if indoor_horror:
		score.stop()
		return
	if prefs.values[4] and not score.playing and DisplayServer.get_name()!="headless":score.play()
	score.stream_paused=not prefs.values[4]

func _notification(what):
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and active and not checking:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func _unhandled_input(event):
	if not active:return
	if indoor_horror and indoor_horror.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if indoor_life and indoor_life.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if Bindings.matches(event,"hud"):
			hud.visible=not hud.visible
			visit.hud=hud.visible
		elif Bindings.matches(event,"run"):
			cycle_pace()
			_run_held=true
			get_viewport().set_input_as_handled()
		elif Bindings.matches(event,"flight"):
			notice="室内暂不支持放飞无人机，请出门后再试"
			notice_time=2.0
			_flight_held=true
			get_viewport().set_input_as_handled()
		elif Bindings.matches(event,"music"):
			prefs.set_music(not prefs.values[4])
			apply_settings()
		elif Bindings.matches(event,"map") or ((Bindings.matches(event,"interact") or Bindings.matches(event,"alternate")) and at_door()):
			leaving.emit()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:
		yaw-=event.screen_relative.x*.0026*sensitivity
		pitch=clampf(pitch-event.screen_relative.y*.00225*sensitivity,-1.44,1.44)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
			MOUSE_BUTTON_WHEEL_UP:cam.fov=maxf(38.,cam.fov-3.)
			MOUSE_BUTTON_WHEEL_DOWN:cam.fov=minf(80.,cam.fov+3.)

func at_door()->bool:
	for point in exits:
		if avatar.position.distance_to(point)<2.1:return true
	return false

func _update_clock():
	if visit.get("midnight",false) and site[0]!="loop_hall":
		for dial in geometry.clocks:dial.text="23:47:00"
		return
	var t:=int(visit.hour*3600.)
	for dial in geometry.clocks:
		dial.text="%02d:%02d:%02d"%[t/3600,t/60%60,t%60]

func _key(k:Key)->bool:
	return Input.is_physical_key_pressed(k) or Input.is_key_pressed(k)

func cycle_pace():
	pace_tier=(pace_tier+1)%PACE_SPEEDS.size()
	visit["pace_tier"]=pace_tier
	notice="移动模式  ·  "+PACE_LABELS[pace_tier]
	notice_time=1.8

func _physics_process(dt):
	if not active:return
	notice_time=maxf(0.,notice_time-dt)
	if indoor_horror:
		indoor_horror.tick(dt)
		if indoor_horror.blocks_movement():
			_run_held=Bindings.held("run")
			_flight_held=Bindings.held("flight")
			return
	if indoor_life:
		indoor_life.tick(dt)
		if indoor_life.blocks_movement():
			_run_held=Bindings.held("run")
			_flight_held=Bindings.held("flight")
			return
	var previous:float=visit.hour
	if session:
		session.tick(dt)
		if int(visit.hour*3600)!=int(previous*3600):_update_clock()
		if int(visit.hour*60)!=int(previous*60):light.set_time(visit.hour)
		if session.phone_open():
			_run_held=Bindings.held("run")
			_flight_held=Bindings.held("flight")
			return
	else:
		_advance_time(dt)
	if not checking and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED:
		_run_held=Bindings.held("run")
		_flight_held=Bindings.held("flight")
		return
	var mod: bool = _key(KEY_CTRL) or _key(KEY_ALT) or _key(KEY_META)
	var flight_now: bool = Bindings.held("flight") and not mod
	if flight_now and not _flight_held:
		notice="室内暂不支持放飞无人机，请出门后再试"
		notice_time=2.0
	_flight_held=flight_now
	var run_now: bool = Bindings.held("run")
	if run_now and not _run_held and not mod:
		cycle_pace()
	_run_held=run_now
	var look:=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	yaw-=look.x*dt*2.16
	pitch=clampf(pitch-look.y*dt*1.2,-1.44,1.44)
	var move=Vector3(float(Bindings.held("right"))-float(Bindings.held("left")),0.,
		float(Bindings.held("backward"))-float(Bindings.held("forward"))).limit_length()
	var speed_mult:float=indoor_life.speed_multiplier() if indoor_life else 1.
	walk(move.rotated(Vector3.UP,yaw)*PACE_SPEEDS[pace_tier]*speed_mult,dt)

func _advance_time(dt):
	var hour:float=visit.hour+dt*visit.rate/60.
	if hour>=24. and visit.auto_season:
		visit.season=(visit.season+1)%4
		if visit.weather==2:visit.weather=0
	var next:=fposmod(hour,24.)
	var previous:float=visit.hour
	visit.hour=next
	if int(next*3600)!=int(previous*3600):_update_clock()
	if int(next*60)!=int(previous*60):light.set_time(next)

func walk(velocity:Vector3,dt:float):
	var before:=avatar.position
	avatar.velocity=velocity
	avatar.move_and_slide()
	var p:=avatar.position
	var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.223,p-Vector3.UP*.25,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y<.9:
		avatar.position=before
	else:
		avatar.position.y=hit.position.y
	distance+=avatar.position.distance_to(before)
	var stride_len: float = PACE_STRIDES[pace_tier]
	if distance>stride_len and DisplayServer.get_name()!="headless":
		distance-=stride_len
		foot.stream=Steps[step%Steps.size()]
		foot.play()
		step+=1
	cam.position=Vector3(avatar.position.x,lerpf(cam.position.y,avatar.position.y+EYE,1.-exp(-17.*dt)),avatar.position.z)
	cam.rotation=Vector3(pitch,yaw,0)
