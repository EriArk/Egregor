# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The physical transfer is a function of the approved production interval.
## It survives eviction, slow frames and reloads without a second timer,
## duplicate receipt, inventory write, or need to replay a finished run.
const Lane = preload("lane.gd")
const Apron = preload("apron.gd")
const Tools = preload("machines.gd")
const Bill = preload("waybill.gd")
const Y := Vector3.UP
const Z := Vector3.BACK
const LIFT := 4.39
const LAND := 14.74
const RELEASE := 15.81
const HOME := 27.93
const STAGGER := 1.39
const CLEAR := 4.605
const LOOK := 12.
enum { WAITING, INSPECTION, LOADING, OUTBOUND, UNLOAD, RETURNING, RECEIVED }
var index: int
var lane: Lane
var door: AnimatableBody3D
var lights: MeshInstance3D
var cart: MeshInstance3D
var sling: MeshInstance3D
var cases: Array[MeshInstance3D] = []
var stock: MultiMeshInstance3D
var carrier: MeshInstance3D
var pin: MeshInstance3D
var intake: MeshInstance3D
var mode := WAITING
var inspection := LOOK
var _visitor := 0.
var _last_units := -1

func build(tools: Tools, i: int, path: Lane) -> void:
	index = i
	lane = path
	door = tools.shutter(i)
	lights = tools.indicator(i)
	cart = tools.truck(i)
	sling = tools.pallet(i)
	var mesh := tools.case_mesh(i)
	for n in 2:
		var box := MeshInstance3D.new()
		box.name = "Case%d"%(n+1)
		box.mesh = mesh
		box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		box.visibility_range_end = 396.
		box.position = Vector3((n-.5)*.982,.17,0)
		sling.add_child(box)
		cases.append(box)
	stock = tools.rack(i,mesh)
	if lane:
		carrier = tools.tug(i)
		pin = tools.marker(i)
		intake = tools.receiver_door(i)
	reset()

func reset() -> void:
	mode = WAITING
	inspection = LOOK
	_last_units = -1
	_visitor = 0.
	sling.hide()
	stock.multimesh.visible_instance_count = 0
	lights.hide()
	door.position.y = 0.
	cart.position.z = Lane.BAY
	if lane:
		carrier.transform = Transform3D(Basis.IDENTITY,Lane.pad(index)+Y*1.31)
		pin.position = Apron.plot(carrier.position)-Z*.092
		intake.position.y = 0.

func inspect() -> void:
	if inspection >= LOOK:
		inspection = 0.

func _inventory(bill: Bill, shipping: bool) -> void:
	var units := bill.units(index)
	if units != _last_units:
		for n in 2:
			cases[n].visible = n < units
		_last_units = units
	# Once paid into production, the load is no longer part of free stock.
	# An inspection moves the same free goods out and back without a sale.
	var on_rack: int = bill.available[index] - (0 if shipping else units)
	var count := clampi(on_rack,0,stock.multimesh.instance_count)
	if stock.multimesh.visible_instance_count != count:
		stock.multimesh.visible_instance_count = count

func _gate(feet: Vector3, dt: float, cycle: float, shipping: bool) -> void:
	# Independent visitor lanes flank the induction bed. Stay open on
	# either side of the plane, including when restored inside the hall.
	var dx := absf(feet.x-Lane.GATES[index])
	var inside := feet.is_finite() and dx < 3.88 and feet.y < 5.32 \
		and feet.z > Lane.DOOR-6.12 and feet.z < Lane.DOOR+10.74
	_visitor = move_toward(_visitor,1. if inside else 0.,dt*1.94)
	if inside and feet.z > Lane.DOOR-1.69:
		_visitor = 1.
	var lift := smoothstep(0.,.82,inspection)-smoothstep(11.03,LOOK,inspection)
	var travel := smoothstep(.97,3.5,inspection)-smoothstep(8.,10.88,inspection)
	if shipping:
		var auto_lift := smoothstep(0.,.90,cycle)-smoothstep(8.83,9.78,cycle)
		var auto_travel := smoothstep(.96,3.51,cycle)-smoothstep(5.29,8.66,cycle)
		lift = maxf(lift,auto_lift)
		travel = maxf(travel,auto_travel)
		if cycle >= 3.51:
			inspection = LOOK
	var height := CLEAR*maxf(lift,_visitor)
	if not is_equal_approx(door.position.y,height):
		door.position.y = height
		lights.visible = height > 2.75
	var z := lerpf(Lane.BAY,Lane.LOAD,travel)
	if not is_equal_approx(cart.position.z,z):
		cart.position.z = z

func _carriage(t: float, reduced: bool, clock: float) -> void:
	var home := Lane.pad(index)
	var dock := Lane.receive(index)
	var idle := 1.31 if reduced else 1.31+.041*sin(2.13*clock+index)
	var transform: Transform3D
	if t < LIFT:
		var float_up := idle*(1.-smoothstep(3.24,LIFT,t))
		transform = Transform3D(Basis.IDENTITY,home+Y*float_up)
	elif t < LAND:
		transform = lane.out.sample((t-LIFT)/(LAND-LIFT),reduced)
	elif t < RELEASE:
		transform = Transform3D(Basis(Y,PI),dock)
	elif t < HOME:
		transform = lane.back.sample((t-RELEASE)/(HOME-RELEASE),reduced)
		transform.origin += Y*idle*smoothstep(HOME-1.41,HOME,t)
	else:
		transform = Transform3D(Basis.IDENTITY,home+Y*idle)
	if not carrier.transform.is_equal_approx(transform):
		carrier.transform = transform
	var dot := Apron.plot(transform.origin)-Z*.092
	if not pin.position.is_equal_approx(dot):
		pin.position = dot
	# Open only the selected socket. The case is fully behind the lip
	# before the intake closes and the carrier makes its empty return.
	var opening := 1.40*(smoothstep(LAND-.4,RELEASE,t)-smoothstep(19.69,20.71,t))
	if not is_equal_approx(intake.position.y,opening):
		intake.position.y = opening

func step(bill: Bill, clock: float, dt: float, feet: Vector3, reduced: bool) -> void:
	var shipping := bill.active and index<2
	var t := bill.phase(clock)-STAGGER*index if shipping else -1.
	inspection = minf(LOOK,inspection+dt)
	_gate(feet,dt,t,shipping)
	_inventory(bill,shipping)
	if lane:
		_carriage(t,reduced,clock)
	# There is only one sling node. Contact, travel and unloading are
	# transforms in the same precision frame; no reparent or visual copy.
	sling.visible = _last_units > 0 and t < 20.78
	if t < LIFT:
		mode = LOADING if shipping else (INSPECTION if inspection<LOOK else WAITING)
		var rack_pose := Transform3D(Basis.IDENTITY,cart.position+Y*Lane.DECK)
		if not sling.transform.is_equal_approx(rack_pose):
			sling.transform = rack_pose
	elif t < LAND:
		mode = OUTBOUND
		sling.transform = carrier.transform
	else:
		mode = UNLOAD if t < 19.69 else (RETURNING if t < HOME else RECEIVED)
		var rollers := smoothstep(16.76,19.62,t)
		sling.transform = Transform3D(Basis(Y,PI),Lane.receive(index)+Z*(3.174*rollers))
