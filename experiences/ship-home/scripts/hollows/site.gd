# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The south-east shelf is already protected from landing by the future
## village and from trees by the apron clearing. Coordinates in Field metres.
## Keep this small enough to preload from the walking and grass surveys.
const CENTRE := Vector2(14.61, 8.45)
const RADIUS := 2.43
const SPOT := Vector3(13.4, 0., 8.45)
const RETURN := Vector3(10.55, .08, 8.45)
const CONTACT := 1.30
const LOOK := -PI * .5
const REACHED := .66

static func reserved(p: Vector2, margin := 0.) -> bool:
	return p.distance_squared_to(CENTRE) <= (RADIUS + margin) * (RADIUS + margin)

# Walk between the ready ship and the west end of the rail before
# turning out onto the bank. This branch also works after a charter.
static func route() -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(7.38, 0., 0.), Vector3(8.04, 0., 2.65),
		Vector3(8.04, 0., 5.45), Vector3(9.21, 0., 7.61),
		Vector3(10.55, 0., 8.45), SPOT
	])

static func bearing(feet: Vector3, steps: PackedVector3Array) -> Vector3:
	if not feet.is_finite() or steps.is_empty():
		return Vector3.INF
	# Never point from the desk through the tents or over the fence.
	if feet.z < 0. or (feet.x > 8.48 and feet.z < 4.58):
		if feet.distance_to(steps[0]) >= REACHED:
			return steps[0]
	var nearest := INF
	var i := 0
	for j in range(1, steps.size()):
		var q := Geometry3D.get_closest_point_to_segment(feet, steps[j - 1], steps[j])
		var d := feet.distance_squared_to(q)
		if d <= nearest:
			nearest = d
			i = j
	if nearest > 3.6 * 3.6:
		i -= 1
	while i < steps.size() - 1 and feet.distance_to(steps[i]) < REACHED:
		i += 1
	return steps[i]

static func near(feet: Vector3) -> bool:
	if not feet.is_finite() or absf(feet.y) > .68:
		return false
	# Keep the interaction while walking under the lip. A visitor who
	# goes right up to the bend need not back out to find the command.
	var inside := feet.x > SPOT.x and feet.x < CENTRE.x + 1.68 and absf(feet.z - SPOT.z) < .94
	return inside or feet.distance_squared_to(SPOT) <= CONTACT * CONTACT
