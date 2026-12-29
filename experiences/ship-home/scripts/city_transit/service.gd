# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Resident view only. A common set of indexed surfaces for every car and
## station. No per-car lights, screen reads, physics ticks or animated TIME.
const Coach = preload("coachwork.gd")
const Platform = preload("platform.gd")
const Line = preload("line.gd")
const Passage = preload("passage.gd")
const Sound = preload("traction.gd")
const Lang = preload("../game_language.gd")
const DOMAIN := "city-transit"
const GLASS := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
void fragment() {
	vec3 n = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,n);
	float edge = pow(1.0-clamp(dot(n, VIEW),0.0,1.0),3.0);
	float h = ray.y + .137*ray.x - .092*ray.z;
	float sun = smoothstep(.18,.6,h);
	float gleam = .53*pow(max(0.0,1.0-abs(h-.37)),75.0);
	gleam += .26*pow(max(0.0,1.0-abs(h-.29)),127.0);
	vec3 coat = mix(vec3(.014,.060,.073),vec3(.105,.39,.47),sun);
	coat += vec3(.79,.93,.98)*(gleam+.43*edge);
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(coat) : coat;
	ALPHA = FRONT_FACING ? .158+.36*edge+.32*gleam : .073+.078*edge;
}
"""
const GLOW := Color("ffdb93")
const SEA := Color("7ffff0")

class Car:
	var root := Node3D.new()
	var near_view := Node3D.new()
	var distance_view: MeshInstance3D
	var inductors: MeshInstance3D
	var leaves: Array[MeshInstance3D] = []
	var destination: Array[Label3D] = []
	var stop := -1
	var open := -1.

class Stop:
	var column := Node3D.new()
	var handle: MeshInstance3D
	var lamps: MeshInstance3D
	var boards: Array[Label3D] = []
	var seconds := -1
	var lever := 0.

var root := Node3D.new()
var cars: Array[Car] = []
var platforms: Array[Stop] = []
var pallet: MeshInstance3D
var rail: MeshInstance3D
var interior: Array[Label3D] = []
var chime := Sound.new()
var _paint: ShaderMaterial
var _glass := ShaderMaterial.new()
var _locale := ""
var _names: Array[String] = []
var _inside := -1
var _exit := -1
var _closed := false

func mount(parent: Node3D, layer: int, line: Line) -> Dictionary:
	root.name = "CityTram"
	parent.add_child(root)
	var shader := Shader.new()
	shader.code = GLASS
	_glass.shader = shader
	_paint = Coach.K.Finish.shared()
	var coach := Coach.new().build()
	var stand := Platform.new().build()
	var hulls: Array[AABB] = []
	var reserved: Array[Rect2] = []
	var body := StaticBody3D.new()
	body.name = "LandingPosts"
	body.collision_layer = layer
	body.collision_mask = 0
	root.add_child(body)
	var post := CylinderShape3D.new()
	post.radius = .287
	post.height = 2.95
	for row: Dictionary in line.stops:
		_platform(row,stand)
		var col := CollisionShape3D.new()
		col.position = row.lever+Vector3.UP*(post.height*.5)
		col.shape = post
		body.add_child(col)
		# The inlay is flush. Only the narrow mast is a flight obstacle.
		hulls.append(AABB(row.lever-Vector3(.36,.04,.36), Vector3(.72,3.,.72)))
		var zone := Rect2(Vector2(row.point.x,row.point.z),Vector2.ZERO).grow(1.35)
		reserved.append(zone.merge(Rect2(Vector2(row.lever.x,row.lever.z),Vector2.ZERO).grow(.4)))
	for run in line.cars:
		_car(coach,run.car)
	pallet = _mesh(root,"Disc",coach.pallet)
	rail = _mesh(pallet,"Handrails",coach.rail)
	pallet.hide()
	# The two inner signs travel on the one occupied disc. They are only
	# visible at the upper latch, never floating over an empty platform.
	for s: float in [-1.,1.]:
		interior.append(_label(pallet,Vector3(1.237*s,Coach.SIGN_Y-Passage.FOOT,0),-s*PI*.5,SEA))
	chime.mount(root)
	return {"root":root,"hulls":hulls,"reserved":reserved}

func _mesh(parent: Node3D, title: String, mesh: ArrayMesh, until := 0.) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = mesh
	part.material_override = _paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = until
	if until > 0.:
		part.visibility_range_end_margin = 2.
	parent.add_child(part)
	return part

func _label(parent: Node3D, at: Vector3, yaw: float, color: Color) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.rotation.y = yaw
	label.modulate = color
	label.font_size = 40
	label.outline_size = 0
	label.no_depth_test = false
	label.double_sided = false
	label.visibility_range_end = 33.
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(label)
	return label

func _print(label: Label3D, text: String, width: float, height: float) -> void:
	label.font = Lang.font_for(_locale)
	label.text = text
	var size := label.font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,-1,40)
	label.pixel_size = minf(width/maxf(size.x,1.),height/maxf(size.y,1.))

func _platform(row: Dictionary, mesh: Dictionary) -> void:
	var stand := Stop.new()
	platforms.append(stand)
	var deck := _mesh(root,"Platform%d"%row.number,mesh.inlay,79.)
	deck.position = row.point
	stand.lamps = _mesh(deck,"Landing",mesh.signal_lamps,55.)
	stand.column.name = "Terminal%d"%row.number
	root.add_child(stand.column)
	var facing: Vector3 = row.point-row.lever
	stand.column.position = row.lever
	stand.column.rotation.y = atan2(facing.x,facing.z)
	_mesh(stand.column,"Beacon",mesh.column,95.)
	stand.handle = _mesh(stand.column,"Call",mesh.lever,38.)
	stand.handle.position = Platform.HANDLE
	for s: float in [1.,-1.]:
		var yaw := PI if s < 0. else 0.
		for y: float in [2.076,1.729,1.377]:
			var panel := _label(stand.column,Vector3(0,y,.218*s),yaw,SEA if y > 1.9 else GLOW)
			stand.boards.append(panel)

func _car(mesh: Dictionary, number: int) -> void:
	var car := Car.new()
	cars.append(car)
	car.root.name = "Car%d"%(number+1)
	root.add_child(car.root)
	car.distance_view = _mesh(car.root,"Silhouette",mesh.far)
	car.near_view.name = "Vestibule"
	car.root.add_child(car.near_view)
	car.near_view.hide()
	_mesh(car.near_view,"Shell",mesh.body).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_mesh(car.near_view,"Glazing",mesh.panes).material_override = _glass
	_mesh(car.near_view,"Joinery",mesh.trim,49.)
	_mesh(car.near_view,"Saloon",mesh.cabin,55.)
	car.inductors = _mesh(car.near_view,"Inductors",mesh.drive)
	for s: float in [-1.,1.]:
		var leaf := _mesh(car.near_view,"Leaf%d"%car.leaves.size(),mesh.shutter)
		leaf.rotation.y = PI if s < 0. else 0.
		car.leaves.append(leaf)
		car.destination.append(_label(car.near_view,Vector3(1.468*s,Coach.SIGN_Y,0),s*PI*.5,GLOW))

func _language(line: Line) -> void:
	_locale = Lang.current()
	_names.clear()
	for row: Dictionary in line.stops:
		_names.append(Lang.t(row.title,row.domain))
	for i in platforms.size():
		var stand := platforms[i]
		stand.seconds = -1
		var title := "%02d  ·  "%(i+1) + Lang.t("Free",DOMAIN)
		var text := Lang.t("City tram",DOMAIN) + "\n" + _names[i] + "\n→ " + _names[(i+1)%_names.size()]
		for j in [0,3]:
			_print(stand.boards[j],title,.426,.152)
			_print(stand.boards[j+1],text,.448,.368)
	for car in cars:
		car.stop = -1
	_inside = -1

func _clock(line: Line, call_at: int) -> void:
	for i in platforms.size():
		var stand := platforms[i]
		var eta := line.wait_seconds(i)
		if eta != stand.seconds:
			stand.seconds = eta
			var status := Lang.t("Boarding",DOMAIN) if eta == 0 else Lang.t("%d s",DOMAIN)%eta
			for j in [2,5]:
				_print(stand.boards[j],status,.423,.158)
		stand.lamps.visible = eta == 0 or call_at == i

func pose(line: Line, ride: Passage, waiting: int, reduced: bool, dt := 0.) -> void:
	if _locale != Lang.current():
		_language(line)
	var lens: Camera3D = root.get_viewport().get_camera_3d() if root.is_inside_tree() else null
	var eye := root.to_local(lens.global_position) if lens else Vector3.INF
	for run in line.cars:
		var car := cars[run.car]
		car.root.transform = run.frame
		var range_m := 91. if car.near_view.visible else 83.
		var near := run.car == ride.car or eye.distance_squared_to(run.frame.origin) < range_m*range_m
		if near != car.near_view.visible:
			car.near_view.visible = near
			car.distance_view.visible = not near
		if not near:
			continue
		if run.stop != car.stop:
			car.stop = run.stop
			var dest := (run.stop+1)%_names.size()
			for label in car.destination:
				_print(label,"%02d  →  %s"%[dest+1,_names[dest]],1.666,.207)
		var opening := ride.hatch if run.car == ride.car else 0.
		if car.open != opening:
			car.open = opening
			car.leaves[0].position.z = -Coach.SLIDE*opening
			car.leaves[1].position.z = Coach.SLIDE*opening
		var thrust := run.speed/Line.LIMIT
		car.inductors.position.y = 0. if reduced else -.032*thrust-.013*sin(4.*run.age)*thrust
	pallet.visible = ride.car >= 0
	if pallet.visible:
		pallet.transform = ride.carrier
		rail.visible = ride.guard > .014
		rail.scale.y = maxf(.014,ride.guard)
		_indicator(ride)
	var regulator := waiting
	if ride.mode == Passage.ASCEND or ride.mode == Passage.DESCEND:
		regulator = ride.station
	for i in platforms.size():
		var stand := platforms[i]
		var goal := 1. if i == regulator else 0.
		if stand.lever != goal:
			stand.lever = move_toward(stand.lever,goal,(1. if reduced else dt*5.8))
			stand.handle.rotation.x = stand.lever*.92
	_clock(line,regulator)

func _indicator(ride: Passage) -> void:
	var source := ride.station
	var exiting := ride.mode == Passage.DESCEND
	var exit_at := source if exiting else (source+1+int(ride.through))%_names.size()
	var shut := ride.missed > 0
	for label in interior:
		label.visible = ride.height >= .999
	if _inside == source and _exit == exit_at and _closed == shut:
		return
	_inside = source
	_exit = exit_at
	_closed = shut
	var next := (source+1)%_names.size()
	var top := Lang.t("Next · %s",DOMAIN)%_names[next]
	if exiting:
		top = Lang.t("City tram",DOMAIN)
	elif shut:
		top = Lang.t("Stop closed",DOMAIN)
	var text := top+"\n"+Lang.t("Exit · %s",DOMAIN)%_names[exit_at]
	for label in interior:
		_print(label,text,1.714,.235)

func listen(sound, walker, line: Line, ride: Passage, dt: float) -> void:
	chime.update(sound,walker,line,ride,dt)

func release() -> void:
	if is_instance_valid(pallet):
		pallet.hide()
		for car in cars:
			if car.open > 0. and is_instance_valid(car.root):
				car.open = 0.
				for leaf in car.leaves:
					leaf.position.z = 0.
	chime.stop()

func hold() -> void:
	chime.pause()
