# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Finite working faces in a caller's metric frame. No physics globals,
## player IDs, screen resolution or dependency on a particular island.
## Cast from the crosshair, check reach and the second path from the hand.
enum Shape { ELLIPSE, BOX, CUT }


static func face(id: String, frame: Transform3D, centre: Vector3, half: Vector2,
		normal := Vector3.BACK, shape := Shape.ELLIPSE) -> Dictionary:
	var n := (frame.basis * normal).normalized()
	var across := frame.basis.x.slide(n)
	if across.length_squared() < .000001:
		across = frame.basis.z.slide(n)
	across = across.normalized()
	return {"id":id, "centre":frame * centre, "x":across, "y":n.cross(across),
		"normal":n, "half":half, "shape":shape}


static func _radius(face_data: Dictionary, at: Vector3) -> float:
	var d: Vector3 = at - face_data.centre
	var p := Vector2(absf(d.dot(face_data.x)), absf(d.dot(face_data.y))) / Vector2(face_data.half)
	if face_data.shape == Shape.ELLIPSE:
		return p.length()
	var edge := maxf(p.x, p.y)
	if face_data.shape == Shape.CUT:
		edge = maxf(edge, (p.x + p.y) / 1.60)
	return edge


## First surface only. Never fall through a nearer, out-of-reach target.
## A finite travel limit also handles swept segments, including oblique casts.
static func intersect(faces: Array[Dictionary], eye: Vector3, direction: Vector3, travel := INF) -> Dictionary:
	if not eye.is_finite() or not direction.is_finite() or direction.length_squared() < 0.000001:
		return {}
	if not is_finite(direction.length_squared()):
		return {}
	var ray := direction.normalized()
	var hit := {}
	for surface: Dictionary in faces:
		var n: Vector3 = surface.normal
		var incidence := -ray.dot(n)
		if incidence < .035:
			continue
		var centre: Vector3 = surface.centre
		var along := (eye - centre).dot(n) / incidence
		if along < .012 or along > travel:
			continue
		var point := eye + ray * along
		var offset := _radius(surface, point)
		if offset > 1.00001:
			continue
		travel = along
		hit = {"id":surface.id, "point":point, "centre":centre, "normal":n,
			"depth":along, "incidence":incidence, "offset":offset}
	return hit


static func miss(reason: String) -> Dictionary:
	return {"ok":false, "reason":reason, "id":"", "quality":0.0, "distance":INF, "point":Vector3.INF}


static func aim(faces: Array[Dictionary], eye: Vector3, direction: Vector3, hand: Vector3,
		reach: float, clear := Callable()) -> Dictionary:
	if not hand.is_finite() or not is_finite(reach) or reach <= 0.0:
		return miss("range")
	var hit := intersect(faces, eye, direction)
	if hit.is_empty():
		return miss("miss")
	var p: Vector3 = hit.point
	var distance := hand.distance_to(p)
	if distance < .035 or distance > reach:
		return miss("range")
	# A shoulder camera cannot look over the bench for a hand underneath it.
	var face_on := ((hand - p) / distance).dot(hit.normal)
	if face_on < .015 or direction.normalized().dot(p - hand) <= 0.0:
		return miss("behind")
	var obstacle := intersect(faces, hand, p - hand, distance - .006)
	if not obstacle.is_empty():
		return miss("blocked")
	if clear.is_valid() and (not clear.call(eye, p) or (not eye.is_equal_approx(hand) and not clear.call(hand, p))):
		return miss("blocked")
	hit.ok = true
	hit.reason = ""
	hit.distance = distance
	hit.hand = hand
	hit.eye = eye
	hit.direction = direction.normalized()
	# Continuous alignment and foreshortening, not a pass/fail accuracy quota.
	hit.quality = clampf(1.0 - hit.offset, 0., 1.) * sqrt(hit.incidence * face_on)
	return hit


## Measure angular separation across the actual sightline to a pair of
## physical rulings. The scanner can resolve both even below the eye limit.
static func reading(hand: Vector3, a: Vector3, b: Vector3, threshold: float) -> Dictionary:
	var angle := (a - hand).angle_to(b - hand)
	return {"radians":angle, "threshold":threshold, "visible":angle >= threshold,
		"separation":a.distance_to(b), "range":hand.distance_to(a)}
