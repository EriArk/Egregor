# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Original swimming miniatures in metres. -Z is forward. Only the dorsal
## envelope can be seen through the lagoon. Build the fins before the body,
## followed by the raised details, so the refracted skin needs one pass.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const DARK := Color("18152e")
const PEARL := Color("fff9df")
# Family, shadow, back, markings, edge of the swimming fin.
const TYPES := {
	"orchard":[0,"65204b","fa787c","fff1ce","ffcf4c"],
	"autumn":[0,"732344","e93a1b","ffb51f","ffeda1"],
	"reed":[0,"142e4b","ed811b","fff2ab","ffc231"],
	"fen":[1,"14253f","246693","a4ffec","5ff7c7"],
	"prism":[2,"312779","4d71de","afecff","61ffe1"],
	"ember":[2,"271933","a52c4b","ffad32","ff6626"],
	"steppe":[3,"303b35","b24b20","ffb942","ecdb91"],
}
var family: int
var shade: Color
var coat: Color
var mark: Color
var rim: Color
var id: String
var _xyz := PackedVector3Array()
var _col := PackedColorArray()
var _uv := PackedVector2Array()
var _faces := PackedInt32Array()
var _first := 0
var _last := 0

func make(biome: String) -> ArrayMesh:
	id = biome
	var recipe: Array = TYPES[id]
	family = recipe[0]
	shade = Color(recipe[1])
	coat = Color(recipe[2])
	mark = Color(recipe[3])
	rim = Color(recipe[4])
	match family:
		0,1: _fish()
		2: _cuttle()
		3: _terrapin()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _xyz
	data[Mesh.ARRAY_TEX_UV] = _uv
	data[Mesh.ARRAY_COLOR] = _col
	data[Mesh.ARRAY_INDEX] = _faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	mesh.resource_name = "Shoal_"+id
	mesh.resource_scene_unique_id = mesh.resource_name
	mesh.custom_aabb = AABB(Vector3(-.66,-.39,-.66),Vector3(1.32,.72,1.32))
	mesh.set_meta(&"family",family)
	mesh.set_meta(&"accent",rim)
	return mesh

# UV.x is the distance from a fin or flipper joint. A negative weight
# identifies a trailing arm or barbel. UV.y is the natural light margin.
func _point(p: Vector3, ink: Color, joint := .0, glow := .0) -> int:
	_xyz.append(p)
	_uv.append(Vector2(joint,glow))
	_col.append(ink.srgb_to_linear())
	return _xyz.size()-1

func _tri(a: int, b: int, c: int) -> void:
	_faces.append_array(PackedInt32Array([a,b,c]))

func _quad(a: int,b: int,c: int,d: int) -> void:
	_tri(a,b,c)
	_tri(a,c,d)

# Lay pigment, eyes and scutes directly on the triangulated skin.
# The visible gap at a grazing angle must never exceed the relief.
func _surface(p: Vector3, raise: float) -> Vector3:
	var q := Vector2(p.x,p.z)
	for i in range(_first,_last,3):
		var a := _xyz[_faces[i]]
		var b := _xyz[_faces[i+1]]
		var c := _xyz[_faces[i+2]]
		var u := Vector2(b.x-a.x,b.z-a.z)
		var v := Vector2(c.x-a.x,c.z-a.z)
		var d := q-Vector2(a.x,a.z)
		var det := u.cross(v)
		var s := d.cross(v)/det
		var t := u.cross(d)/det
		if s>=-.0001 and t>=-.0001 and s+t<=1.0001:
			p.y = a.y+(b.y-a.y)*s+(c.y-a.y)*t+raise
			return p
	return p

func _spot(p: Vector3, x: Vector3, z: Vector3, colour: Color, glow := .0, size := 6, height := .003) -> void:
	var n := _point(_surface(p,height+.003),colour,0.,glow)
	for i in size:
		var angle := TAU*i/size
		_point(_surface(p+x*cos(angle)+z*sin(angle),height),colour,0.,glow)
		_tri(n,n+i+1,n+(i+1)%size+1)

func _eyes(at: Vector3, radius: float) -> void:
	for signum: int in [-1,1]:
		var p := Vector3(at.x*signum,at.y,at.z)
		_spot(p,X*radius,Z*radius*1.12,mark,.32,8,.008)
		_spot(p+Y*.003,X*radius*.72,Z*radius*.87,DARK,.0,8,.012)
		_spot(p+Vector3(-radius*.28,.007,-radius*.34),X*radius*.235,Z*radius*.235,PEARL,.8,4,.016)

# A cross section has six upper facets between the two submerged flanks.
# Section values are station along Z, half beam, crown height and pigment.
func _hull(rows: Array, base := -.034) -> void:
	_first = _faces.size()
	for i in rows.size():
		var row: Array = rows[i]
		var ink: Color = row[3]
		for j in 7:
			var a := PI*(j/6.-.5)
			var p := Vector3(row[1]*sin(a),lerpf(base,row[2],cos(a)),row[0])
			var colour := shade.lerp(ink,.22+.78*cos(a))
			if j==3:
				colour = ink.lightened(.09)
			var k := _point(p,colour)
			if i and j:
				_quad(k-8,k-7,k,k-1)
	_last = _faces.size()

func _fan(side: int, heel: Vector3, arc: Array, base: Color, edge: Color, joint := 1.) -> void:
	var axis := Vector3(side,1.,1.)
	var root := _point(heel*axis,base)
	for j in arc.size():
		var tip: Vector3 = arc[j]
		var rib := heel.lerp(tip,.69)+Y*(.014 if j%2 else .005)
		_point(rib*axis,base.lerp(edge,.78 if j%2 else .34),joint*.62)
		var k := _point(tip*axis,edge if j%2 else edge.darkened(.19),joint,.16)
		if j:
			_tri(root,k-3,k-1)
			_quad(k-3,k-2,k,k-1)

func _strand(side: int, line: Array, radius: float, pigment: Color) -> void:
	for j in line.size():
		var p: Vector3 = line[j]*Vector3(side,1.,1.)
		var f := float(j)/(line.size()-1)
		var width := X*radius*(1.-.82*f)
		var ink := pigment.lerp(rim,f*f)
		_point(p-width,ink,-f,.39*f)
		var k := _point(p+width,ink,-f,.39*f)
		if j:
			_quad(k-3,k-2,k,k-1)

func _fish() -> void:
	var cat := family==1
	var pink := id=="orchard"
	var full := id=="autumn"
	var span := .166 if cat else (.138 if pink else .155)
	for side: int in [-1,1]:
		_fan(side,Vector3(.06,.021,-.092),[
			Vector3(.102,.016,-.085),Vector3(span,.022,-.039),
			Vector3(span*.95,.016,.018),Vector3(span*.92,.011,.049),
			Vector3(.103,.004,.1 if pink else .069),Vector3(.054,.01,.04)],shade,rim)
		_fan(side,Vector3(.047,.003,.072),[Vector3(.105,.01,.111),
			Vector3(.083,.0,.157),Vector3(.027,.004,.126)],shade,mark)
		# Twinned, folded tail lobes on the narrow peduncle.
		_fan(side,Vector3(.0,.024,.159),[
			Vector3(.0,-.012,.257),Vector3(.05,.03,.305),
			Vector3(.103 if full else .084,.066,.332 if pink else .31),
			Vector3(.091,.038,.265),Vector3(.038,.024,.198)],shade,mark,.0)
		if cat:
			_strand(side,[Vector3(.035,.024,-.231),Vector3(.118,.038,-.29),
				Vector3(.181,.035,-.223),Vector3(.193,.01,-.125)],.009,mark)
			_strand(side,[Vector3(.048,.021,-.218),Vector3(.137,.024,-.202),
				Vector3(.163,.019,-.089)],.006,coat)
	var w := .119 if cat else (.095 if pink else .087)
	_hull([[-.257,.027,.016,shade],[-.214,w*.71,.069,mark if pink else coat],
		[-.157,w,.091,coat if cat else shade],[-.108,w*.98,.099,coat],
		[-.056,w*.96,.093,mark if not cat else coat],[.018,w*.9,.088,coat],
		[.074,w*.74,.076,shade if not full else mark],[.136,w*.47,.05,coat],
		[.19,.023,.029,rim]])
	_eyes(Vector3(w*.655,.061,-.174),.021 if cat else .017)
	# The dorsal edge folds toward the tail. A pair of diagonal scale
	# marks on each side is visible through the water even at dusk.
	var a := _point(Vector3(.0,.078,-.065),shade)
	var b := _point(Vector3(.008,.122,-.004),rim,.0,.22)
	var c := _point(Vector3(.0,.055,.114),coat)
	var d := _point(Vector3(.017,.095,.089),mark,.0,.21)
	_quad(a,b,d,c)
	for side: int in [-1,1]:
		for i in 4:
			var f := i/3.
			var p := Vector3(w*side*(.41+.112*sin(4.*i)),.091-.029*f,-.089+.066*i)
			var along := Z*(.018 if cat else .026)+X*side*.008
			_spot(p,X*.011-Y*side*.009,along-Y*.006,mark if i%2 or cat else rim,.67 if cat else .11,4)

# A cuttle swims mantle first. One ribbon runs along each flank. The
# swimming wave travels headwards, past the eyes and trailing fingers.
func _cuttle() -> void:
	var hot := id=="ember"
	for side: int in [-1,1]:
		for i in 11:
			var u := i*.1
			var arc := sin(PI*u)
			var z := -.251+.37*u
			var width := .019+.093*sqrt(maxf(.0,arc))
			var p := Vector3(width*side*.74,.013,z)
			var across := Vector3(side*(.028+(.073 if hot else .095)*arc),.0,.012)
			_point(p,shade)
			_point(p+across*.74+Y*.012,mark if i%3==1 else coat,.61,.16)
			var k := _point(p+across+Y*(.01+.012*sin(i*2.82)),rim,1.,.76)
			if i:
				_quad(k-5,k-4,k-1,k-2)
				_quad(k-4,k-3,k,k-1)
		for i in 3:
			var width := .015+.034*i
			var tip := .335-.037*i
			_strand(side,[Vector3(width*.73,.021,.112),Vector3(width,.036,.198),
					Vector3(width*1.31,.016,tip-.043),Vector3(width*1.82,.03,tip)],.017,coat)
	_hull([[-.266,.012,.0,shade],[-.211,.065,.054,coat],[-.154,.091,.073,shade],
			[-.078,.111,.094,coat],[.016,.114,.097,shade],[.085,.071,.067,coat],
			[.111,.088,.059,shade],[.164,.086,.047,coat],[.194,.044,.019,shade]])
	for i in 6:
		var u := i/5.
		var h := .069+.029*sin(u*2.57)
		var back := Vector3(.0,h,-.165+u*.235)
		for side: int in [-1,1]:
			var tip := back+Vector3(side*(.042+.029*sin(PI*u)),-.018,.022)
			_tri(_point(_surface(back,.003),mark,.0,.6),_point(_surface(tip,.003),rim,.0,.92),
					_point(_surface(back+Z*.019,.003),shade.lerp(mark,.62),.0,.44))
	_eyes(Vector3(.069,.052,.13),.026)

func _terrapin() -> void:
	var jade := Color("417962")
	var leaf := Color("9abc53")
	for side: int in [-1,1]:
		_fan(side,Vector3(.086,.013,-.082),[
			Vector3(.151,.031,-.176),Vector3(.208,.03,-.173),
			Vector3(.252,.016,-.099),Vector3(.244,.011,-.032),
			Vector3(.143,.01,-.061)],jade,leaf)
		_fan(side,Vector3(.086,.004,.106),[
			Vector3(.172,.014,.123),Vector3(.182,.012,.171),
			Vector3(.136,.004,.206),Vector3(.067,.0,.192)],shade,leaf)
	_hull([[-.286,.021,.017,shade],[-.252,.061,.072,leaf],[-.201,.067,.076,jade],
		[-.149,.044,.031,leaf],[-.091,.05,.016,jade]],-.024)
	_eyes(Vector3(.047,.059,-.241),.015)
	_hull([[-.153,.05,.043,rim],[-.103,.121,.101,coat],[-.027,.156,.133,shade],
		[.058,.153,.136,shade],[.145,.118,.096,coat],[.194,.054,.025,rim]],.008)
	# A stepped crown of amber scutes with a dark seam between plates.
	for j in 3:
		var p := Vector3(.0,.143-.022*absf(j-1),-.068+.084*j)
		var slope := Y*.016*(1-j)
		_spot(p,X*.063,Z*.046+slope,mark,.0,6)
		_spot(p+Y*.003,X*.046,Z*.033+slope,coat,.0,6,.007)
		for side: int in [-1,1]:
			var at := p+Vector3(.084*side,-.028,.012)
			var across := X*.041-Y*.029*side
			_spot(at,across,Z*.041+slope,rim,.05,6)
			_spot(at+Y*.003,across*.69,Z*.03+slope,coat,.0,6,.007)
