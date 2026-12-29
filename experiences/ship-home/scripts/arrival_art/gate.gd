# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Threshold Isle, the first landing. One instance per courtyard. No clock
## owner, avatar, camera, interaction, audio or registration of player events.
const Craft = preload("craft.gd")
const Landing = preload("landing.gd")
const Loom = preload("loom.gd")
const Watch = preload("watch.gd")
const Matter = preload("matter.gd")
const K = preload("../nearshore_arch/joinery.gd")
const FALL_SECONDS := .62
const RELEASE := Vector3(0,1.42,-2.66)
const GUEST_RELEASE := Vector3(-.78,1.42,-2.66)
const REST := 4.
const SETTLED := Vector2(REST,REST)
enum { FAR, STILL, NEAR }

var _root: Node3D
var _eye: MeshInstance3D
var _bell: MeshInstance3D
var _cloth: ShaderMaterial
var _matter: Matter
var _mode := -1
var _phase := 0.
var _angle := 0.
var _age := SETTLED
var _duration := Vector2.ONE*FALL_SECONDS

func mount(parent: Node3D, art, layer: int, at: Vector3) -> Dictionary:
	if not is_instance_valid(parent) or not is_instance_valid(art) or layer <= 0 or not at.is_finite():
		push_error("The arrival court needs an island, ShipInterior, walking layer and finite origin")
		return {}
	if is_instance_valid(_root):
		push_error("An arrival court is already mounted on this clock")
		return {}
	var k := K.new("arrival",Transform3D(Basis.IDENTITY,at),layer,["186673","efac50","fff1c8","88ffed",.35])
	_root = k.root
	_eye = Loom.new().build(k)
	_bell = Watch.new().build(k)
	_cloth = Landing.new().build(k)
	_matter = Matter.new()
	_matter.build(k,RELEASE,GUEST_RELEASE,FALL_SECONDS)
	_phase = 0.
	_angle = 0.
	_age = SETTLED
	_mode = -1
	var result := k.install(parent)
	# All exported points, including the two sole contacts, are in parent
	# coordinates. Never add the island transform twice when placing a walker.
	result.merge({"landing":at+Landing.PRIMARY,"guest":at+Landing.SPARE,"duty":at+Landing.DUTY,
		"center":at+Craft.EYE,"release":at+RELEASE,"guest_release":at+GUEST_RELEASE})
	tick(0.,false,false)
	return result

# Events are independent. An arrival shortly after the first one cannot
# steal its impact, its fibres or its settling cover. No per-event nodes.
func pulse(guest := false, seconds := FALL_SECONDS) -> void:
	var slot := int(guest)
	_duration[slot] = seconds if is_finite(seconds) and seconds >= .001 else FALL_SECONDS
	_age[slot] = 0.

func touchdown(guest := false) -> void:
	var slot := int(guest)
	if _age[slot] < FALL_SECONDS or _age[slot] == REST:
		_age[slot] = FALL_SECONDS

func tick(dt: float, close: bool, reduced: bool) -> void:
	if not is_instance_valid(_root):
		return
	var next := FAR if not close else (STILL if reduced else NEAR)
	var changed := next != _mode
	_mode = next
	if next != NEAR:
		# Discard pending arrival visuals on a skip or a distant visit.
		# Returning cannot replay a stale flare. Leave the mechanism at rest.
		_age = SETTLED
		if changed:
			_matter.threads.hide()
			_matter.bounce.visible = close
			_matter.bounce.light_energy = .27
			_matter.lens.set_shader_parameter(&"flow",Vector4(_phase,REST,REST,0.))
			_cloth.set_shader_parameter(&"since_landing",SETTLED)
		return
	var step := maxf(0.,dt) if is_finite(dt) else 0.
	# Every harmonic in the meniscus has a period dividing this cycle.
	_phase = fposmod(_phase+step,TAU*50.)
	var active := _age != SETTLED
	if active:
		for i in 2:
			# Retiming affects only the throw, never the settling fabric.
			# A long frame can straddle the instant of contact.
			if _age[i] < FALL_SECONDS:
				var left := (FALL_SECONDS-_age[i])*_duration[i]/FALL_SECONDS
				_age[i] += minf(step,left)*FALL_SECONDS/_duration[i]+maxf(0.,step-left)
			else:
				_age[i] += step
			if _age[i] >= FALL_SECONDS+.82:
				_age[i] = REST
		_cloth.set_shader_parameter(&"since_landing",_age-Vector2.ONE*FALL_SECONDS)
		_matter.threads.visible = _age != SETTLED
		_matter.burst.set_shader_parameter(&"age",_age)
	var energy := maxf(_charge(_age.x),_charge(_age.y))
	_matter.lens.set_shader_parameter(&"flow",Vector4(_phase,_age.x,_age.y,energy))
	if changed:
		_matter.bounce.show()
	if active or changed:
		_matter.bounce.light_energy = .59+energy*.87
	_angle = fposmod(_angle+step*(.119+energy*1.52),TAU)
	_eye.basis = Craft.spindle().basis*Basis(Vector3.BACK,_angle)
	var swing := .032*sin(_phase*1.54)+.011*sin(_phase*3.28)
	_bell.rotation.z = swing+clampf(_strike(_age.x)+_strike(_age.y),-.19,.19)

static func _charge(t: float) -> float:
	return smoothstep(0.,.119,t)*(1.-smoothstep(.134,.842,t))

static func _strike(t: float) -> float:
	return .204*sin(t*9.8)*(1.-smoothstep(.05,1.418,t))
