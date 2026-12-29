# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## A small exterior-only model for pilot sightings. Saloon bays, axles,
## bubble and headlamp use the seated tram's datums in metres, -Z forward.
## Bake in scratch. No model construction runs on entering a region.
const NAVY := Color("12233b")
const PETROL := Color("104754")
const JADE := Color("168481")
const BRASS := Color("e3a24b")
const EDGE := Color("ffdb86")
const CREAM := Color("ffe5bb")
const OXIDE := Color("8e432a")
const HONEY := Color("ffae42")
const MINT := Color("6ffafa")
const RED := Color("ff5630")
const SIDES := [-1., 1.]
const AXLE := 2.565
const MACHINE := -.191
const CAB := -4.946
enum { PAINT, METAL, PANE, LIGHT, BAND, CAB_GLASS }
enum { BODY, ROTOR, TENDER }
var part := BODY
var small := false
var pen: SurfaceTool
var output := OS.get_environment("FLYER_BAKE")


func vertex(p: Vector3, n: Vector3, dye: Color, finish: int) -> void:
	pen.set_normal(n)
	pen.set_color(dye)
	pen.set_uv(Vector2(finish + (8 if small else 0), part))
	pen.add_vertex(p)


func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3, dye: Color, finish: int) -> void:
	var n := (c-a).cross(b-a).normalized()
	if n.dot(outward) < 0.:
		n = -n
		var swap := b
		b = d
		d = swap
	for p: Vector3 in [a, b, c, a, c, d]:
		vertex(p, n, dye, finish)


func box(p: Vector3, size: Vector3, dye: Color, finish := PAINT, basis := Basis.IDENTITY) -> void:
	var half := size * .5
	for i in 3:
		var x := (i + 1) % 3
		var y := (i + 2) % 3
		var u := basis[x] * half[x]
		var v := basis[y] * half[y]
		for side: float in SIDES:
			var n := basis[i] * side
			var a := p + n * half[i]
			face(a-u-v, a+u-v, a+u+v, a-u+v, n, dye, finish)


func spar(a: Vector3, b: Vector3, width: float, depth: float, dye: Color, finish := METAL) -> void:
	box((a+b)*.5, Vector3(width, depth, a.distance_to(b)), dye, finish,
			Basis.looking_at(a.direction_to(b)))


## Turn an ordered list of (height, radius) stations. Smooth the barrel
## around its axis but give each shoulder a separate normal and colour.
func spin(p: Vector3, path: Array, colours: Array, finish: Array, count: int,
		along_z := false, ratio := 1.) -> void:
	var axis := Vector3.BACK if along_z else Vector3.UP
	var across := Vector3.DOWN if along_z else Vector3.BACK
	for i in count:
		var a := i * TAU / count
		var b := (i+1) * TAU / count
		var u := Vector3.RIGHT * cos(a) + across * sin(a) * ratio
		var v := Vector3.RIGHT * cos(b) + across * sin(b) * ratio
		var na := Vector3.RIGHT * cos(a) + across * sin(a) / ratio
		var nb := Vector3.RIGHT * cos(b) + across * sin(b) / ratio
		for j in range(1, path.size()):
			var lo: Vector2 = path[j-1]
			var hi: Vector2 = path[j]
			var rise := hi.x - lo.x
			var flare := lo.y - hi.y
			var n := (na*rise + axis*flare).normalized()
			var m := (nb*rise + axis*flare).normalized()
			var base := p + axis*lo.x
			var cap := p + axis*hi.x
			var tint: Color = colours[j-1]
			var style: int = finish[j-1]
			if lo.y > 0.:
				vertex(base+u*lo.y, n, tint, style)
				vertex(base+v*lo.y, m, tint, style)
				vertex(cap+v*hi.y, m, tint, style)
			if hi.y > 0.:
				vertex(base+u*lo.y, n, tint, style)
				vertex(cap+v*hi.y, m, tint, style)
				vertex(cap+u*hi.y, n, tint, style)


func nose() -> void:
	var p := Vector3(0., 0., CAB)
	if small:
		spin(p, [Vector2(-1.14,0),Vector2(-1.14,1.46),Vector2(-.39,1.82),Vector2(0,1.57),
				Vector2(1.13,1.41),Vector2(1.52,0)], [NAVY,CREAM,JADE,HONEY,CREAM],
				[PAINT,PAINT,BAND,LIGHT,PAINT], 7, false, .934)
		return
	spin(p, [Vector2(-1.42,0),Vector2(-1.42,.79),Vector2(-1.13,1.53),Vector2(-.61,1.81),
			Vector2(-.509,1.839),Vector2(-.425,1.812),Vector2(-.098,1.66),
			Vector2(-.017,1.606),Vector2(.033,1.58),Vector2(.657,1.546),Vector2(1.097,1.35),
			Vector2(1.13,1.572),Vector2(1.22,1.585),Vector2(1.42,1.27),Vector2(1.57,.63),
			Vector2(1.63,0)], [NAVY,PETROL,CREAM,OXIDE,EDGE,JADE,BRASS,EDGE,PETROL,PETROL,
			BRASS,EDGE,CREAM,PETROL,JADE], [PAINT,PAINT,PAINT,METAL,METAL,BAND,METAL,
			METAL,CAB_GLASS,CAB_GLASS,METAL,METAL,PAINT,PAINT,BAND], 20, false, .934)
	for i in 10:
		var a := TAU*(i+.5)/10.
		var radial := Vector3(cos(a),0.,sin(a)*.934)
		spar(p+radial*1.6, p+radial*1.408+Vector3.UP*1.122, .087,.072, BRASS)
	spin(Vector3(0,-.516,-6.6), [Vector2(-.34,0),Vector2(-.29,.212),Vector2(-.253,.34),
			Vector2(-.176,.376),Vector2(.23,.293)], [HONEY,EDGE,BRASS,PETROL],
			[LIGHT,LIGHT,METAL,PAINT], 14, true)
	spin(Vector3(0.,1.544,CAB), [Vector2(0.,.262),Vector2(.188,.18),Vector2(.293,.127),Vector2(.342,0.)],
			[BRASS,MINT,CREAM],[METAL,LIGHT,METAL],10)
	for side: float in SIDES:
		box(Vector3(side*1.125,-.754,-6.217),Vector3(.21,.176,.199),EDGE,LIGHT)
		spar(Vector3(side*1.003,-.795,-6.39),Vector3(side*1.708,-.724,-5.54),.102,.09,BRASS)
	for j in 4:
		box(Vector3(0.,.035,-3.278-.129*j),Vector3(2.516,2.017,.143),
				PETROL if j%2 else NAVY)


func pane(side: float, z: float) -> void:
	var x := 1.514 * side
	var n := Vector3.RIGHT * side
	for trim in [true,false]:
		var at := Vector3(x, -.013, z)
		var r := .775 if trim else .718
		var h := 1.058 if trim else .999
		var dye := BRASS if trim else HONEY
		var style := METAL if trim else PANE
		var a := at - Vector3.BACK*r
		var b := at + Vector3.BACK*r
		var u := Vector3.UP*(h-.183)
		face(a,b,b+u,a+u,n,dye,style)
		face(a+u,b+u,at+Vector3(0.,h,r-.167),at+Vector3(0.,h,-r+.167),n,dye,style)
		x += side*.015


func saloon() -> void:
	if small:
		box(Vector3(0.,-.548,.25),Vector3(3.,1.227,7.42),JADE,BAND)
		box(Vector3(0.,.537,.21),Vector3(3.03,1.094,7.41),HONEY,LIGHT)
		box(Vector3(0.,1.291,0.),Vector3(2.88,.472,6.55),CREAM)
		for z: float in [-1.6,0.,1.6]:
			box(Vector3(0.,.5,z),Vector3(3.15,1.15,.167),PETROL)
		return
	box(Vector3(0.,.017,0.),Vector3(2.965,2.114,6.49),PETROL)
	box(Vector3(0.,-.407,0.),Vector3(3.057,.73,6.50),JADE,BAND)
	box(Vector3(0.,-.859,0.),Vector3(2.935,.196,6.69),NAVY)
	box(Vector3(0.,-1.025,0.),Vector3(2.749,.155,6.561),CREAM)
	box(Vector3(0.,-1.186,0.),Vector3(2.289,.179,6.267),NAVY)
	box(Vector3(0.,1.09,0.),Vector3(3.22,.184,6.735),PETROL)
	box(Vector3(0.,1.188,0.),Vector3(3.17,.064,6.676),BRASS,METAL)
	box(Vector3(0.,1.287,0.),Vector3(2.96,.144,6.578),CREAM)
	box(Vector3(0.,1.418,0.),Vector3(1.845,.21,6.05),PETROL)
	box(Vector3(0.,1.551,0.),Vector3(1.726,.137,6.17),JADE,BAND)
	for j in 6:
		box(Vector3(0.,1.655,-.653+.238*j),Vector3(.75,.087,.159),BRASS,METAL)
	for side: float in SIDES:
		for z: float in [-2.4,-.8,.8]:
			pane(side,z)
			box(Vector3(side*.938,1.417,z+.791),Vector3(.082,.09,1.254),EDGE,LIGHT)
		for z: float in [-3.18,-1.6,0.,1.58,3.18]:
			box(Vector3(side*1.554,.508,z),Vector3(.152,1.044,.087),PETROL)
			box(Vector3(side*1.63,.509,z),Vector3(.036,1.066,.046),EDGE,METAL)
			spar(Vector3(side*1.41,1.351,z),Vector3(side*.74,1.594,z*.917),.058,.062,BRASS)
		box(Vector3(side*1.503,.409,2.39),Vector3(.151,1.15,1.42),CREAM)
		box(Vector3(side*1.593,.586,2.39),Vector3(.06,.652,.865),PETROL,CAB_GLASS)
		box(Vector3(side*1.637,.551,2.39),Vector3(.059,1.025,.073),BRASS,METAL)
		for h: float in [-.677,-.065]:
			box(Vector3(side*1.539,h,.0),Vector3(.091,.069,6.558),EDGE,METAL)
		box(Vector3(side*1.469,-.873,0.),Vector3(.06,.043,6.25),MINT,LIGHT)
		box(Vector3(side*.621,1.64,.0),Vector3(.065,.08,5.717),BRASS,METAL)
		# Winged badge pressed into the dark enamel below the windows.
		for wing: float in SIDES:
			for j in 3:
				spar(Vector3(side*1.561,-.279-.081*j,-.8+wing*.115),
						Vector3(side*1.561,-.223-.081*j,-.8+wing*(1.44-.287*j)),.025,.045,EDGE)
		box(Vector3(side*1.554,-.34,-.8), Vector3(.072,.294,.294),EDGE,METAL,Basis(Vector3.RIGHT,PI*.25))
		for z: float in [-2.14,2.14]:
			spin(Vector3(side*1.066,-1.237,z),[Vector2(-.259,0),Vector2(-.235,.241),
					Vector2(-.129,.288),Vector2(.163,.23)],[MINT,BRASS,NAVY],[LIGHT,METAL,PAINT],8)


func bearing(p: Vector3) -> void:
	part = ROTOR
	spin(p, [Vector2(-.09,.717),Vector2(-.067,.806),Vector2(.061,.806),Vector2(.094,.716),
			Vector2(.092,.69),Vector2(-.09,.69),Vector2(-.09,.717)],
			[EDGE,MINT,BRASS,EDGE,PETROL,BRASS],[METAL,LIGHT,METAL,METAL,PAINT,METAL],16,true)
	for j in 5:
		var angle := TAU*j/5.
		var vane := Basis(Vector3.BACK,angle)
		box(p+vane.x*.925,Vector3(.364,.467,.188),JADE,BAND,
				vane*Basis(Vector3.RIGHT,.493)*Basis(Vector3.BACK,.256))
		box(p+vane.x*1.081+vane.y*.033,Vector3(.065,.468,.201),BRASS,METAL,
				vane*Basis(Vector3.RIGHT,.493))
		box(p+vane.x*.955+Vector3.BACK*.09,Vector3(.046,.365,.023),MINT,LIGHT,
				vane*Basis(Vector3.RIGHT,.493))
	part = BODY


func drive() -> void:
	box(Vector3(0.,-.047,4.363),Vector3(2.721,1.89,2.539),PETROL)
	box(Vector3(0.,1.034,3.971),Vector3(2.79,.4,1.953),CREAM)
	if not small:
		for j in 5:
			box(Vector3(0.,1.255,3.444+.258*j),Vector3(1.411-.073*j,.169,.186),
					PETROL,PAINT,Basis(Vector3.RIGHT,.274))
		for j in 6:
			box(Vector3(0.,.611-.166*j,5.634),Vector3(1.706,.059,.063),BRASS,METAL)
		spin(Vector3(0.,.113,5.648),[Vector2(-.046,.327),Vector2(.041,.417),
				Vector2(.091,.369),Vector2(.094,.0)],[PETROL,EDGE,JADE],[PAINT,METAL,BAND],14,true)
		box(Vector3(0.,.113,5.745),Vector3(.282,.282,.045),EDGE,METAL,Basis(Vector3.BACK,.785))
		box(Vector3(.0,-.612,5.658),Vector3(1.921,.164,.202), CREAM)
	for side: float in SIDES:
		var p := Vector3(side*AXLE,MACHINE,4.242)
		spar(Vector3(side*.952,-.629,3.831),p+Vector3.BACK*.29,.794,.46,CREAM,PAINT)
		if small:
			spin(p,[Vector2(-1.,0.),Vector2(-.84,.58),Vector2(.62,.67),
					Vector2(1.01,.911),Vector2(1.86,.53),Vector2(1.89,.0)],
					[BRASS,CREAM,JADE,PETROL,MINT],[METAL,PAINT,BAND,PAINT,LIGHT],6,true)
			continue
		spar(Vector3(side*1.169,1.061,3.745), p+Vector3(0.,.254,.266),.126,.147,BRASS)
		spin(p, [Vector2(-1.05,0.),Vector2(-1.054,.254),Vector2(-1.067,.348),
				Vector2(-1.015,.405),Vector2(-.489,.622),Vector2(-.315,.643),Vector2(.305,.625),
				Vector2(.376,.695),Vector2(.568,.665),Vector2(.689,.558),Vector2(1.413,.516),
				Vector2(1.694,.617),Vector2(1.817,.599),Vector2(1.989,.493),Vector2(2.015,.407),
				Vector2(2.019,.289),Vector2(2.067,.0)],
				[NAVY,MINT,BRASS,CREAM,BRASS,PETROL,EDGE,JADE,OXIDE,PETROL,BRASS,EDGE,
				PETROL,MINT,OXIDE,MINT],[PAINT,LIGHT,METAL,PAINT,METAL,PAINT,METAL,BAND,
				METAL,PAINT,METAL,METAL,PAINT,LIGHT,METAL,LIGHT],12,true)
		for j in 6:
			var blade := Basis(Vector3.BACK,TAU*j/6.)
			box(p+blade.x*.137-Vector3.BACK*1.064,Vector3(.216,.031,.057),BRASS,METAL,blade)
			box(p+blade.x*.635+Vector3.BACK*.017,Vector3(.031,.109,.46),BRASS,METAL,blade)
		bearing(Vector3(p.x,p.y,5.289))
		for j in 3:
			box(Vector3(side*(.409+.184*j),-.618,5.776),Vector3(.098,.091,.142),
					RED if j else CREAM,LIGHT)


func tender() -> void:
	# A smaller luggage launch flies echelon with the observation car.
	# The shielded panniers, upper trunk and ventral keel share its roll.
	part = TENDER
	if small:
		spin(Vector3.ZERO,[Vector2(-2.92,0.),Vector2(-1.534,1.147),Vector2(1.382,1.014),
				Vector2(2.29,.638),Vector2(2.29,0.)],
				[EDGE,JADE,CREAM,MINT],[LIGHT,BAND,PAINT,LIGHT],6,true,.77)
		box(Vector3(0.,-.18,.91), Vector3(3.729,.634,1.865),PETROL)
	else:
		spin(Vector3.ZERO,[Vector2(-2.902,.0),Vector2(-2.722,.434),Vector2(-2.621,.499),
				Vector2(-2.25,.857),Vector2(-1.397,1.055),Vector2(-1.12,1.108),Vector2(-.967,1.072),
				Vector2(1.411,1.048),Vector2(1.567,1.045),Vector2(2.,.805),Vector2(2.207,.666),
				Vector2(2.23,.507),Vector2(2.255,0.)],
				[HONEY,BRASS,CREAM,PETROL,JADE,BRASS,PETROL,BRASS,CREAM,NAVY,EDGE,MINT],
				[LIGHT,METAL,PAINT,CAB_GLASS,BAND,METAL,PAINT,METAL,PAINT,PAINT,METAL,LIGHT],12,true,.757)
		box(Vector3(0.,.823,.144),Vector3(1.081,.413,1.735),OXIDE)
		box(Vector3(0.,1.035,.144),Vector3(1.125,.088,1.779),BRASS,METAL)
		for z: float in [-.43,.71]:
			box(Vector3(0.,.864,z),Vector3(1.166,.483,.127),PETROL)
		for side: float in SIDES:
			var p := Vector3(side*1.207,-.129,.663)
			box(p,Vector3(1.027,.879,2.469),JADE,BAND)
			box(p+Vector3.UP*.47,Vector3(.972,.135,2.463),CREAM)
			for z: float in [-.87,.86]:
				box(p+Vector3.BACK*z,Vector3(1.094,.946,.114),BRASS,METAL)
			for k in 3:
				box(p+Vector3(side*.523,.072,-.451+.374*k),Vector3(.07,.117,.231),EDGE,LIGHT)
			box(p+Vector3.BACK*1.249,Vector3(.817,.612,.127),NAVY)
			box(p+Vector3.BACK*1.317,Vector3(.653,.141,.069),MINT,LIGHT)
		box(Vector3(0.,-.703,-.164),Vector3(.638,.357,2.729),NAVY)
		box(Vector3(0.,-.891,-.164),Vector3(.223,.051,1.937),MINT,LIGHT)
	part = BODY


func flare(p: Vector3, radius: float, dye: Color, kind: int) -> void:
	# Only a lamp centre and its optical footprint. The beam shader
	# expands the corners after projection, at the source's real depth.
	for corner: Vector2 in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),
			Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
		pen.set_color(dye)
		pen.set_uv(corner)
		pen.set_uv2(Vector2(radius,kind))
		pen.add_vertex(p)


func lamps() -> void:
	flare(Vector3(0.,-.516,-6.988),1.57,EDGE,0)
	flare(Vector3(0.,1.881,CAB),.734,MINT,0)
	flare(Vector3(0.,0.,-2.921),.927,HONEY,1)
	flare(Vector3(0.,0.,2.299),.886,MINT,1)
	flare(Vector3(0.,0.,2.279),.434,MINT,3)
	for side: float in SIDES:
		flare(Vector3(side*1.128,-.755,-6.33),.613,EDGE,0)
		flare(Vector3(side*1.196,-.083,2.053),.495,MINT,1)
		flare(Vector3(side*.731,-.616,5.866),.573,RED,0)
		flare(Vector3(side*AXLE,MACHINE,6.337),1.623,MINT,0)
		flare(Vector3(side*AXLE,MACHINE,6.286),.811,MINT,2)
		for z: float in [-2.4,-.8,.8]:
			flare(Vector3(side*1.556,.612,z),.75,HONEY,0)
	flare(Vector3.ZERO,1.,EDGE,4)


func save(key: String) -> bool:
	pen.index()
	var mesh := pen.commit()
	mesh.resource_name = "Observation service / " + key
	var count := mesh.surface_get_array_index_len(0) / 3
	print("FLYER ", key, " · ", count, " triangles · ", mesh.get_aabb())
	var path := output.path_join(key + ".res")
	var uid := ("Egregore/observation/1/" + key).sha256_text().left(15).hex_to_int()
	return ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS) == OK and ResourceSaver.set_uid(path,uid) == OK


func _initialize() -> void:
	if output.is_empty() or not DirAccess.dir_exists_absolute(output):
		push_error("Point FLYER_BAKE at an existing scratch directory.")
		quit(1)
		return
	for key: String in ["saloon","profile","beams"]:
		pen = SurfaceTool.new()
		pen.begin(Mesh.PRIMITIVE_TRIANGLES)
		small = key == "profile"
		if key == "beams":
			lamps()
		else:
			nose()
			saloon()
			drive()
			tender()
		if not save(key):
			quit(1)
			return
	quit(0)
