# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Offline lofts in shore metres. Local X follows strike, +Z faces the beach.
## Vertex colour channels carry hard bed, cap, mineral and cavity weights.
const ROCK := Color(0,0,0,0)
const HARD := Color(.91,0,0,0)
const GRASS := Color(.04,.96,0,0)
const ORE := Color(.09,0,.91,0)
const SHADE := Color(0,0,0,.88)
const MUD := Color(.12,.17,0,.37)
const CRUST := Color(.44,.19,.28,0)
const PAINT := [ROCK,HARD,GRASS,ORE,SHADE,MUD,CRUST]
var vertices := PackedVector3Array()
var pigment := PackedColorArray()
var uv := PackedVector2Array()
var tags := PackedVector2Array()
var close := PackedInt32Array()
var remote := PackedInt32Array()
var rng := RandomNumberGenerator.new()
var reach := .0

func _put(p: Vector3, colour: Color, tint: float, light: float, tag:=Vector2.ZERO) -> int:
	var i := vertices.size()
	vertices.append(p)
	pigment.append(colour)
	uv.append(Vector2(tint, light))
	tags.append(tag)
	reach = maxf(reach, Vector2(p.x,p.z).length())
	return i

func _belt(a: int, b: int, n: int, list: PackedInt32Array) -> void:
	for j in n:
		var k := (j+1)%n
		list.append_array(PackedInt32Array([a+j,a+k,b+j, b+j,a+k,b+k]))

func _fan(start: int, middle: int, n: int) -> void:
	for j in n:
		var face := PackedInt32Array([start+j,start+(j+1)%n,middle])
		close.append_array(face)
		remote.append_array(face)

# The same polygon cut as the stem. The low outside edge intersects the
# opaque ocean, leaving separate scallops at the tips of a breaking wave.
func _wash(path: PackedVector3Array, centre: Vector3, scale: float) -> void:
	var base := vertices.size()
	var n := path.size()
	for j in n:
		var p := path[j]
		p.y = .036
		_put(p.lerp(centre,.12), ROCK, .0, .0, Vector2(2,0))
	for j in n:
		var p := path[j]
		var d := p-centre
		d.y = .0
		p += d.normalized()*rng.randf_range(.23,.95)*scale
		p.y = rng.randf_range(-.078,.027)
		_put(p, ROCK, 1., rng.randf(), Vector2(2,1))
	_belt(base,base+n,n,close)

# Bed section rows are [height fraction, radius, paint, light].
# A negative radius marks a close-only bevel or split in the rock.
func stack(x: float, z: float, h: float, rx: float, rz: float, beds: Array,
		lean:=Vector2.ZERO, dip:=.0, n:=8, turn:=.0, wear:=.12, sedge:=0) -> void:
	var middle := Vector3(x,0,z)
	var outline := PackedVector2Array()
	var bevel := PackedFloat32Array()
	var lip := PackedVector3Array()
	var hue := rng.randf()
	var phase := rng.randf()*TAU
	for j in n:
		var angle := TAU*(j+rng.randf_range(-wear,wear))/n
		var p := Vector2.from_angle(angle)*(1.+rng.randf_range(-wear,wear))
		outline.append((p*Vector2(rx,rz)).rotated(turn))
		bevel.append(p.x*dip + wear*(.38*sin(2.*angle+phase)+rng.randf_range(-.32,.32)))
	var prev := -1
	var distant := -1
	var crown := PackedVector3Array()
	for row: Array in beds:
		var t: float = row[0]
		var r := absf(row[1])
		var start := vertices.size()
		for j in n:
			var d := outline[j]*r
			if t>0.:
				d *= 1.+wear*.39*sin(phase+t*11.+j*1.74)
				d += lean*t
			var y := -1. if t<0. else h*t
			if t>0.:
				y += h*bevel[j]*minf(1.,t*1.25)
			var p := middle+Vector3(d.x,y,d.y)
			_put(p, PAINT[row[2]], hue, row[3], Vector2(0,-1 if t<0. else 0))
			if t==0.: lip.append(p)
			if row==beds.back(): crown.append(p)
		if prev>=0: _belt(prev,start,n,close)
		if row[1]>0.:
			if distant>=0: _belt(distant,start,n,remote)
			distant = start
		prev = start
	var top := middle+Vector3(lean.x,h*1.019,lean.y)
	var summit := _put(top,PAINT[beds.back()[2]],hue,1.)
	_fan(prev,summit,n)
	if rx+rz>=1.5:
		_wash(lip,middle,clampf((rx+rz)*.18,.38,1.3))
	for j in sedge:
		var k := rng.randi_range(0,n-1)
		# Barycentric roots on the actual top fan.
		var root := top.lerp(crown[k].lerp(crown[(k+1)%n],rng.randf()),sqrt(rng.randf())*.91)
		_tuft(root, rng.randf_range(.42,1.44), j%3==0)

func _tuft(p: Vector3, length: float, tall: bool) -> void:
	for j in 7:
		var d := Vector3.RIGHT.rotated(Vector3.UP,j*2.39996)
		var bend := Vector3(.36,0,.11)+d*(.055*j)
		var b := p+d*.07-Vector3.UP*.06
		var w := d.cross(Vector3.UP)*(.052+.006*j)
		var mid := p+(.47*Vector3.UP+bend*.28)*length
		var end := p+((1.-.078*j)*Vector3.UP+bend)*length
		var seed := rng.randf()
		var start := _put(b-w,MUD,seed,.63,Vector2(1,0))
		_put(b+w,MUD,seed,.63,Vector2(1,0))
		_put(mid-w*.65,GRASS,seed,.98,Vector2(1,.32))
		_put(mid+w*.65,GRASS,seed,.98,Vector2(1,.32))
		_put(end,HARD if j==0 and tall else GRASS,seed,1.14,Vector2(1,1))
		close.append_array(PackedInt32Array([start,start+1,start+2,start+2,start+1,start+3,start+2,start+3,start+4]))
		if j<3: remote.append_array(PackedInt32Array([start,start+1,start+4]))

# A single continuous vault. Each station specifies its x, intrados height,
# broken skyline, half-thickness and sideways offset. The ends key into rock.
func bridge(stations: Array, cap: int, stone:=0, seam:=1) -> void:
	var prev := -1
	var last := -1
	var hue := rng.randf()
	for row: Array in stations:
		var x: float = row[0]
		var y: float = row[1]
		var roof: float = row[2]
		var r: float = row[3]
		var z: float = row[4]
		var start := vertices.size()
		# Clockwise cross-section in the vertical plane, with dark salt
		# recesses and a narrow hard bed running all the way round the arch.
		for point in [[.0,-.51,4,.56],[.15,-.91,5,.75],[.64,-1.,stone,.89],
				[.87,-.93,seam,1.],[.98,-.74,cap,.98],[1.,-.07,cap,1.],
				[.96,.79,cap,1.],[.84,1.,seam,.98],[.76,.975,stone,.88],
				[.27,1.04,stone,.92],[.12,.86,5,.71],[.0,.48,4,.55]]:
			var p := Vector3(x,lerpf(y,roof,point[0]),z+r*point[1])
			_put(p,PAINT[point[2]],hue,point[3])
		if prev>=0: _belt(prev,start,12,close)
		if row.size()==5:
			if last>=0: _belt(last,start,12,remote)
			last=start
		prev=start
	# End faces remain buried even where a weathered pier tapers.
	for end in [prev,prev-12*(stations.size()-1)]:
		var centre := _put((vertices[end]+vertices[end+5])*.5,ROCK,hue,.8)
		_fan(end,centre,12)

func finish(label: String) -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = vertices
	data[Mesh.ARRAY_COLOR] = pigment
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = tags
	data[Mesh.ARRAY_INDEX] = close
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{.205:remote})
	mesh.resource_name = "Scree / "+label
	mesh.set_meta(&"reach",reach)
	mesh.set_meta(&"far_faces",remote.size()/3)
	return mesh
