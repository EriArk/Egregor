# SPDX-License-Identifier: GPL-3.0-or-later
extends CharacterBody3D
const Client = preload("res://addons/avatar/avatar_client.gd")
const Locomotion = preload("res://addons/avatar/avatar_locomotion.gd")
var seated:=false
var seat_top:=Vector3.ZERO
var standing_pose:Transform3D
const Motor = preload("res://addons/avatar/character_motor.gd")
var motor = Motor.new()
var crouch_toggle := false
var jump_requested := false
var touch_sprint := false
var locomotion: Node
const Garment = preload("res://addons/avatar/avatar_correctives.gd")
var sundress: Garment
const Presenter = preload("res://addons/avatar/avatar_presenter.gd")
signal footfall(at: Vector3, speed: float, crouched: bool)
var stride_progress := 0.0
signal identity_changed(message: String)
var client = Client.new()
var startup_resolved := false
var visual: Node3D
var appearance_hash := ""
var worn_items: Array[String]=[]
var anchor := Node3D.new()
var fallback := Node3D.new()
var rig := Node3D.new()
var arm := SpringArm3D.new()
var camera := Camera3D.new()
var input_enabled := true
var fitting_pose := false
var touch_move := Vector2.ZERO
var yaw := 0.0
var pitch := -0.18
var field_of_view := 90.0
var camera_scale := 1.8
var camera_target_height := 1.53
var indoor := false
var spawn_point := Vector3(0,0.2,10)
var fall_height := -3.0
var world_radius := 0.0
var travel_time := 0.0
var moving := false

func _ready() -> void:
	name="Visitor";add_child(motor);motor.bind(self)
	add_child(anchor);anchor.add_child(fallback)
	anchor.scale=Vector3.ONE*1.8
	var anonymous := MeshInstance3D.new();var mesh := CapsuleMesh.new();mesh.radius=0.17;mesh.height=1.0
	anonymous.mesh=mesh;anonymous.position.y=0.5
	var color := StandardMaterial3D.new();color.albedo_color=Color("efc98a");color.roughness=0.9
	anonymous.material_override=color;fallback.add_child(anonymous)
	get_parent().add_child(rig);rig.add_child(arm);arm.add_child(camera)
	update_camera_size();arm.margin=0.16;arm.add_excluded_object(get_rid())
	var camera_shape := SphereShape3D.new();camera_shape.radius=0.15;arm.shape=camera_shape
	camera.keep_aspect=Camera3D.KEEP_HEIGHT;set_field_of_view(90);camera.near=0.07;camera.far=420;camera.current=true
	client.app_id="org.traineros.bazaar"
	client.appearance_changed.connect(appearance)
	client.unavailable.connect(clear_identity)
	client.unavailable.connect(retry_initial_connection)
	add_child(client);identity_changed.emit("Guest · connecting to OctoFox OS")
	_connect_after_draw.call_deferred()

func _connect_after_draw() -> void:
	# Building Festival Park and compiling its first frame can outlast the SDK hello deadline.
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
	if is_inside_tree() and not client.active:
		client.connect_host()

var can_retry_startup:=true

func retry_initial_connection(reason: String) -> void:
	# On a cold GPU the first frame can take longer than the SDK hello deadline.
	# Retry once before a profile is bound. Never retry an account revocation.
	if not can_retry_startup or not client.endpoint_override.is_empty():return
	if reason not in ["OctoFox OS disconnected","OctoFox OS response timed out","OctoFox OS connection timed out"]:return
	can_retry_startup=false
	await get_tree().create_timer(.5).timeout
	if is_inside_tree() and not client.active and not is_instance_valid(visual):client.connect_host()

func reconnect() -> void:
	clear_identity("reconnecting");client.connect_host()

func appearance(description: Dictionary) -> void:
	can_retry_startup=false
	if is_instance_valid(visual) and visual.profile_id==description.get("profile","") \
			and visual.appearance_revision==description.get("revision","") \
			and appearance_hash==description.get("sha256",""):return
	var replacement = Presenter.from_descriptor(description)
	clear_identity("")
	if replacement==null:
		identity_changed.emit("Guest · character unavailable");return
	appearance_hash=description.sha256
	var appearance: Dictionary=description.get("appearance",description.get("recipe",{}).get("appearance",{}))
	for slot in ["top","bottom","socks","shoes","gloves","headwear"]:
		var item: String=appearance.get(slot,"")
		if not item.is_empty() and item!="none":worn_items.append(item)
	visual=replacement;anchor.add_child(visual);fallback.hide()
	locomotion=Locomotion.new();add_child(locomotion)
	if not locomotion.bind(visual):locomotion.queue_free();locomotion=null
	elif "sundress" in worn_items or "sundress-skirt" in worn_items:
		sundress=Garment.new()
		sundress.bind(visual,locomotion.target,true)
		sundress.apply()
	camera_scale=1.8*clampf(visual.eye_height/0.8,0.85,1.15);update_camera_size()
	identity_changed.emit("Your OctoFox OS character")
	print("Bazaar profile character ready")

func clear_identity(_reason: String) -> void:
	startup_resolved=true
	appearance_hash=""
	worn_items.clear()
	sundress=null
	if is_instance_valid(locomotion):remove_child(locomotion);locomotion.queue_free()
	locomotion=null
	if is_instance_valid(visual):
		visual.clear_identity();anchor.remove_child(visual);visual.queue_free()
	visual=null;fallback.show();camera_scale=1.8;update_camera_size();identity_changed.emit("Guest · connect in Menu")

# SDK attention uses the avatar's local +Z forward, including on the rotating podium.
func attend(world_target: Variant) -> void:
	if not is_instance_valid(visual):return
	var aim := Vector2.ZERO
	if world_target is Vector3:
		var ray: Vector3=visual.to_local(world_target)-Vector3.UP*visual.eye_height
		var horizontal := Vector2(ray.x,ray.z).length()
		if horizontal>.001 and ray.z>0:
			aim=Vector2(atan2(ray.x,ray.z)/.85,atan2(ray.y,horizontal)/.6)
			aim=aim.limit_length(1.0)*smoothstep(0,.3,ray.z/horizontal)
	visual.set_attention(aim)

func sit(top:Vector3,heading:float) -> void:
	if seated:return
	attend(null)
	seated=true;seat_top=top;standing_pose=anchor.transform
	motor.reset();touch_move=Vector2.ZERO;jump_requested=false;touch_sprint=false;crouch_toggle=false
	anchor.rotation.y=heading
	_pose_on_seat(0)

func _pose_on_seat(delta:float) -> void:
	if not is_instance_valid(locomotion):
		fallback.scale.y=.65;anchor.global_position=seat_top
		return
	var motion:=locomotion
	if motion.current!="Sitting_Idle":
		motion.current="Sitting_Idle"
		motion.grounded=false
		motion.player.speed_scale=1
		motion.player.get_animation(motion.current).loop_mode=Animation.LOOP_LINEAR
		motion.player.play(motion.current,0)
		motion.player.seek(0,true)
	motion.player.advance(delta)
	motion.apply_pose(delta)
	var skeleton:Skeleton3D=motion.target
	var hip:=skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin
	anchor.global_position+=seat_top+Vector3.UP*.09-skeleton.to_global(hip)

func stand() -> void:
	if not seated:return
	seated=false;anchor.transform=standing_pose;fallback.scale.y=1
	if is_instance_valid(locomotion):
		locomotion.current=""
		locomotion.advance(0,0,false)
	jump_requested=false;touch_move=Vector2.ZERO;touch_sprint=false

func set_controls(enabled: bool) -> void:
	input_enabled=enabled;touch_move=Vector2.ZERO
	if not enabled:motor.reset();jump_requested=false;touch_sprint=false

func set_field_of_view(horizontal_at_16_9: float) -> void:
	field_of_view=clampf(horizontal_at_16_9,75.0,105.0)
	camera.fov=rad_to_deg(2.0*atan(tan(deg_to_rad(field_of_view*0.5))*9.0/16.0))

func update_camera_size() -> void:
	camera_target_height=(0.58 if motor.crouched else 0.85)*camera_scale
	arm.spring_length=(2.4 if indoor else 3.0)*camera_scale

func enter_space(at: Vector3, heading: float) -> void:
	stand()
	attend(null)
	stride_progress=0.0
	position=at;motor.reset();touch_move=Vector2.ZERO;jump_requested=false;yaw=heading
	anchor.rotation.y=heading+PI;indoor=at.x>180;update_camera_size()
	pitch=-0.12 if indoor else -0.18
	rig.global_position=global_position+Vector3(0,camera_target_height,0);rig.rotation.y=yaw;arm.rotation.x=pitch


func look(delta: Vector2) -> void:
	if not input_enabled:return
	yaw-=delta.x;pitch=clampf(pitch-delta.y,-1.05,0.35)

var active_pad := -1

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed or event is InputEventJoypadMotion and absf(event.axis_value)>.35:
		active_pad=event.device

func control_pad() -> int:
	var pads:=Input.get_connected_joypads()
	if active_pad not in pads:active_pad=pads[0] if not pads.is_empty() else -1
	return active_pad

func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:return
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):look(event.screen_relative*0.004)
	if seated:return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_C:crouch_toggle=not crouch_toggle
		if event.physical_keycode==KEY_SPACE:jump_requested=true
	if event is InputEventJoypadButton and event.pressed:
		if event.button_index==JOY_BUTTON_RIGHT_STICK:crouch_toggle=not crouch_toggle

func _physics_process(delta: float) -> void:
	var axis := Vector2.ZERO
	var running := touch_sprint
	var walking := false
	if input_enabled:
		axis=Vector2(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
		var device:=control_pad()
		if device>=0:
			var stick := Vector2(Input.get_joy_axis(device,JOY_AXIS_LEFT_X),Input.get_joy_axis(device,JOY_AXIS_LEFT_Y))
			axis+=Motor.stick_direction(stick)
			var right := Vector2(Input.get_joy_axis(device,JOY_AXIS_RIGHT_X),Input.get_joy_axis(device,JOY_AXIS_RIGHT_Y))
			if right.length()>0.2:look(right.normalized()*inverse_lerp(0.2,1.0,minf(right.length(),1.0))*delta*1.8)
			running=running or Input.is_joy_button_pressed(device,JOY_BUTTON_LEFT_SHOULDER) or Input.is_joy_button_pressed(device,JOY_BUTTON_LEFT_STICK)
		axis=(axis+touch_move).limit_length()
		running=running or Input.is_physical_key_pressed(KEY_SHIFT)
		walking=Input.is_physical_key_pressed(KEY_ALT)
		var arrow := Vector2(float(Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_LEFT)),float(Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_UP)))
		look(arrow*delta*1.6)
	var direction := Vector3(axis.x,0,axis.y).rotated(Vector3.UP,yaw)
	if not seated:
		motor.step(delta,direction,running,crouch_toggle or Input.is_physical_key_pressed(KEY_CTRL),jump_requested,input_enabled,walking)
	jump_requested=false
	if global_position.y < fall_height or (world_radius>0 and Vector2(position.x,position.z).length()>world_radius):enter_space(spawn_point,0)
	moving=motor.actual_speed>0.08
	if not input_enabled or not moving or not is_on_floor():
		stride_progress = 0.0
	else:
		var stride := lerpf(.64, 1.76, clampf((motor.actual_speed-1.05)/5.15, 0, 1))
		stride_progress += motor.actual_speed * delta / stride
		if stride_progress >= 1.0:
			stride_progress = fmod(stride_progress, 1.0)
			footfall.emit(global_position, motor.actual_speed, motor.crouched)
	if moving:
		var travel := get_real_velocity()
		anchor.rotation.y=lerp_angle(anchor.rotation.y,atan2(travel.x,travel.z),1.0-exp(-delta*20))
		travel_time+=delta*motor.actual_speed
	fallback.position.y=absf(sin(travel_time*5))*0.025 if moving else 0.0
	if seated:_pose_on_seat(delta)
	elif not fitting_pose and is_instance_valid(locomotion):
		locomotion.advance(delta,motor.actual_speed,input_enabled,motor.crouched,is_on_floor(),motor.gait)
	if sundress and not fitting_pose:sundress.apply(delta)
	update_camera_size()

	# Keep the collision probe centered on the body in X/Z. Only the height and
	# orbit angles ease, avoiding a lagging pivot on the far side of a thin wall.
	var pivot:=seat_top+Vector3.UP*.68 if seated else global_position+Vector3.UP*camera_target_height
	rig.global_position=rig.global_position.lerp(pivot,1-exp(-delta*16)) if seated else Vector3(pivot.x,lerpf(rig.global_position.y,pivot.y,1-exp(-delta*16)),pivot.z)
	rig.rotation.y=lerp_angle(rig.rotation.y,yaw,1-exp(-delta*20))
	arm.rotation.x=lerp_angle(arm.rotation.x,pitch,1-exp(-delta*20))
	if input_enabled:
		anchor.visible=arm.get_hit_length()>0.35*camera_scale

func _exit_tree() -> void:
	if is_instance_valid(rig):rig.queue_free()
