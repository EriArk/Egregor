# SPDX-License-Identifier: GPL-3.0-or-later
extends StaticBody3D
## The physical membrane, lamp sockets and walk stops come from the
## same moulds as the visual pieces, independently of their active LOD.
var _obstacles: Array[AABB] = []
var _points := PackedVector3Array()
var _desk := PackedFloat32Array()
var _lift := PackedFloat32Array()


func _shape(transform_in_hall: Transform3D, volume: Shape3D) -> void:
	var fixture := CollisionShape3D.new()
	fixture.transform = transform_in_hall
	fixture.shape = volume
	add_child(fixture)


func fit(mesh: ArrayMesh, frame: Transform3D) -> void:
	if mesh.has_meta("liner"):
		_shape(frame,mesh.get_meta("liner"))
	if not mesh.has_meta("blocks"):
		return
	var sizes: PackedFloat32Array = mesh.get_meta("blocks")
	for i in range(0,sizes.size(),7):
		var p := Vector3(sizes[i],sizes[i+1],sizes[i+2])
		var d := Vector3(sizes[i+3],sizes[i+4],sizes[i+5])
		var at := frame*Transform3D(Basis(Vector3.UP,sizes[i+6]),p)
		if d.z>0.:
			var panel := BoxShape3D.new()
			panel.size = d
			_shape(at,panel)
		else:
			var post := CylinderShape3D.new()
			post.radius = d.x
			post.height = d.y
			_shape(at,post)
			d = Vector3(2.*d.x,d.y,2.*d.x)
		# The glass circumference is convex. Only the fittings inside
		# it can interrupt a line from a visitor to the central walk.
		if p.y+d.y*.5<.025 or p.y-d.y*.5>1.31:
			continue
		if absf(at.origin.x)>14.5 or absf(at.origin.z)>7.68:
			continue
		var bounds := at*AABB(d*-.5,d)
		_avoid(bounds.get_center(),bounds.size)


func _avoid(centre: Vector3, size: Vector3) -> void:
	var r := Vector3(size.x*.5+.29,1.,size.z*.5+.29)
	_obstacles.append(AABB(Vector3(centre.x,0.,centre.z)-r,r*2.))


func _clear(a: Vector3, b: Vector3) -> bool:
	for obstacle in _obstacles:
		if obstacle.intersects_segment(a,b)==null:
			continue
		# The player's centre may be just inside the conservative
		# steering margin, especially against a rounded planter end.
		if obstacle.has_point(a):
			var normal := a-obstacle.get_center()
			normal.y = 0.
			if normal.dot(b-a)>0.:
				continue
		return false
	return true


func _paths(destination: int, edges: Array[PackedFloat32Array]) -> PackedFloat32Array:
	var done := PackedByteArray()
	var distances := PackedFloat32Array()
	distances.resize(_points.size())
	done.resize(_points.size())
	distances.fill(INF)
	distances[destination] = 0.
	for step in _points.size():
		var best := INF
		var next := -1
		for j in distances.size():
			if not done[j] and distances[j]<best:
				best = distances[j]
				next = j
		if next<0:
			break
		done[next] = 1
		for j in distances.size():
			distances[j] = minf(distances[j],best+edges[next][j])
	return distances


func directions(approach: Vector3, gate: Vector3, guest: Vector3) -> void:
	# Keep a space for a possible guest in the guide only. The host
	# decides whether anyone stands there. No invisible collision.
	_avoid(guest,Vector3(.84,1.36,.84))
	_points = PackedVector3Array([approach,gate,Vector3.ZERO,Vector3(11.,0.,0.)])
	for s: float in [-1.,1.]:
		for x: float in [-10.74,-3.47,3.05,10.67]:
			_points.append(Vector3(x,0.,s*2.68))
			_points.append(Vector3(x,0.,s*7.85))
		# The return benches and scopes leave a narrow walk along the
		# end glass. The lift jambs need a short dogleg on either side.
		_points.append(Vector3(-13.927,0.,s*4.21))
		_points.append(Vector3(-13.843,0.,s*2.491))
		_points.append(Vector3(-13.319,0.,s*2.491))
		_points.append(Vector3(14.096,0.,s*5.38))
		_points.append(Vector3(14.096,0.,s*2.45))
		_points.append(Vector3(4.16,0.,3.32*s))
		_points.append(Vector3(8.39,0.,2.87*s))
	_points.append(Vector3(6.36,0.,-3.67))
	# Build two tiny visibility graphs once, keeping queries independent
	# of the frame clock, visit order and camera.
	var edges: Array[PackedFloat32Array] = []
	for i in _points.size():
		var row := PackedFloat32Array()
		row.resize(_points.size())
		row.fill(INF)
		for j in i:
			if _clear(_points[i],_points[j]):
				row[j] = _points[i].distance_to(_points[j])
				edges[j][i] = row[j]
		edges.append(row)
	_desk = _paths(0,edges)
	_lift = _paths(1,edges)


func turn(local: Vector3, to_lift: bool) -> Vector3:
	var at := Vector3(local.x,0.,local.z)
	var target := _points[int(to_lift)]
	if _clear(at,target):
		return target
	var table := _lift if to_lift else _desk
	var best := INF
	for i in range(2,_points.size()):
		var d := at.distance_to(_points[i])
		if d<.115 or d+table[i]>=best or not _clear(at,_points[i]):
			continue
		best = d+table[i]
		target = _points[i]
	return target
