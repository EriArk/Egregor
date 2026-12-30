# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The induction well is shared in time. A worker can only call the disc
## after the last player call. The car may leave during the final step
## onto the pavement / down the aisle, never during the vertical stroke.
const Transit = preload("../transit.gd")
const Line = Transit.Line
const Service = Transit.Service
const Coach = Service.Coach
const Walk = preload("../../threshold_life/walk.gd")
const CUT := Line.LAST_CALL + .02
const EDGE := 1.36
const FOOT := Transit.Passage.FOOT
const ON_DISC := .56
const AISLE := 1.56
const STREET := .87
const CABIN := 1.02
const STROKE := 2.
const LENGTH := STREET+STROKE+CABIN

var up := Vector3.UP
var _deck := Transform3D.IDENTITY
var _guard := 0.
var _opening := 0.
var _active := -1
var _leaves: Service.Car
var _disc: MeshInstance3D
var _rails: MeshInstance3D


func clear() -> void:
	up = Vector3.UP
	_active = -1


# Reuse Walk's eased distance for ankle phase, including the two short
# steps. The ascent and descent run in reverse order around the latch.
static func _distance(u: float, span: float, length: float) -> float:
	var t := clampf(u,0.,span)
	var edge := minf(t,span-t)
	var d := .5*edge*edge/Walk.EASE if edge < Walk.EASE else edge-Walk.EASE*.5
	var part := d*length/(span-Walk.EASE)
	return part if t < span*.5 else length-part


func aboard(path: Walk, run: Line.Run, side: float) -> void:
	up = run.frame.basis.y
	path.action = "ride"
	path.p = run.frame*Vector3(0.,.021,side*AISLE)
	path.target = path.p+run.frame.basis*Vector3(.87*side,0.,-.49*side)


func move(path: Walk, run: Line.Run, row: Dictionary, edge: Vector3, side: float,
		age: float, boarding: bool, pavement_delay := 0., short_step := false) -> void:
	var start := STREET if boarding else CABIN
	var finish := start+STROKE
	var rising := smoothstep(start,finish,age)
	var height := rising if boarding else 1.-rising
	var axis: Vector3 = row.point.direction_to(edge)*side
	var yaw := atan2(axis.x,axis.z)
	# A quarter-turn on the way up aligns the open ends of the two rails
	# with the aisle. The bottom is fixed even after the car has departed.
	var turn := lerp_angle(yaw,run.frame.basis.get_euler().y,height)
	var floor_at: Vector3 = row.point.lerp(row.dock,height)
	var deck := Transform3D(Basis(Vector3.UP,turn),floor_at)
	if height >= 1.:
		deck = run.frame
	up = deck.basis.y
	var along := deck.basis.z*side
	var r := 0. if short_step else ON_DISC
	path.action = "lift"
	if age < start:
		path.action = "walk"
		var begin := EDGE if boarding else AISLE
		path.travel = _distance(age,start,begin-ON_DISC)
		r = begin-path.travel
	elif age > finish:
		path.action = "walk"
		var end := AISLE if boarding else EDGE
		path.travel = _distance(age-finish,LENGTH-finish,end-r)
		r += path.travel
	var level := lerpf(FOOT,.021 if height > .5 else 0.,smoothstep(.82,1.34,r))
	path.p = deck.origin + up*level + along*r
	path.target = path.p + (-along).rotated(up,PI*rising)
	_deck = deck.translated_local(Vector3.UP*FOOT)
	# The hatch, rails and disc complete their own cycle even when the
	# passenger has to wait for the last step on the street.
	var cycle := age+pavement_delay
	_guard = smoothstep(start-.34,start+.04,cycle)*(1.-smoothstep(finish-.05,finish+.25,cycle))
	_opening = smoothstep(start-.51,start-.06,cycle)*(1.-smoothstep(finish+.01,finish+.29,cycle))
	_active = run.car if cycle < LENGTH else -1


# A local instance of the existing mesh. Never borrow Passage, its player
# disc, camera, ownership flag or the player's position in the well.
func _part(parent: Node3D, source: MeshInstance3D, title: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = title
	part.mesh = source.mesh
	part.material_override = source.material_override
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part


func _slide(amount: float) -> void:
	_leaves.leaves[0].position.z = -Coach.SLIDE*amount
	_leaves.leaves[1].position.z = Coach.SLIDE*amount


func hide() -> void:
	if is_instance_valid(_disc):
		_disc.hide()
	if _leaves:
		if is_instance_valid(_leaves.root):
			_slide(maxf(0.,_leaves.open))
		_leaves = null


func present(tram: Transit, parent: Node3D) -> void:
	if _active < 0 or not tram.service or tram.passenger.car == _active:
		hide()
		return
	var car := tram.service.cars[_active]
	if _leaves != car:
		hide()
		_leaves = car
	if not is_instance_valid(_disc):
		_disc = _part(parent,tram.service.pallet,"StaffDisc")
		_rails = _part(_disc,tram.service.rail,"Handrails")
		_disc.hide()
	# Leave the controller's cached player opening intact. Restore it even
	# on distance culling midway through a stroke.
	_slide(maxf(_opening,car.open))
	_disc.transform = _deck
	_rails.visible = _guard > .014
	_rails.scale.y = maxf(.014,_guard)
	if not _disc.visible:
		_disc.show()
		_disc.reset_physics_interpolation()


func release() -> void:
	hide()
	if is_instance_valid(_disc):
		_disc.free()
	_disc = null
	_rails = null
