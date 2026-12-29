# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Curling wisps at the two vents and over the warm food. The short amber
## stream and soft contact shadows share the transparent geometry.
const STEPS := 18

static func _contacts(hob: Vector3, buffet: Vector3, table: Vector3,
		vertex: PackedVector3Array, tex: PackedVector2Array, dye: PackedColorArray,
		faces: PackedInt32Array) -> void:
	# Footprints sit just above each receiver, including the raised runner,
	# plate wells and tiered stand. Build once, before the lighter ribbons.
	var spots := [
		[hob+Vector3(.014,.0016,-.01), .242,.234,.63],
		[table+Vector3(0.,.016,0.), .391,.226,.51],
		[table+Vector3(-.589,.016,-.098), .196,.151,.46],
		[table+Vector3(-.589,.016,.194), .11,.081,.49],
		[table+Vector3(.611,.016,-.117), .119,.105,.49],
		[table+Vector3(.55,.016,.063), .091,.091,.47],
		[table+Vector3(.661,.016,.167), .091,.083,.47],
		[table+Vector3(0.,.139,0.), .143,.109,.48],
		[table+Vector3(0.,.221,0.), .106,.096,.39]
	]
	for s in [-1,1]:
		spots.append([table+Vector3(.964*s,.016,0.), .175,.175,.58])
		spots.append([table+Vector3(.092 if s<0 else 0.,.0085,.478*s), .152,.152,.57])
	for i in 6:
		var a := i*TAU/6.
		spots.append([table+Vector3(.273*cos(a),.139,.149*sin(a)), .106,.084,.46])
	for s in [-1,0,1]:
		var tray := buffet+Vector3(0.,.0016,.696*s)
		spots.append([tray+Vector3(.113,0.,0.), .174,.269,.52])
		spots.append([tray+Vector3(-.218,0.,0.), .116,.221,.48])
		spots.append([tray+Vector3(-.216,.022,-.039), .078,.092,.4])
		spots.append([tray+Vector3(-.223,.022,.096), .048,.058,.36])
	for spot: Array in spots:
		var first := vertex.size()
		var center: Vector3 = spot[0]
		for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]:
			vertex.append(center+Vector3(spot[1]*(corner.x*2.-1.),0.,spot[2]*(corner.y*2.-1.)))
			tex.append(corner)
			dye.append(Color(5./8.,0.,spot[3],1.))
		faces.append_array(PackedInt32Array([first,first+1,first+2,first,first+2,first+3]))


static func make(hob: Vector3, angle: float, buffet: Vector3, table: Vector3) -> ArrayMesh:
	var spout := hob+Vector3(-.357,.357,.038).rotated(Vector3.UP,angle)
	var vent := hob+Vector3(.089,.398,.048).rotated(Vector3.UP,angle)
	var meal := table+Vector3(.0,.322,.0)
	var bowl := table+Vector3(-.589,.092,.208)
	var vertex := PackedVector3Array()
	var tex := PackedVector2Array()
	var dye := PackedColorArray()
	var faces := PackedInt32Array()
	_contacts(hob,buffet,table,vertex,tex,dye,faces)
	for stream in 10:
		var emitter := 0
		var base := spout
		if stream >= 3:
			emitter = 1
			base = vent
		if stream >= 5:
			emitter = 2
			base = meal+Vector3(.158*(stream-6),-.056*absf(stream-6),.047)
		if stream == 8:
			emitter = 3
			base = bowl
		if stream == 9:
			emitter = 4
			base = table+Vector3(-.589,.207,.092)
		var start := vertex.size()
		for row in STEPS+1:
			var t := float(row)/STEPS
			for side in 2:
				vertex.append(base+Vector3(.002*(side*2.-1.),t*.01,.0))
				tex.append(Vector2(side,t))
				dye.append(Color(emitter/8., fposmod(stream*.382,.999),
					.82+.175*sin(stream*4.),1.))
			if row:
				var a := start+2*row
				faces.append_array(PackedInt32Array([a-2,a-1,a,a,a-1,a+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertex
	arrays[Mesh.ARRAY_TEX_UV] = tex
	arrays[Mesh.ARRAY_COLOR] = dye
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
