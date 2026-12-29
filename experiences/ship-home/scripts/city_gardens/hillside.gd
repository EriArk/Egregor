# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Long bent grass on banks. Pick bands across the surveyed triangles,
## then grow a run of younger plants beside each mature clump. Shares
## wind, colour controls, density and shade with the short town lawns.
const Land = preload("survey.gd")
const Sward = preload("sward.gd")
const Y := Vector3.UP
const CELL := 39.
const LIMIT := 7820
const BUDGET := 168
const BLADES := 9
var count := 0
var cells := {}
var pieces: Array[Array] = []
var _rng := RandomNumberGenerator.new()
var _root: Node3D
var _batch: ArrayMesh

# Worker thread. Use an independent seed so changes in lawn density cannot
# move the tree clusters, masonry, shoreline accents or any solid object.
func sow(faces: PackedVector3Array, land: Land, tile: int, portions: int) -> void:
	_rng.seed = tile+10531
	var candidates := PackedInt32Array()
	for i in range(0,faces.size(),3):
		var a := faces[i]
		if a.y < .1:
			continue
		var normal := (faces[i+2]-a).cross(faces[i+1]-a)
		if normal.y <= .01 or normal.y*normal.y < .39*normal.length_squared():
			continue
		var p := Land.xz(a)
		if Land.CENTRE.has_point(p) or p.length_squared()<58.*58.:
			continue
		candidates.append(i)
	# The polar mesh has bigger triangles on the coast. Select seed patches
	# by horizontal area in shuffled order, not by ring or mesh vertex.
	for j in range(candidates.size()-1,-1,-1):
		var k := _rng.randi_range(0,j)
		var i := candidates[k]
		candidates[k] = candidates[j]
		var a := faces[i]
		var b := faces[i+1]-a
		var c := faces[i+2]-a
		var normal := c.cross(b)
		var batches := mini(5,floori(normal.y*.011 + _rng.randf()))
		if batches == 0:
			continue
		normal = normal.normalized()
		for m in batches:
			_patch(a,b,c,normal,land)
			if count >= LIMIT:
				break
		if count >= LIMIT:
			break
	Sward.mix_rows(cells,_rng)
	var loads := PackedInt32Array()
	loads.resize(portions)
	for j in portions:
		pieces.append([])
	for rows: Array in cells.values():
		var slot := 0
		for j in range(1,portions):
			if loads[j] < loads[slot]:
				slot = j
		pieces[slot].append(rows)
		loads[slot] += rows.size()
	cells.clear()

func _patch(a: Vector3,b: Vector3,c: Vector3,n: Vector3,land: Land) -> void:
	var q := sqrt(_rng.randf())
	var s := _rng.randf()*q
	var anchor := a+b*s+c*(q-s)
	if anchor.y<.06 or not land.open(Land.xz(anchor),.8):
		return
	var rise := smoothstep(3.,18.,anchor.y)
	var swirl := .53*sin(anchor.x*.145+anchor.z*.079+.46*anchor.y)
	swirl += .47*sin(anchor.z*.28-anchor.x*.042+1.41*sin(.125*anchor.x))
	if swirl < .16-.49*rise:
		return
	var dry := clampf(.38+.31*swirl+.25*rise-.24*n.z+.16*n.x,.0,1.)
	var shade := Color("4b8260").lerp(Color("cebc64"),dry)
	var base := _rng.randf_range(.31,.64)+.18*rise
	var edge := maxf(b.length(),c.length())
	var width := minf(1.,5.7/maxf(1.,edge))
	var lean := n.x*.96 + .29*sin(anchor.z*.09)
	for j in mini(_rng.randi_range(5,13),LIMIT-count):
		var scale := 0. if j==0 else width*sqrt(_rng.randf())
		var r := sqrt(_rng.randf())
		var t := _rng.randf()*r
		var p := anchor.lerp(a+b*t+c*(r-t),scale)
		if p.y<.11 or not land.open(Land.xz(p),.78):
			continue
		var key := Vector2i((Land.xz(p)/CELL).floor())
		if cells.has(key) and cells[key].size() >= BUDGET:
			continue
		var yaw := lean+_rng.randf_range(-.93,.93)
		var size := base*(1.19-.53*scale)*_rng.randf_range(.71,1.16)
		var colour := shade.lerp(Color("b0d57e"),_rng.randf_range(.015,.32))
		Sward.sow(cells,p,n,_rng.randf_range(.87,1.48),size,yaw,colour,CELL)
		count += 1

func _mesh() -> ArrayMesh:
	var pen := SurfaceTool.new()
	pen.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in BLADES:
		var ray := Vector3.FORWARD.rotated(Y,i*2.39996)
		var base := ray*(.07+.315*sqrt(float(i)/BLADES))-Y*.147
		var wide := ray.cross(Y).rotated(Y,.61*sin(i*4.59))*(.056+.023*cos(i*1.379))
		var end := base+ray*(.16+.067*sin(1.66*i))+Vector3(.17,1.06+.259*cos(i*1.73),.13)
		pen.set_color(Color("c7e6b3").lerp(Color.WHITE,(i%4)*.31))
		pen.set_normal((Y*.74+ray).normalized())
		pen.set_uv(Vector2(-1.,0.))
		pen.add_vertex(base-wide)
		pen.add_vertex(base+wide)
		pen.set_uv(Vector2(-1.,1.))
		pen.add_vertex(end)
	var mesh := pen.commit()
	mesh.resource_name = "Windward oat grass"
	return mesh

func upload(parent: Node3D, slot: int, ink: ShaderMaterial, uv_scale: float) -> void:
	if pieces.is_empty() or pieces[slot].is_empty():
		return
	if not _batch:
		_batch = _mesh()
		_root = Node3D.new()
		_root.name = "SlopeMeadows"
		parent.add_child(_root)
	for rows: Array in pieces[slot]:
		Sward.draw(_root,rows,ink,uv_scale,_batch)
	pieces[slot].clear()
