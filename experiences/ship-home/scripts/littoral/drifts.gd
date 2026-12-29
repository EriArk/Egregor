# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Coordinates are in island metres. Reserve even the future district
## so a quay upgrade never has to move a raft or repeat the survey.
const Waterline := preload("waterline.gd")
const Village := preload("../districts/survey.gd")
const Lookout := preload("../overlook/site.gd")
const Coast := Waterline.Coast
const CELL := Waterline.CELL
# Mean spacing along the bank, clump size, satellite count.
const GROWTH := {
	"reed": [5.9,1.25,5], "fen": [6.8,1.48,5], "prism": [8.4,1.19,3],
	"orchard": [9.6,.86,4], "autumn": [7.2,.94,5], "steppe": [12.,1.22,2],
	"ember": [8.7,1.27,4],
}
const RADIUS := .64 # Includes wind excursion and the raised tips.
const SPAN := 2.1

class Piece:
	var pose: Transform3D
	var dye: Color
	var rank: float

var anchors: Dictionary[Vector2i,PackedVector4Array] = {}
var _occupied: Dictionary[Vector2i,PackedVector3Array] = {}
var _edge: Waterline
var _recipe: Array
var _seed: int
var _wetland: bool
var _mineral: bool

static func _reserve(group: Dictionary, p: Vector2, radius: float, margin: float) -> void:
	var size := Vector2.ONE*(radius+margin)
	var lo := Vector2i(((p-size)/CELL).floor())
	var hi := Vector2i(((p+size)/CELL).floor())
	for x in range(lo.x, hi.x+1):
		for z in range(lo.y, hi.y+1):
			var cell := Vector2i(x,z)
			if not group.has(cell):
				group[cell] = PackedVector3Array()
			group[cell].append(Vector3(p.x,p.y,radius))

static func _clear(group: Dictionary, p: Vector2, radius: float) -> bool:
	var cell := Vector2i((p/CELL).floor())
	if group.has(cell):
		for circle: Vector3 in group[cell]:
			if p.distance_squared_to(Vector2(circle.x,circle.y)) < (radius+circle.z)*(radius+circle.z):
				return false
	return true

func survey(field, edge: Waterline) -> void:
	_edge = edge
	_recipe = GROWTH[field.climate.id]
	_seed = field.climate.tile_seed+71243
	_wetland = field.climate.id in ["fen","reed"]
	_mineral = field.climate.id in ["ember","steppe","prism"]
	for foot: Vector3 in field.terrain.get_meta(&"biome_footprints",PackedVector3Array()):
		_reserve(_occupied,Vector2(foot.x,foot.y),foot.z,1.1)
	# Preserve the pink blooms already on sheltered orchard and delta
	# banks. Their poses stay in the complete, untrimmed island batch.
	var lilies := field.child.get_node_or_null("Lilies0") as MultiMeshInstance3D
	if lilies:
		for i in lilies.multimesh.instance_count:
			var pose := lilies.multimesh.get_instance_transform(i)
			var p := Vector2(pose.origin.x,pose.origin.z)
			_reserve(_occupied,p,.61*pose.basis.x.length(),1.1)
	# Independent local seed. Draw the growth sites once, develop only
	# those near the eye. A change in detail never changes their order.
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var taken := {}
	for i in edge.points.size():
		var p := edge.points[i]
		var d := edge.ends[i]-p
		var length := d.length()
		var along := d.normalized()
		var out := along.orthogonal()
		var push: float = field.climate.weather.axis.dot(out)
		var span: float = _recipe[0]*(1.+.28*push)
		var s := rng.randf()*span
		while s < length:
			var at := p+along*s+out*rng.randf_range(1.14,3.33)
			if _clear(taken,at,SPAN):
				_reserve(taken,at,SPAN,SPAN)
				var cell := Vector2i((at/CELL).floor())
				if not anchors.has(cell):
					anchors[cell] = PackedVector4Array()
				anchors[cell].append(Vector4(at.x,at.y,along.angle(),i))
			s += span*rng.randf_range(.71,1.68)

func clear(at: Vector2, radius: float) -> bool:
	var local := at-Coast.PAD_FROM_CENTER
	return not Coast.GRADE.grow(radius).has_point(local) \
			and not Village.reserved(at,radius+.84) and not Lookout.reserved(local,radius) \
			and _clear(_occupied,at,radius) and _edge.afloat(at,radius)

func grow(cell: Vector2i) -> Array[Piece]:
	var pieces: Array[Piece] = []
	var rng := RandomNumberGenerator.new()
	for pin in anchors[cell]:
		var root := Vector2(pin.x,pin.y)
		rng.seed = _seed+int(pin.w)*1949+hash(root)
		var scale: float = _recipe[1]*rng.randf_range(.74,1.06)
		var total := rng.randi_range(1,_recipe[2])
		var angle := pin.z+rng.randf_range(-.37,.37)
		var origin := _edge.points[int(pin.w)]
		var normal := Vector2.from_angle(pin.z).orthogonal()
		var shade := rng.randf()
		var primary := 0 if rng.randf()<.53 else rng.randi_range(1,3)
		var winding := rng.randf_range(1.81,2.76)
		var used := PackedVector3Array()
		for j in total+1:
			var at := root
			var size := scale
			var variant := primary
			if j:
				size *= rng.randf_range(.34,.72)
				var axis := Vector2.from_angle(angle+(j-1)*winding)
				var radius := minf(SPAN-RADIUS*size,rng.randf_range(.87,1.72))
				at += axis*radius
				variant = rng.randi_range(1 if _wetland else 0,3)
			var r := RADIUS*size
			if not clear(at,r):
				continue
			var free := true
			for mark in used:
				if at.distance_squared_to(Vector2(mark.x,mark.y)) < (mark.z+r)*(mark.z+r):
					free = false
					break
			if not free:
				continue
			used.append(Vector3(at.x,at.y,r))
			var piece := Piece.new()
			# Keep the same centres and RNG sequence. Long pieces lie
			# roughly along the bank, with more scatter on the small chips.
			# Positive yaw in 3D turns toward negative Z.
			var turn := rng.randf_range(-PI,PI)
			var yaw := angle+turn
			if _mineral:
				yaw = -angle+(PI if turn<0. else 0.)+(absf(turn)-PI*.5)*(.58 if j else .32)
			elif _wetland:
				yaw = -angle+PI*.5+turn*.77
			var basis := Basis(Vector3.UP,yaw).scaled(Vector3.ONE*size)
			piece.pose = Transform3D(basis,Vector3(at.x,0.,at.y))
			# The farther chips sit darker and deeper in the wash.
			var exposed := smoothstep(.71,3.88,(at-origin).dot(normal))
			var colour := shade*.67+rng.randf()*.33
			var phase := rng.randf()
			var high := lerpf(rng.randf(),1.-exposed,.67 if _mineral else .24)
			piece.dye = Color((variant+.5)*.25,colour,phase,high)
			piece.rank = rng.randf_range(.0,.26) if j==0 else rng.randf_range(.17,1.)
			pieces.append(piece)
	return pieces
