# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Survey only a passive slip off a resident. Explicit steering still uses
## the walker's own sweep. No exceptions are added to either physics body.
const Person = preload("../threshold_life/people/actor.gd")
const UP := Vector3.UP
const TURNS := [0,1,-1,2,-2,3,-3,4]
var _column := CylinderShape3D.new()
var _probe := PhysicsShapeQueryParameters3D.new()
var _last := RID()
var _heading := Vector3.ZERO
var _retry := 0

func reset() -> void:
	_last = RID()
	_heading = Vector3.ZERO
	_retry = 0

func _safe(w: CharacterBody3D, person: Person, offset: Vector3, dir: Vector3, floor_at: Callable) -> bool:
	# Exit on the near side of the torso or along a tangent. Never cross
	# its axis to reach a convenient bit of pavement on the other side.
	var along := offset.dot(dir)
	if along < -.0001:
		return false
	var r := _column.radius
	var clearance := Person.RADIUS+r+.035
	var distance := sqrt(maxf(0.,clearance*clearance-offset.length_squared()+along*along))-along
	var end := person.global_position+offset+dir*distance
	var across := dir.cross(UP)*r
	for sample: Vector3 in [end,end+dir*r+across,end+dir*r-across,end-dir*r+across,end-dir*r-across]:
		var floor_hit: Dictionary = floor_at.call(sample)
		if floor_hit.is_empty() or absf(floor_hit.position.y-end.y)>.12:
			return false
	# Sweep the entire route down to the street as well as at head height.
	# A low gate could otherwise be missed while falling above it.
	_probe.transform = Transform3D(Basis.IDENTITY,end+UP*(.025+_column.height*.5))
	_probe.motion = -dir*distance
	var space := w.get_world_3d().direct_space_state
	if not space.intersect_shape(_probe,1).is_empty():
		return false
	var sweep := space.cast_motion(_probe)
	return not sweep.is_empty() and sweep[0]>=1.

func slip(w: CharacterBody3D, person: Person, capsule: CapsuleShape3D, floor_at: Callable) -> Vector3:
	if _last != person.get_rid():
		reset()
		_last = person.get_rid()
		_probe.exclude = [w.get_rid(),_last]
	elif Engine.get_physics_frames()<_retry:
		return Vector3.ZERO
	var offset := w.global_position-person.global_position
	_column.radius = capsule.radius
	_column.height = offset.y+capsule.height
	_probe.shape = _column
	_probe.collision_mask = w.collision_mask
	offset.y = 0.
	if _heading != Vector3.ZERO and _safe(w,person,offset,_heading,floor_at):
		return _heading
	var out := offset.normalized() if offset.length()>.001 else Vector3.RIGHT
	for turn: int in TURNS:
		var dir := out.rotated(UP,turn*PI*.25)
		if _safe(w,person,offset,dir,floor_at):
			_heading = dir
			return dir
	# Keep contact without turning a blocked shoulder into a jump pad.
	_heading = Vector3.ZERO
	_retry = Engine.get_physics_frames()+6
	return Vector3.ZERO
