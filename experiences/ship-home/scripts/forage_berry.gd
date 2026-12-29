# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One indexed surface for the whole rosette, in metres. A stand-alone fruit
## can also grow from a branch. The socket is the pole facing the stalk.
const Cuticle := preload("forage_cuticle.gd")
const SIDES := 12
# Axial and radial fractions from socket to lip. The last ring turns back
# into the eye. Keep the same shoulders when thinning the rings at distance.
const SKIN := {
	"orchard": [[.04,.42],[.15,.74],[.34,.94],[.55,1.],[.76,.93],[.92,.71],[1.,.41],[.98,.19]],
	"autumn":  [[.04,.42],[.15,.81],[.31,1.],[.54,.91],[.75,.63],[.91,.52],[1.,.32],[.98,.15]],
	"steppe":  [[.05,.49],[.17,.82],[.34,.96],[.52,1.],[.74,.95],[.91,.79],[1.,.49],[.98,.22]],
	"reed":    [[.05,.52],[.18,.84],[.36,.99],[.57,.98],[.78,.84],[.92,.59],[1.,.31],[.98,.15]],
	"fen":     [[.06,.29],[.22,.48],[.39,.79],[.57,.98],[.75,1.],[.91,.83],[1.,.51],[.98,.25]],
	"prism":   [[.06,.49],[.21,.86],[.39,1.],[.57,.92],[.75,.72],[.89,.44],[1.,.24],[.98,.13]],
	"ember":   [[.04,.40],[.15,.77],[.32,.99],[.51,.97],[.69,.79],[.88,.48],[1.,.30],[.98,.14]],
	"canopy":  [[.04,.32],[.19,.62],[.38,.91],[.61,1.],[.81,.89],[.94,.69],[1.,.36],[.98,.17]]}
# The reef has an open, scalloped mouth with a rolled return and a deep
# coloured throat. No fruit, star or leafy sepals on the filter feeders.
const CUP := [[.07,.38],[.24,.56],[.48,.63],[.69,.74],[.85,.93],[.97,1.],[1.,.83],[.86,.61]]
const STALK_T := [0.,.43,.83,1.]
const STALK_R := [1.5,1.,.78,1.15]
var points := PackedVector3Array()
var normals := PackedVector3Array()
var colours := PackedColorArray()
var uv := PackedVector2Array()
var near := PackedInt32Array()
var far := PackedInt32Array()
static var _wax: StandardMaterial3D
static var _wax_lock := Mutex.new()


func vertex(p: Vector3, colour: Color, texel := Vector2.ZERO) -> void:
	points.append(p)
	colours.append(colour)
	uv.append(texel)
	normals.append(Vector3.ZERO)


# Godot uses clockwise fronts. Accumulate only the close model's normals.
# Even on a two-sided material the lit side of each blade must face up.
func _tri(a: int, b: int, c: int, distant: bool) -> void:
	if distant:
		far.append(a)
		far.append(b)
		far.append(c)
		return
	near.append(a)
	near.append(b)
	near.append(c)
	var n := (points[c]-points[a]).cross(points[b]-points[a]).normalized()
	normals[a] += n
	normals[b] += n
	normals[c] += n


# A single tip at either end, with left margin, midrib, right margin per row.
func blade(start: int, rows: int, distant := false) -> void:
	var prev := start
	for i in rows:
		if distant and i%2 == 0:
			continue
		var at := start+1+i*3
		for j in 2:
			if prev == start:
				_tri(start,at+j,at+j+1,distant)
			else:
				_tri(prev+j,at+j,at+j+1,distant)
				_tri(prev+j,at+j+1,prev+j+1,distant)
		prev = at
	var tip := start+1+rows*3
	_tri(prev,tip,prev+1,distant)
	_tri(prev+1,tip,prev+2,distant)


func _band(a: int, b: int, count: int, stride: int, distant: bool) -> void:
	for j in range(0,count,stride):
		var k := (j+stride)%count
		_tri(a+j,b+j,b+k,distant)
		_tri(a+j,b+k,a+k,distant)


# Four sections. Both ends disappear inside the host and the skin.
func stalk(root: Vector3, socket: Vector3, axis: Vector3, out: Vector3, leaf: Color, sea: bool) -> void:
	var first := points.size()
	var side := axis.cross(out).normalized()
	var breadth := .012 if sea else .006
	var reach := socket-root
	for i in 4:
		var t: float = STALK_T[i]
		var center := root.lerp(socket,t)-out*(.012*sin(PI*t))
		var along := (reach-out*(.012*PI*cos(PI*t))).normalized()
		if i == 3:
			center = socket+axis*.014
			along = axis
		var r: float = breadth*STALK_R[i]
		var front := side.cross(along)
		for j in 4:
			var angle := TAU*j/4.+.36
			var radial := front*cos(angle)+side*sin(angle)
			vertex(center+radial*r,leaf.darkened(.39-.28*t+.08*sin(angle)))
		if i:
			_band(first+(i-1)*4,first+i*4,4,1,false)
	_band(first,first+8,4,1,true)
	_band(first+8,first+12,4,1,true)


func _coat(base: int, sea: bool, distant: bool) -> void:
	var stride := 2 if distant else 1
	var prev := base
	for i in 8:
		if distant and i not in [1,3,5,6] and not (sea and i == 7):
			continue
		var at := base+1+SIDES*i
		if prev == base:
			for j in range(0,SIDES,stride):
				_tri(base,at+j,at+(j+stride)%SIDES,distant)
		else:
			_band(prev,at,SIDES,stride,distant)
		prev = at
	for j in range(0,SIDES,stride):
		_tri(base+1+SIDES*8,prev+(j+stride)%SIDES,prev+j,distant)


# Grow the folded star from inside the depression, with a smaller dried
# corolla at the blossom end. The green sepals cup the underside.
func _star(pole: Vector3, up: Vector3, front: Vector3, radius: float, height: float,
		dye: Color, blossom: bool) -> void:
	var count := 4 if blossom else 5
	var span := radius*(.41 if blossom else .95)
	var lift := height*(.102 if blossom else .009)
	for i in count:
		var d := front.rotated(up,TAU*i/count)
		var side := d.cross(up)
		var knee := pole+d*(.56*span)+up*lift
		var curl := height*((.144 if blossom else -.11)+.021*cos(i*2.5))
		var start := points.size()
		vertex(pole-up*span*.19,dye.darkened(.48))
		vertex(knee-side*span*.21,dye.darkened(.18))
		vertex(knee+up*span*.10,dye.lightened(.22))
		vertex(knee+side*span*.21,dye.darkened(.09))
		vertex(pole+d*span+up*curl,dye.lightened(.35))
		blade(start,1)


func polyp(socket: Vector3, axis: Vector3, out: Vector3, radius: float, height: float,
		lip: Color, throat: Color, phase: float) -> void:
	var side := axis.cross(out).normalized()
	var front := side.cross(axis)
	var base := points.size()
	var bend := side*radius*.19*sin(phase+1.)
	vertex(socket,throat.darkened(.32))
	for i in CUP.size():
		var t: float = CUP[i][0]
		var r: float = CUP[i][1]
		var center := socket+axis*height*t+bend*smoothstep(0.,.9,t)
		for j in SIDES:
			var a := j*TAU/SIDES
			var fold := cos(4.*a+phase)
			var ray := front*cos(a+t*.13)+side*sin(a+t*.13)
			var swell := 1.+.092*fold+.032*cos(2.*a+.4*phase)
			var wave := fold*smoothstep(.58,.91,t)*.080
			var dye := throat.lerp(lip,smoothstep(.03,.86,t+.13*fold))
			if i >= 5:
				dye = lip.lightened(.36+.18*fold) if i < 7 else throat.lerp(lip,.35)
			vertex(center+ray*(r*radius*swell)+axis*(wave*height),dye)
	vertex(socket+axis*height*.55+bend,throat.darkened(.55))
	_coat(base,true,false)
	_coat(base,true,true)


func fruit(kind: String, socket: Vector3, axis: Vector3, out: Vector3, radius: float,
		height: float, berry: Color, blush: Color, leaf: Color, phase: float) -> void:
	var rows: Array = SKIN[kind]
	var side := axis.cross(out).normalized()
	var front := side.cross(axis)
	var base := points.size()
	var ribs := 4 if kind in ["ember","steppe"] else 3
	var relief := .092 if kind in ["ember","fen","prism"] else .037
	var twist := .49 if kind in ["reed","ember"] else .13
	var bend := side*radius*.083*sin(phase+1.)
	var eye := socket+axis*height*.93+bend
	var shadow := blush.lerp(berry,.16).darkened(.35)
	# Keep a painted cheek facing out. Move it in pairs of sectors so the
	# far mesh, which skips odd vertices, still hits both ends of the panel.
	var offset := 4+2*roundi(phase*SIDES/(2.*TAU))
	vertex(socket,shadow,Cuticle.SOCKET)
	for i in rows.size():
		var t: float = rows[i][0]
		var r: float = rows[i][1]
		var center := socket+axis*height*t+bend*smoothstep(0.,.9,t)
		for j in SIDES:
			var a := j*TAU/SIDES
			var ridge := cos(ribs*a+phase)
			var angle := a+t*twist
			var ray := front*cos(angle)+side*sin(angle)
			var swell := 1.+relief*ridge+.032*cos(2.*a+.4*phase)
			var lift := ridge*smoothstep(.58,.91,t)*.014
			var cheek := .5+.5*cos(angle+phase)
			var skin := blush.lerp(berry,smoothstep(.02,.72,t+.14*cheek+.06*ridge))
			skin = skin.darkened(.12*(1.-cheek)+.065*(1.-ridge))
			# A soft wax bloom on one cheek under the moving material highlight.
			var glint := pow(maxf(0.,cos(angle+phase-.42)),9.)*exp(-52.*(t-.72)*(t-.72))
			skin = skin.lightened(.41*glint)
			if i == 7:
				skin = skin.lerp(shadow,.49)
			var turn := float(posmod(j+offset,SIDES))/SIDES
			vertex(center+ray*(r*radius*swell)+axis*(lift*height),skin,Cuticle.cheek(i,r,turn))
	vertex(eye,shadow,Cuticle.EYE)
	_coat(base,false,false)
	_coat(base,false,true)
	_star(socket,-axis,front,radius,height,leaf,false)
	_star(eye,axis,front,radius,height,blush.darkened(.36),true)


static func _material() -> StandardMaterial3D:
	_wax_lock.lock()
	var first := _wax == null
	if first:
		_wax = StandardMaterial3D.new()
		_wax.vertex_color_use_as_albedo = true
		_wax.vertex_color_is_srgb = true
		_wax.roughness = .51
		_wax.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wax_lock.unlock()
	# A worker can return the original vertex-colour material immediately.
	# Only its first owner schedules the shared texture on the main thread.
	if first:
		if OS.get_thread_caller_id() == OS.get_main_thread_id():
			Cuticle.coat(_wax)
		else:
			Cuticle.coat.call_deferred(_wax)
	return _wax


func mesh() -> ArrayMesh:
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colours
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = near
	var model := ArrayMesh.new()
	model.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.007:far})
	model.surface_set_material(0,_material())
	return model
