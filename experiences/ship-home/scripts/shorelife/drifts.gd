# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sparse pockets of wind-borne material. All the motes in one pocket
## share a draw with the other pockets at the same viewing distance.
const Form := preload("res://addons/avatar/lumi/form.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const KINDS := ["orchard", "autumn", "steppe", "reed", "fen", "prism", "ember"]
var skin := ShaderMaterial.new()
var mesh: ArrayMesh
var kind: int
var rng := RandomNumberGenerator.new()

func _init(parent: Node3D, biome: String, seed_id: int, sites: PackedVector3Array) -> void:
	kind = KINDS.find(biome)
	rng.seed = seed_id + 47927
	skin.shader = preload("res://shaders/shorelife_drift.gdshader")
	skin.set_shader_parameter("kind", kind)
	mesh = _sculpt(biome)
	add(parent, sites, [7, 8, 7, 10, 12, 6, 18][kind])

func add(parent: Node3D, sites: PackedVector3Array, count: int) -> void:
	if sites.is_empty(): return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.use_custom_data = true
	batch.use_colors = true
	batch.instance_count = count * sites.size()
	var i := 0
	var bounds := AABB(sites[0], Vector3.ZERO)
	for site in sites:
		bounds = bounds.expand(site)
		for j in count:
			var scatter := .18 if kind == 6 else .78
			var p := site + X.rotated(Y, rng.randf() * TAU) * (scatter * sqrt(rng.randf()))
			batch.set_instance_transform(i, Transform3D(Basis.IDENTITY, p))
			batch.set_instance_color(i, Color.WHITE)
			batch.set_instance_custom_data(i, Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
			i += 1
	var node := MultiMeshInstance3D.new()
	node.name = "Drift"
	node.multimesh = batch
	node.material_override = skin
	node.custom_aabb = bounds.grow(6.)
	node.visibility_range_end = 67.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func pose(t: float, wind: Vector2, night: float, rain: float) -> void:
	skin.set_shader_parameter("age", t)
	skin.set_shader_parameter("wind", wind)
	skin.set_shader_parameter("night", night)
	skin.set_shader_parameter("rain", rain)

static func _sculpt(biome: String) -> ArrayMesh:
	var g := Form.new()
	match biome:
		"orchard", "steppe":
			# A tuft of silk above a suspended seed. Curved awns extend
			# from the rotating husk on the much drier mesas.
			var dry := biome == "steppe"
			var ivory := Color("ffe28a" if dry else "fff6e5")
			var seed := Color("bd6127" if dry else "e8a952")
			_drop(g,Vector3(0.,-.042,0.),Vector3(.015,.035,.014),seed)
			for j in 7:
				var d := X.rotated(Y, j*TAU/7.)
				var a := Y*.015
				var w := .025 if dry else .017
				var b := a+d*.076+Y*(.047+.019*sin(j*4.))
				var tip := b+d*(.084 if dry else .017)-Y*(.048 if dry else .013)
				_fold(g, a-Y*.042, b, tip, d.cross(Y)*w, ivory)
		"autumn":
			# A folded, five-lobed leaf with a bright central vein.
			_fold(g,-Z*.11,Y*.014,Z*.163,X*.071,Color("ffae37"))
			for side: int in [-1,1]:
				_fold(g,-Z*.084,X*side*.069,X*side*.144+Z*.071,Z*.062,Color("f66127"))
				_fold(g,-Z*.087,X*side*.054-Z*.035,X*side*.104-Z*.067,Z*.035,Color("f3862e"))
			g.pipe([-Z*.16-Y*.021,-Z*.089,Y*.021,Z*.116],.004,Color("ffe790"),0.,0.,4)
		"prism":
			_drop(g,Vector3.ZERO,Vector3(.034,.081,.025),Color("75fff4"))
		"ember":
			_drop(g,Vector3.ZERO,Vector3(.025,.037,.021),Color("ffd989"))
		_:
			var tail := Color("a6ff9b" if biome == "fen" else "fbec99")
			_drop(g,Z*.011,Vector3(.013,.015,.019),tail)
			_drop(g,-Z*.011,Vector3(.012,.013,.013),Color("433548"))
			for side: int in [-1,1]:
				_fold(g,Vector3.ZERO,X*.019*side+Y*.012,X*.036*side+Y*.016+Z*.014,
						Z*.013,Color("d2effa"))
	return g.bake()

static func _drop(g: Form, p: Vector3, size: Vector3, tint: Color) -> void:
	for j in 3:
		var s := .01 if j != 1 else 1.
		g.ring(p + Y*(j-1)*size.y, X*size.x*s, Z*size.z*s, tint, 4)
		if j: g.join(4)

static func _fold(g: Form, a: Vector3, b: Vector3, tip: Vector3, side: Vector3, tint: Color) -> void:
	var base := g.pos.size()
	for p: Vector3 in [a, b-side, b+Y*.014, b+side, tip]:
		g.vertex(p,tint.lightened(.39) if p == tip else tint,0.,0.)
	g.tri(base,base+1,base+2)
	g.tri(base,base+2,base+3)
	g.tri(base+1,base+4,base+2)
	g.tri(base+2,base+4,base+3)
