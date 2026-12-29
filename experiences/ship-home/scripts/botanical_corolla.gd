# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Metres, +Y through the flower. The origin fits over the cut stem.
## Keep the silhouette and all the attachment points when thinning the grids.
enum { SUNBELL, TIDEFLOWER, STARBLOOM }
enum { FIELD, SPECIMEN, INSPECTION }
const PETALS := [6,5,8]
const GREEN := Color("245931")
const RIBS := [-1.,-.43,0.,.43,1.]
const FOLDS := [-1.,-.72,-.29,0.,.29,.72,1.]
const VEINS := [-1.,-.78,-.52,-.3,-.085,0.,.085,.3,.52,.78,1.]
static var _finish: StandardMaterial3D
var surface := SurfaceTool.new()
var offset := 0


static func paint() -> StandardMaterial3D:
	if not _finish:
		_finish = StandardMaterial3D.new()
		_finish.vertex_color_use_as_albedo = true
		_finish.vertex_color_is_srgb = true
		_finish.roughness = .76
		_finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _finish


func build(kind: int, tint: Color, opened: bool, detail: int) -> ArrayMesh:
	offset = 0
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# A surface material keeps the indexed mesh intact through ShipInterior.batch_static.
	surface.set_material(paint())
	var count: int = PETALS[kind]
	var sides: int = [8,12,16][detail]
	_socket(sides)
	for i in count:
		var angle := TAU*i/count
		var ray := Vector3(cos(angle),0.,sin(angle))
		_sepal(ray.rotated(Vector3.UP,-PI/count),opened,detail)
		if opened:
			_petal(kind,i,ray,tint,detail)
		else:
			_fold(kind,i,count,tint,detail)
	if opened: _pollen(sides,detail)
	surface.generate_normals()
	return surface.commit()


func _point(at: Vector3, shade: Color) -> void:
	surface.set_color(shade)
	surface.add_vertex(at)
	offset += 1


func _triangle(a: int, b: int, c: int) -> void:
	surface.add_index(a)
	surface.add_index(b)
	surface.add_index(c)


# A single vertex at each end avoids a row of zero-area triangles at the tips.
func _blade(first: int, steps: int, width: int) -> void:
	var prev := first
	for row in range(1,steps):
		var at := first+1+(row-1)*width
		for j in width-1:
			if row==1:
				_triangle(first,at+j,at+j+1)
			else:
				_triangle(prev+j,at+j,at+j+1)
				_triangle(prev+j,at+j+1,prev+j+1)
		prev = at
	for j in width-1:
		_triangle(prev+j,offset-1,prev+j+1)


func _petal(kind: int, index: int, ray: Vector3, tint: Color, detail: int) -> void:
	var side := ray.cross(Vector3.UP)
	var first := offset
	var steps: int = [5,8,10][detail]
	var lanes: Array = [RIBS,FOLDS,VEINS][detail]
	var throat := Color.from_hsv(tint.h,minf(1.,tint.s*1.31),tint.v*.55)
	var reach := .173+.006*sin(index*3.6)
	if kind==TIDEFLOWER: reach = .157
	if kind==STARBLOOM: reach = .195 if index%2==0 else .163
	_point(ray*.015+Vector3.UP*.016,throat)
	for row in range(1,steps+1):
		var t := float(row)/steps
		var arch := maxf(0.,sin(PI*t))
		var width := 0.
		var rise := .016+.006*t*cos(index*2.7)
		var lobe := 0.
		match kind:
			SUNBELL: # Deep bowl, rounded shoulders and upturned tips.
				width = .054*pow(arch,.61)*(.62+.89*t)
				rise += .016*arch+.086*t*t
			TIDEFLOWER: # Two rolled lips either side of a shallow notch.
				var fan := pow(arch,.48)*(.55+.95*t)
				width = .081*fan
				lobe = .060*fan*fan*t*t*t
				rise += .032*arch+.012*t
			STARBLOOM: # Alternating long and short, sharply keeled rays.
				width = .038*arch*(1.32-.78*t)
				rise += .021*arch+.032*t*t
		var spine := ray*lerpf(.015,reach,t)+Vector3.UP*rise+side*.009*arch
		var shade := throat.lerp(tint,minf(1.,t*1.28)).lightened(.28*t*t)
		if row==steps:
			_point(spine,shade)
			break
		for s: float in lanes:
			var edge := absf(s)
			var at := spine+side*width*s+ray*lobe*s*s
			# The midrib and veins are folds and colour within the petal, never overlays.
			var rib := maxf(0.,1.-edge*4.)
			at.y += arch*(.021*s*s+.006*rib)
			if kind==TIDEFLOWER: at.y += arch*(.018*s-.012*s*s)
			var ink := shade.lightened(.20*edge+.16*arch*rib)
			if detail==INSPECTION:
				var vein := sin(PI*(edge*2.7-t*.65))
				at.y += .003*arch*vein
				ink = ink.darkened(.15*arch*absf(vein)*(1.-rib))
			_point(at,ink)
	_blade(first,steps,lanes.size())


# Neighbouring folds meet at exactly the same longitude. No exposed core or pollen.
func _fold(kind: int, index: int, count: int, tint: Color, detail: int) -> void:
	var first := offset
	var steps: int = [5,6,8][detail]
	var lanes: Array = FOLDS if detail==INSPECTION else RIBS
	var height: float = [.165,.136,.186][kind]
	_point(Vector3.DOWN*.016,tint.darkened(.52))
	for row in range(1,steps):
		var t := float(row)/steps
		var arch := sin(PI*t)
		var width := .061*pow(arch,.74)*(1.16-.34*t)
		if kind==TIDEFLOWER: width = .076*pow(arch,.55)
		if kind==STARBLOOM: width = .052*arch*(1.44-.88*t)
		var shade := tint.darkened(.52*(1.-t)).lightened(.23*t*t)
		for s: float in lanes:
			var turn := fposmod(index-.5*s,float(count))
			var a := TAU*(turn+.24*t)/count
			var ridge := 1.-absf(s)
			var at := Vector3(cos(a),0.,sin(a))*width*(.89+.16*ridge)
			at.y = lerpf(-.016,height,t)
			_point(at,shade.darkened(.20*absf(s)).lightened(.08*ridge))
	_point(Vector3.UP*height,tint.lightened(.23))
	_blade(first,steps,lanes.size())


func _sepal(ray: Vector3, opened: bool, detail: int) -> void:
	var first := offset
	var steps: int = [3,4,5][detail]
	var lanes: Array = RIBS if detail==INSPECTION else [-1.,0.,1.]
	var side := ray.cross(Vector3.UP)
	_point(ray*.012-Vector3.UP*.024,GREEN)
	for row in range(1,steps):
		var t := float(row)/steps
		var arch := sin(PI*t)
		var spine := ray*(.012+.078*t+.016*arch)
		spine.y = -.024+.041*t*t
		if not opened:
			spine += ray*.013*arch
			spine.y += .068*t
		for s: float in lanes:
			var at := spine+side*.024*arch*s+Vector3.UP*.009*arch*s*s
			_point(at,GREEN.lightened(.24*t+.08*absf(s)))
	_point(ray*.09+Vector3.UP*(.017 if opened else .085),GREEN.lightened(.32))
	_blade(first,steps,lanes.size())


# Turn a profile from the lower pole to the upper pole, with a shared seam.
func _ring(base: int, sides: int, center: Vector3, radius: float, shade: Color) -> void:
	var start := offset
	for j in sides:
		var a := TAU*j/sides
		_point(center+Vector3(cos(a),0.,sin(a))*radius,shade)
	_band(base,start,sides)


func _band(base: int, start: int, sides: int) -> void:
	for j in sides:
		var a := start+j
		var b := start+(j+1)%sides
		if start==base+1:
			_triangle(base,b,a)
		else:
			_triangle(a-sides,b-sides,b)
			_triangle(a-sides,b,a)


func _cap(sides: int, center: Vector3, shade: Color) -> void:
	var start := offset-sides
	_point(center,shade)
	for j in sides:
		_triangle(start+j,start+(j+1)%sides,offset-1)


# The five points left on the stalk follow the inspection calyx. This part
# joins the plain green stem batch, so it carries neither paint nor a material.
func cut_calyx() -> ArrayMesh:
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.add_vertex(Vector3.DOWN*.029)
	for band in 3:
		for j in 10:
			var a := TAU*j/10.
			var ray := Vector3(cos(a),0.,sin(a))
			var at := ray*.032-Vector3.UP*.004
			if band==1:
				at = ray*.073+Vector3.UP*.045 if j%2==0 else ray*.036+Vector3.UP*.012
			elif band==2:
				at = ray*.024+Vector3.UP*.023
			surface.add_vertex(at)
		_band(0,1+band*10,10)
	surface.add_vertex(Vector3.UP*.017)
	for j in 10: _triangle(21+j,21+(j+1)%10,31)
	surface.generate_normals()
	return surface.commit()


func _socket(sides: int) -> void:
	var base := offset
	_point(Vector3.DOWN*.042,GREEN)
	_ring(base,sides,Vector3.DOWN*.03,.021,GREEN)
	_ring(base,sides,Vector3.DOWN*.006,.04,GREEN.lightened(.11))
	_ring(base,sides,Vector3.UP*.01,.043,GREEN.lightened(.23))
	_cap(sides,Vector3.UP*.028,GREEN.lightened(.13))


func _pollen(sides: int, detail: int) -> void:
	var base := offset
	_point(Vector3.UP*.008,Color("843619"))
	_ring(base,sides,Vector3.UP*.027,.041,Color("9e3e11"))
	_ring(base,sides,Vector3.UP*.052,.052,Color("c46118"))
	_ring(base,sides,Vector3.UP*.069,.046,Color("f8b33e"))
	_ring(base,sides,Vector3.UP*.083,.029,Color("ffcf44"))
	_cap(sides,Vector3.UP*.088,Color("ffe072"))
	# Seat every grain in the cushion, even at the highest point of the wreath.
	if detail==INSPECTION:
		for j in 10:
			var a := TAU*j/10.
			_grain(Vector3(.036*cos(a),.082+.004*sin(j*2.4),.036*sin(a)),.011,.017,Color("ffcf44"),detail)
	var count := 3 if detail==FIELD else 4
	for j in count:
		var a := TAU*j/count
		_grain(Vector3(.016*cos(a),.095,.016*sin(a)),.012,.014,Color("fff0a4"),detail)


func _grain(center: Vector3, radius: float, height: float, shade: Color, detail: int) -> void:
	var base := offset
	var sides: int = [5,6,8][detail]
	_point(center-Vector3.UP*height,shade.darkened(.23))
	for row in range(1,detail+2):
		var a := PI*row/(detail+2)
		_ring(base,sides,center-Vector3.UP*height*cos(a),radius*sin(a),shade)
	_cap(sides,center+Vector3.UP*height,shade.lightened(.26))
