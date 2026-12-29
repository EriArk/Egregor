# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A staffed exchange, a fitter testing the drive and two travellers at tea.
## Use the terminal's actual seated rig and reach solver. No independent clock,
## simulation, voice, passengers, interactables or simulated stock.
const Actor = preload("res://scripts/lantern/performer.gd")
const Worker = preload("res://scripts/frontier_art/worker.gd")
const Fitout = preload("fitout.gd")
const DUTY := {"prism":"scholar", "cinder":"fitter", "sounding":"botany"}
var clerk: Worker
var fitter: Worker
var visitors: Array[Actor] = []
var handle: MeshInstance3D
var manifest: MeshInstance3D
var _address: String
var _last_work := -1.
var _last_desk := -1.
var _last_tea := -1.


func _seat(tag: String, z: float, yaw: float, model: String, job: String, dye: Color) -> void:
	var guest := Actor.new()
	guest.name = tag
	guest.position = Vector3(4.43,.375,z)
	guest.rotation.y = yaw
	add_child(guest)
	guest.dress(_address + tag, model, job, dye, true)
	visitors.append(guest)


func _worker(tag: String, p: Vector3, job: String, dye: Color) -> Worker:
	var person := Worker.new()
	person.position = p
	add_child(person)
	person.outfit(_address + tag, job, dye)
	person.name = tag
	return person


func install(entry: Dictionary, kit: Fitout) -> void:
	name = "Residents"
	_address = "atrium/" + entry.key + "/"
	clerk = _worker("Factor", Vector3(.289,.266,-4.25), "attendant", kit.colour)
	manifest = kit.mount(self, "moving/paper", Vector3(.289,.785,-3.945))
	fitter = _worker("Operator", Vector3(-4.626,.248,-.842), DUTY[kit.family], kit.trim)
	handle = kit.mount(self, "moving/switch", Vector3(-4.795,.851,-.555))
	_seat("Reader", .173, 0., "OldClassy_Male", "traveller", Color("7f492e"))
	_seat("Courier", 1.375, PI, "Casual_Female", "resident", Color("28755b"))


static func _period(at: Vector3, feet: Vector3) -> float:
	var d := at.distance_squared_to(feet)
	return .093 if d > 42. else (.055 if d > 16. else .032)


func pose(t: float, feet: Vector3, lever: float) -> void:
	if not is_inside_tree():
		return
	if t-_last_desk >= _period(clerk.position, feet):
		_last_desk = t
		_counter(t, feet)
	if t-_last_work >= _period(fitter.position, feet):
		_last_work = t
		_test(t, lever)
	if t-_last_tea >= _period(visitors[0].position, feet):
		_last_tea = t
		_tea(t)


func _counter(t: float, feet: Vector3) -> void:
	# Slide a signed docket towards the reader and look up when approached.
	var near_desk := 1. - smoothstep(2.,4.,feet.distance_to(clerk.position))
	var look := near_desk * smoothstep(.24,1.19,feet.z-clerk.position.z)
	var angle := atan2(feet.x-clerk.position.x, maxf(.06, feet.z-clerk.position.z))
	var pass_form := smoothstep(-.62,.82,sin(t*1.33+clerk.clock))
	var tilt := lerpf(.426,-.036,look)
	clerk.look_at_work(t, tilt, lerpf(-.14+.24*pass_form,clampf(angle,-.72,.72),look), .136+.089*pass_form)
	manifest.position = Vector3(.289+.014*sin(t*1.73),.785,-3.976+.081*pass_form)
	manifest.rotation.y = .084*sin(t*1.16)
	for side: float in [-1.,1.]:
		var palm := manifest.transform*Vector3(.129*side,.049,-.049)
		clerk.hold_at(side>0., palm, -1.034,-.15*side)


func _test(t: float, lever: float) -> void:
	var beat := sin(t*3.546+fitter.clock)
	handle.rotation.x = -.483 + lever*.795
	fitter.look_at_work(t, .157+.224*lever, -.156+.32*lever, .165+.086*lever)
	fitter.hold_at(false, handle.transform*Vector3(0,.116,.0)+Vector3(0,.021,-.021), -1.09)
	fitter.hold_at(true, Vector3(-4.425+.074*beat,.934-.031*maxf(.0,beat),-.544), -.76)


func _tea(t: float) -> void:
	for i in visitors.size():
		var guest := visitors[i]
		var speech := sin(t*1.126+float(i)*PI)
		var gesture := smoothstep(.163,.934,speech)
		var nod := sin(t*4.74+guest.phase)
		guest.glance(t, .085 + nod*(.026+gesture*.063), .118*sin(t*.719+guest.phase),
				.081+.034*gesture, gesture*.67)
		guest.hand(true, guest.position+guest.basis*Vector3(.111,.216+.136*gesture,.262+.033*nod))
		guest.hand(false, guest.position+guest.basis*Vector3(-.161,.201,.257))
