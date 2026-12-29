# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Vignettes only. No shift, inventory or interaction authority.
const Worker := preload("worker.gd")
const Kit := preload("kit.gd")
const Porter := preload("porter.gd")
const KNOB := Vector3(0, .09, -.058)
var lever: MeshInstance3D
var folio: MeshInstance3D
var fitter: Worker
var keeper: Worker

func _worker(key: String, role: String, colour: Color, at: Vector3, yaw: float) -> Worker:
	var worker := Worker.new()
	worker.position = at
	worker.rotation.y = yaw
	add_child(worker)
	worker.outfit("frontier/" + key + "/" + role, role, colour)
	return worker

func install(key: String, exchange: bool, kit: Kit) -> void:
	if exchange:
		lever = kit.mount(self, "lever", Vector3(6.331, .656, -2.324))
		folio = kit.mount(self, "folio")
		fitter = _worker(key, "fitter", Color("217986"), Vector3(6.538, 0, -2.699), 0.)
		keeper = _worker(key, "attendant", Color(kit.livery[0]), Vector3(6.114, 0, 2.84), PI)
	else:
		fitter = _worker(key, "fitter", Color("217986"), Vector3(4.424, 0, -2.94), -PI * .5)

func pose(t: float, car_z: float) -> void:
	var pen := sin(4.31 * t + fitter.clock)
	if not keeper:
		fitter.look_at_work(t, .31, .12 * sin(t), .22)
		fitter.hold_at(true, Vector3(4.144, .731 + .014 * pen, -2.827), -.61)
		fitter.hold_at(false, Vector3(4.122, .75, -3.118), -.52, .24 * sin(2.04 * t))
		return
	# Watch the passing hoist. When it arrives, check the signal switches.
	var near_stop := 1.0 - smoothstep(.2, 1.7, absf(car_z + Porter.STOP))
	lever.rotation.x = lerpf(-.44, .035, near_stop)
	fitter.look_at_work(t, lerpf(-.21, .34, near_stop), .71 - near_stop * .69, .136 + .11 * near_stop)
	var grip := lever.transform * KNOB + Vector3(0, .023, -.021)
	fitter.hold_at(false, grip, -1.13)
	fitter.hold_at(true, Vector3(6.679 + .061 * pen, .766 - near_stop * (.048 + .018 * pen), -2.372), -.78)
	# The attendant looks up from a manifest reader held between both hands.
	var check := smoothstep(-.35, .64, sin(t * 1.21 + keeper.clock))
	keeper.look_at_work(t, .07 + .35 * check, .513 - .392 * check, .073 + .117 * check)
	folio.position = Vector3(6.114, .714 + .031 * check + .007 * pen, 2.556 - .012 * check)
	folio.rotation.x = .35 + .17 * check
	for side in [-1., 1.]:
		var handle := folio.transform * Vector3(.163 * side, .009, .028)
		keeper.hold_at(side < 0., handle, -1.37, .235 * side)
