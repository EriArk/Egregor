# SPDX-License-Identifier: GPL-3.0-or-later
extends MultiMeshInstance3D
## One folded hull, from seed cases to beads of spray. All flight is
## relative to the impulse plane. The host alone advances the clock.
const LIMIT := 44
enum { DROP, GRIT, LEAF, BLADE, FLAKE, DUST, HUSK, SHEET }
const PETAL := {"orchard":"f1b58a","autumn":"d57839","reed":"e7ca8c",
	"fen":"8dd9bb","prism":"cbe8ed","steppe":"e9c798","ember":"b96647"}
const CHAFF := {"orchard":"9caf62","autumn":"b88b41","reed":"849747",
	"fen":"5e9975","prism":"82accf","steppe":"cf9146","ember":"78505a"}


class Piece:
	var point: Vector3
	var up: Vector3
	var radial: Vector3
	var size: Vector3
	var tint: Color
	var kind: int
	var phase: float
	var speed: float
	var height: float
	var time: float
	var life: float
	var travel: float


var active := false
var _pool: Array[Piece] = []
var _cursor := 0
var _rng := RandomNumberGenerator.new()
var _ink := ShaderMaterial.new()
var _place := ""
var _petal := Color.WHITE
var _blade := Color.WHITE
var _wind := Vector3.ZERO
var _sun := -1.


# A keel, four shoulders and two pointed ends. Flat normals keep the
# turning facets legible even at the scale of a few pixels.
static func _hull() -> ArrayMesh:
	var p := PackedVector3Array([Vector3(0.,-.5,0.)])
	for y in [-.16,.16]:
		for axis in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]:
			p.append(axis*.5+Vector3.UP*y)
	p.append(Vector3.UP*.5)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for i in 4:
		var a := 1+i
		var b := 1+(i+1)%4
		for index in [0,b,a,a,b,b+4,a,b+4,a+4,a+4,b+4,9]:
			tool.add_vertex(p[index])
	tool.generate_normals()
	return tool.commit()


func _init() -> void:
	name = "Skips"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_ink.shader = preload("res://shaders/prints/skips.gdshader")
	_ink.render_priority = 3
	material_override = _ink
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = _hull()
	row.use_custom_data = true
	row.use_colors = true
	row.instance_count = LIMIT
	row.visible_instance_count = 0
	multimesh = row
	for i in LIMIT:
		_pool.append(Piece.new())
	clear()


func tune(biome: String, seed_id: int) -> void:
	_place = biome
	_rng.seed = seed_id+76113
	_petal = Color(PETAL[biome])
	_blade = Color(CHAFF[biome])


func clear() -> void:
	active = false
	_cursor = 0
	for p in _pool:
		p.life = 0.
	multimesh.visible_instance_count = 0
	hide()


func _kind(material: String, wet: float, i: int) -> int:
	match material:
		"water": return DROP
		"leaves","grass":
			if wet > .56 and i%3 == 1:
				return DROP
			if i%3 == 2 or (material=="leaves" and i==0):
				return HUSK if _place in ["reed","steppe"] else LEAF
			return BLADE
		"copper","glass": return DROP if wet>.72 and i%2==1 else FLAKE
		"timber": return DROP if wet>.38 else HUSK
	if wet > .61 and i%3 == 1:
		return DROP
	return DUST if wet < .41 and i%3==0 else GRIT


func _shape(p: Piece, material: String, force: float, size: float) -> void:
	var range_up := 1.
	match p.kind:
		DROP:
			var spray := material=="water"
			p.size = Vector3(.013,.031,.013) if spray else Vector3(.007,.015,.007)
			p.tint = Color("b0eee8") if _rng.randf()>.35 else Color("70bfce")
			if _place=="prism": p.tint = p.tint.lerp(Color("9cbafa"),.47)
			range_up = 1. if spray else .47
		SHEET:
			p.size = Vector3(.095,.154,.023)
			p.tint = Color("a8e4d7").lerp(Color("f2fff5"),_rng.randf_range(.0,.48))
		GRIT:
			p.size = Vector3(.019,.014,.016) if material=="basalt" else Vector3(.009,.008,.01)
			p.tint = Color("b58456") if material=="sand" else Color("766260")
			range_up = .49
		BLADE:
			p.size = Vector3(.016,.092,.007)
			p.tint = _blade
			range_up = .4
		LEAF:
			p.size = Vector3(.051,.084,.009) if _place=="autumn" else Vector3(.034,.049,.008)
			p.tint = _petal if _rng.randf()>.34 else _blade
			range_up = .67
		HUSK:
			p.size = Vector3(.022,.056,.012) if material!="timber" else Vector3(.01,.039,.008)
			p.tint = _petal if material!="timber" else Color("b28761")
			range_up = .54
		FLAKE:
			p.size = Vector3(.019,.034,.007) if material=="glass" else Vector3(.01,.017,.005)
			p.tint = Color("a7dae9") if material=="glass" else Color("cb935e")
			range_up = .46
		DUST:
			p.size = Vector3(.132,.086,.124)
			p.tint = Color("d2b18a") if material=="sand" else Color("956756")
			range_up = .34
	p.tint = p.tint.lerp(Color.WHITE,_rng.randf_range(.0,.21))
	p.size *= size*(.68+.44*force)
	# Horizontal momentum stays tangential. Heavier pieces reach the
	# floor earlier. Low plant blades rock about the point of attachment.
	var speed := (.61+2.46*force)*range_up*_rng.randf_range(.54,1.)
	var g := 9.81*p.up.y
	p.height = .5*speed*speed/g
	p.travel = 2.*speed/g
	if p.kind in [LEAF,HUSK,DUST]:
		p.travel *= 1.73
	p.life = p.travel
	if p.kind == BLADE: p.life = _rng.randf_range(.58,1.04)
	if p.kind == SHEET: p.life = _rng.randf_range(.197,.322)
	if p.kind == GRIT: p.life *= 1.37


func kick(material: String, at: Vector3, up: Vector3, forward: Vector3,
		force: float, wet: float, landing: bool, density: float) -> void:
	var count := 3.+force*5.
	match material:
		"water": count = 23. if landing else 5.+force*7.
		"copper","timber","stone": count = (1.+force*2. if wet>.32 or landing else maxf(0.,force-.47)*2.1)
		"glass","basalt": count = 1.+force*4.
	if landing and material!="water":
		count *= 1.48
	var total := roundi(count*density)
	for i in total:
		active = true
		var p := _pool[_cursor]
		_cursor = (_cursor+1)%LIMIT
		var turn := TAU*(i+_rng.randf_range(.0,.86))/total
		var spread := forward.rotated(up,turn)
		p.up = up
		p.kind = _kind(material,wet,i)
		if material=="water" and landing and i%4==1:
			p.kind = SHEET
		p.phase = _rng.randf_range(-PI,PI)
		p.time = 0.
		p.radial = spread if landing else (spread-.52*forward).normalized()
		p.speed = _rng.randf_range(.29,1.34)*(.46+.68*force)
		p.point = at+spread*_rng.randf_range(.028,.114)
		if p.kind!=BLADE:
			p.point += up*.009
		_shape(p,material,force,_rng.randf_range(.57,1.31))


func _pose(p: Piece, u: float) -> Transform3D:
	var side := p.radial.cross(p.up)
	var turn := Basis(side,p.up,-p.radial)
	if p.kind == BLADE:
		var lean := .28+.96*cos(7.6*u)*(1.-u)
		var bent := turn*Basis(Vector3.RIGHT,-lean)
		# Match the tip shrink in skips.gdshader while keeping the root fixed.
		var length := p.size.y*(1.-smoothstep(.69,1.,u)*.76)
		return Transform3D(bent.scaled_local(p.size),p.point+bent.y*length*.5)
	if p.kind == SHEET:
		# A broken crown still connected to the water. Its crest peels
		# away and falls back sooner than the free beads above it.
		var fold := turn*Basis(Vector3.RIGHT,-.28-.83*u)
		var size := p.size*Vector3(.64+.69*u,4.*u*(1.-u),1.)
		var root := p.point+p.radial*(.021+.093*u)-p.up*.015
		return Transform3D(fold.scaled_local(size),root+fold.y*size.y*.46)
	var s := p.time/p.travel
	var lift := p.height*4.*s*(1.-s)
	if p.kind==GRIT and s>1.:
		var rebound := (s-1.)/.37
		lift = .52*p.height*rebound*(1.-rebound)
	var light := p.kind in [LEAF,HUSK,DUST]
	var t := p.time
	var offset := p.radial*p.speed*t*(1.-.33*u)
	offset += _wind.slide(p.up)*t*t*(.91 if light else .13)
	if light:
		offset += side*.046*sin(9.*u+p.phase)*sin(PI*u)
	if p.kind == DROP:
		turn *= Basis(Vector3.RIGHT,-.36-.22*sin(PI*u)+.49*u)
	elif p.kind == DUST:
		lift = .024+.089*u
		turn *= Basis(Vector3.UP,p.phase+u)
	else:
		turn *= Basis(Vector3.FORWARD,p.phase+u*6.8)*Basis(Vector3.RIGHT,u*4.7)
	var scale := p.size*(.67+1.16*u) if p.kind==DUST else p.size
	return Transform3D(turn.scaled_local(scale),p.point+offset+p.up*lift)


func step(dt: float, eye: Vector3, wind: Vector2, day: float, reach: float) -> void:
	if not active:
		return
	active = false
	_wind = Vector3(wind.x,0.,wind.y)
	var shown := 0
	var bounds := AABB()
	for p in _pool:
		if p.life <= 0.:
			continue
		p.time += dt
		if p.time >= p.life:
			p.life = 0.
			continue
		active = true
		var d := eye.distance_squared_to(p.point)
		if d >= reach*reach:
			continue
		var u := p.time/p.life
		var fade := 1.-smoothstep(.42,1.,d/(reach*reach))
		var pose := _pose(p,u)
		bounds = AABB(pose.origin,Vector3.ZERO) if not shown else bounds.expand(pose.origin)
		multimesh.set_instance_transform(shown,pose)
		multimesh.set_instance_color(shown,p.tint)
		multimesh.set_instance_custom_data(shown,Color(p.kind,u,p.phase,fade))
		shown += 1
	if shown:
		multimesh.custom_aabb = bounds.grow(.26)
	multimesh.visible_instance_count = shown
	visible = shown>0
	if visible and day!=_sun:
		_sun = day
		_ink.set_shader_parameter(&"day",day)
