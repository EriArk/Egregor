# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Native shorelife meshes. Regenerate in a staged game containing the SDK.
## Copy this script into its tools/shorelife directory and run headlessly:
## --script res://tools/shorelife/bake.gd -- /path/to/output
## Only copy the resulting .res files to assets/shorelife. Each model has a
## single surface. Materials, movement and the clock belong to the landing.
const Harbour := preload("res://scripts/pier03/wharf/gulls.gd")
const Form := preload("res://addons/avatar/lumi/form.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const INK := Color("251f37")
const DOWN := Color("fff3d7")
const AMBER := Color("ffb94a")
const BLUE := Color("284475")
const DARK := Color("20233d")
const MINT := Color("8fffe2")
const GOLD := Color("ffd492")
var failed := false
var out: String

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Supply an existing output directory after --")
		quit(1)
		return
	out = args[0]
	var source := Harbour.new()
	_save("gull", source._gull())
	source.free()
	_save("swift", _kite(false))
	_save("kite", _kite(true))
	_save("ray", _ray())
	_save("moth", _insect(false))
	_save("skimmer", _insect(true))
	_save("vent", _collar())
	quit(int(failed))

func _save(label: String, mesh: ArrayMesh) -> void:
	mesh.surface_set_material(0, null)
	mesh.resource_scene_unique_id = "Shore_" + label
	var path := out.path_join(label + ".res")
	# Use the same stable resource ID scheme as the Frontier quay.
	var uid := ("Shorelife/01/" + label).sha256_text().left(15).hex_to_int()
	if (ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS) != OK
			or ResourceSaver.set_uid(path, uid) != OK):
		push_error("Could not write " + path)
		failed = true
	else:
		print(label, " vertices=", mesh.surface_get_array_len(0), " bounds=", mesh.get_aabb())

# A warm saddle over a pale crop. The broad-winged kite and the smaller,
# fork-tailed swift both use the gull's shoulder and wrist coordinates.
static func _kite(broad: bool) -> ArrayMesh:
	var g := Form.new()
	var back := Color("953d25" if broad else "283d6c")
	var breast := Color("ffd684" if broad else "ff7644")
	for row: Array in [
		[-.274,.044,.002,.003,INK],[-.267,.056,.013,.012,AMBER],
		[-.218,.063,.026,.019,AMBER],[-.208,.069,.041,.044,DOWN],
		[-.163,.065,.055,.059,DOWN],[-.116,.034,.062,.072,breast],
		[-.045,.004,.081,.081,breast],[.046,.012,.072,.063,DOWN],
		[.149,.029,.046,.032,back],[.224,.031,.008,.007,INK]]:
		var k := g.pos.size()
		g.ring(Vector3(0.,row[1],row[0]), X*row[2], -Y*row[3], row[4], 12)
		if k: g.join(12)
		if row[0] < -.21: continue
		for j in 12:
			var coat := smoothstep(-.1, .63, -cos(j * TAU / 12.))
			g.palette[k+j] = (row[4] as Color).lerp(back, coat).srgb_to_linear()
	for d: int in [-1, 1]:
		g.oval(Vector3(.046*d,.077,-.172), Vector3(.011,.017,.043), INK, 0., 0., Basis.IDENTITY, 7)
		g.oval(Vector3(.055*d,.08,-.186), Vector3(.005,.008,.008), AMBER, 0., 0., Basis.IDENTITY, 6)
		g.oval(Vector3(.059*d,.08,-.19), Vector3(.003,.005,.005), INK, 0., 0., Basis.IDENTITY, 6)
		# Fan feathers widen the rudder. The outer pair extend into two
		# long, splayed streamers in the grove.
		for j in 4:
			var w := j / 3.
			var span := (.34 + .03*w) if broad else (.25 + .21*w*w)
			var tip := Vector3(d*w*(.108 if broad else .14), .05+.025*w, span)
			_blade(g, Vector3(.01*d,.024,.112), tip, X, .042 if broad else .026,
					back, INK, false)
		for row: Array in [
			[.027,.026,.024,.108,.026,back],[.17,.091,.005,.15,.031,back],
			[.29,.142,-.007,.156,.022,breast],[.37,.168,-.035,.135,.018,DOWN],
			[.43,.161,-.017,.116,.016,back],[.53,.142,.024,.091,.013,INK],
			[.66,.119,.105,.046,.008,INK],[.73,.103,.168,.002,.002,INK]]:
			var t: float = row[0]
			var p := Vector3(d*t,row[1],row[2])
			if not broad:
				p.z += .25 * smoothstep(.34,.75,t)
			var width: float = row[3] * (1. if broad else .71)
			g.ring(p, Z * d * width, Y * row[4], row[5], 10, 1.)
			if t > .03: g.join(10)
		# A scalloped row of short secondaries along the trailing edge.
		for j in 8:
			var u := j/7.
			var x := .091 + .295*u
			var y := .053 + .112*u + .013*sin(PI*u)
			var z := (.184-.034*u + .004*sin(j*4.1)) * (1. if broad else .74)
			var a := Vector3(d*x, y, .044)
			var b := Vector3(d*(x+.026),y-.007,z)
			_blade(g,a,b,X*d,.036,breast.lerp(back,.58),INK.lerp(back,.4),true)
		if broad:
			for j in 5:
				var a := Vector3(d*(.466-.021*j),.149,.023+.021*j)
				var b := Vector3(d*(.77-.043*j),.118+.008*j,.138+.043*j)
				_blade(g,a,b,Z*d,.038,Color("643b36"),INK,true)
	var arrays := g.bake().surface_get_arrays(0)
	# UV.x selects the moving wing on the harbour rig.
	arrays[Mesh.ARRAY_TEX_UV] = arrays[Mesh.ARRAY_TEX_UV2]
	var shape := ArrayMesh.new()
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	shape.resource_name = "Ochre kite" if broad else "Copper swift"
	return shape

static func _blade(g: Form, a: Vector3, b: Vector3, across: Vector3, width: float,
		base: Color, tip: Color, wing: bool) -> void:
	var normal := across.cross(b - a).normalized()
	for j in 5:
		var u: float = [0., .34, .69, .91, 1.][j]
		var w: float = [.38, 1., .87, .6, .028][j]
		g.ring(a.lerp(b,u), across*width*w, normal*.009*w, base.lerp(tip,u), 6, float(wing))
		if j: g.join(6)

# A local relative of the veil rays. The mantle is one continuous lenticular
# surface, with cupped horns, lateral eyes, paired fins and a flexible whip.
static func _ray() -> ArrayMesh:
	var g := Form.new()
	const LAGOON := Color("1abfb9")
	const PEACOCK := Color("193169")
	const LINE := Color("8effea")
	const LILAC := Color("c998ff")
	const N := 18
	for i in range(-20, 21):
		var u := i / 20.
		var s := absf(u)
		var front := -.56 + .88 * pow(s, 1.45)
		var aft := .36 + .14 * sin(s * PI) + .11 * exp(-s*s*32.)
		var tip := 1. - smoothstep(.9, 1., s)
		aft = lerpf(front+.001, aft, tip)
		var depth := (.042 + .128 * exp(-s*s*21.)) * (1. - s) + .001
		for j in N:
			var a := TAU * j / N
			var t := .5 + .5 * sin(a)
			var y := depth * cos(a) + .11*s*s + .044 * sin(t * PI) * tip
			var tint := PEACOCK.lerp(LAGOON, smoothstep(.19, .82, s))
			tint = tint.lerp(Color("628bde"), smoothstep(.07,.86,-cos(a)))
			tint = tint.lerp(LILAC, smoothstep(.76,.98,s))
			g.vertex(Vector3(u,y,lerpf(front,aft,t)),tint,t,.0)
		if i > -20: g.join(N)
	for d: int in [-1,1]:
		for row: Array in [
			[-.74,.027,.198,.006,.004,LINE],[-.67,-.001,.186,.039,.013,LILAC],
			[-.59,-.043,.174,.049,.027,LAGOON],[-.491,-.055,.15,.061,.061,PEACOCK],
			[-.39,-.036,.134,.035,.038,PEACOCK]]:
			g.ring(Vector3(row[2]*d,row[1],row[0]),X*row[3],-Y*row[4],row[5],9,.5,.6)
			if row[0] > -.74: g.join(9)
		var eye := Vector3(.214*d,.022,-.438)
		g.oval(eye,Vector3(.064,.052,.066),PEACOCK,.5,.3,Basis.IDENTITY,10)
		g.oval(eye+Vector3(.032*d,.008,-.034),Vector3(.034,.037,.034),LINE,.5,1.,Basis.IDENTITY,9)
		g.oval(eye+Vector3(.046*d,.012,-.049),Vector3(.022,.031,.023),INK,.5,.0,Basis.IDENTITY,9)
		g.oval(eye+Vector3(.056*d,.029,-.06),Vector3.ONE*.009,DOWN,.5,1.,Basis.IDENTITY,6)
	for i in 17:
		var u := i / 16.
		var r := .053 * pow(1. - u, 3.) + .009
		g.ring(Vector3(0.,.031-.04*u,.32+1.13*u), X*r, -Y*r*.78,
				PEACOCK.lerp(LILAC,u),8,.5,.34)
		if i: g.join(8)
	g.oval(Vector3(0.,-.009,1.42),Vector3(.028,.018,.084),LINE,.5,1.,Basis.IDENTITY,8)
	var mesh := g.bake()
	mesh.resource_name = "Opal ray"
	return mesh

static func _insect(skimmer: bool) -> ArrayMesh:
	var g := Form.new()
	var thorax := Color("107c9b") if skimmer else Color("6e478c")
	g.oval(Vector3.ZERO,Vector3(.051,.052,.105),thorax,.0,.0,Basis.IDENTITY,8)
	g.oval(Vector3(0.,.017,-.104),Vector3(.052,.048,.048),DARK,.0,.0,Basis.IDENTITY,8)
	for j in 9:
		var u := j / 8.
		var w := (.021 if skimmer else .045) * (1.-.65*u)
		var z := .05 + u * (.32 if skimmer else .19)
		g.ring(Vector3(0., -.053*u*u, z), X*w, -Y*w, MINT if j%3 == 1 else BLUE, 7, .38 if j%3 == 1 else .0)
		if j: g.join(7)
	g.oval(g.pos[-1],Vector3(.017,.018,.028),GOLD if skimmer else MINT,.81,.0,Basis.IDENTITY,6)
	for side: int in [-1,1]:
		g.oval(Vector3(side*.038,.024,-.121),Vector3(.028,.028,.033),GOLD,.43,.0,Basis.IDENTITY,7)
		g.oval(Vector3(side*.047,.032,-.143),Vector3.ONE*.014,DARK,.0,.0,Basis.IDENTITY,6)
		if not skimmer:
			g.pipe([Vector3(.018*side,.044,-.11),Vector3(.034*side,.116,-.155),
					Vector3(.074*side,.139,-.172),Vector3(.093*side,.124,-.183)],.0054,GOLD,.28,.0,5)
		_wing(g, side, true, skimmer)
		_wing(g, side, false, skimmer)
	return g.bake()

static func _wing(g: Form, side: int, front: bool, skimmer: bool) -> void:
	# Ring centres trace two different leading edges. The lower pair
	# end in a crescent streamer. UV2.y keeps their downstroke behind.
	var joint := 1. if front else .62
	var rows := []
	if skimmer:
		rows = [[.022,.0,.012],[.13,.001,.037],[.286,.025,.048],[.36,.044,.031],[.389,.046,.004]]
	elif front:
		rows = [[.027,.0,.035],[.12,-.031,.12],[.246,-.047,.156],[.35,-.084,.141],
				[.416,-.149,.089],[.45,-.217,.028],[.453,-.234,.004]]
	else:
		rows = [[.027,.008,.026],[.084,.026,.09],[.172,.077,.141],[.24,.096,.119],
				[.278,.139,.073],[.281,.248,.037],[.249,.332,.021],[.205,.371,.003]]
	for j in rows.size():
		var row: Array = rows[j]
		var u := float(j) / (rows.size()-1)
		var x: float = row[0]
		var z: float = row[1] + (-.042 if front else .057)
		if skimmer: z += (-.12 if front else .18) * u
		var p := Vector3(x*side,.014 + .046*sin(u*PI) - (.0 if front else .042),z)
		var pigment := BLUE.lerp(MINT,smoothstep(.04,.67,u))
		if not skimmer and not front: pigment = Color("51267b").lerp(Color("ff8d97"),u)
		if j == rows.size()-2: pigment = GOLD
		if j == rows.size()-1: pigment = DARK
		g.ring(p,Z*side*row[2],Y*(.003+.009*sin(PI*u)),pigment,10,.13+.25*u,joint)
		if j: g.join(10)
	# Paired eyespots on both sides of the cambered leading sail.
	if not skimmer and front:
		for face: int in [-1,1]:
			var center := Vector3(.299*side,.06+.011*face,-.101)
			g.oval(center,Vector3(.068,.007,.077),DARK,.0,joint,Basis.IDENTITY,9)
			g.oval(center + Y*.005*face,Vector3(.047,.005,.056),GOLD,.32,joint,Basis.IDENTITY,9)
			g.oval(center + Y*.009*face,Vector3(.029,.004,.034),BLUE,.12,joint,Basis.IDENTITY,8)


# An undercut skirt keeps the collar embedded on the shallow slopes
# selected by the runtime. Tilt, rotation and scale vary with each site.
static func _collar() -> ArrayMesh:
	const N := 25
	const PHASE := 4.62
	var g := Form.new()
	for layer: Array in [
			[.001,.032,"ffef93",2.4],[.116,.036,"ff822e",1.7],[.195,.094,"ee4427",1.18],
			[.256,.158,"532339",.11],[.35,.174,"844043",.0],[.58,.094,"413041",.0],
			[.77,.038,"4d3442",.0],[1.1,-.15,"593642",.0]]:
		for k in N:
			var a := k * TAU / N
			var fault := .21*sin(4.*a + PHASE) + .09*sin(9.*a) + .083*cos(11.*a+PHASE)
			var radius: float = layer[0] * (1. + fault)
			var p := Vector2.from_angle(a) * radius
			var height: float = layer[1] * (1.+.32*cos(7.*a+PHASE)+.17*sin(a*5.))
			var col := Color(layer[2])
			var light: float = layer[3]
			if k % 7 == 4 and layer[0] < .67:
				col = col.lerp(Color("ff662c"),.65)
				light += .86
			g.vertex(Vector3(p.x,height,p.y),col,light,.18)
		if layer[0] > .001: g.join(N)
	# The vent lip breaks up into small splinters of dark slag.
	for k in 13:
		var a := PHASE + k * 2.4
		var s := (.082+.049*cos(k*2.27+PHASE))
		var p := Vector2.from_angle(a)*(.54+.18*sin(k*1.41))
		var at := Vector3(p.x,.044,p.y)
		var basis := Basis(Vector3.UP,a) * Basis(Vector3.RIGHT,sin(k*7.4)*.51)
		g.oval(at, Vector3(s,1.16*s,.74*s),Color("483137"),.0,.0,basis,5)
	return g.bake()
