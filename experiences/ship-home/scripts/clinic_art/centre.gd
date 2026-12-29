# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One visual presentation per local shore. No progression, approvals, guest
## queues, movement of a controller, active camera, input or UI in this class.
const K = preload("../nearshore_arch/joinery.gd")
const Atelier = preload("../nearshore_arch/atelier.gd")
const Site = preload("../nearshore/site.gd")
const Seq = preload("sequence.gd")
const Gallery = preload("gallery.gd")
const Pavilion = preload("pavilion.gd")
const Capsule = preload("capsule.gd")
const Matter = preload("matter.gd")
const Patient = preload("patient.gd")
const NEAR := 36.*36.
const QUIET := .35

var _root: Node3D
var _high: Gallery
var _low: Gallery
var _case: Capsule
var _matter: Matter
var _patient := Patient.new()
var _kind := ""
var _age := 0.
var _clock := 0.
var _intensity := 1.
var _gain := -1.
var _quiet := true

func mount(parent: Node3D, art, layer: int) -> Dictionary:
	if is_instance_valid(_root) or not is_instance_valid(parent) or not is_instance_valid(art):
		return {}
	if layer <= 0 or layer > 0xffffffff:
		return {}
	release()
	_root = Node3D.new()
	_root.name = "Clinic"
	_root.tree_exiting.connect(release)
	_matter = Matter.new()
	_matter.build(_root)
	_high = Gallery.new()
	_low = Gallery.new()
	_case = Capsule.new()
	var hulls: Array[AABB] = []
	var high := K.new("intake",Site.frame("clinic"),layer,Atelier.TRADES.clinic)
	_high.intake(high,_matter.canal)
	hulls.append_array(high.install(_root).hulls)
	var low := K.new("capsules",Site.frame("capsules"),layer,Atelier.TRADES.clinic)
	Pavilion.new().build(low)
	_low.lower(low,_matter.canal)
	_case.build(low,_matter.glass)
	hulls.append_array(low.install(_root).hulls)
	# Only the two bodies, final indexed meshes and moving joints survive.
	_high.k = null
	_low.k = null
	_case.k = null
	_clock = 0.
	_gain = -1.
	parent.add_child(_root)
	tick(0.,Vector3.INF,true)
	return {"root":_root,"hulls":hulls,"points":Seq.points()}

func set_intensity(gain: float) -> void:
	_intensity = clampf(gain,0.,1.) if is_finite(gain) else QUIET

func active() -> bool:
	return not _kind.is_empty()

# Presentation is optional, including after a successful grouped procedure.
# The caller owns and holds the real visual and the idle state until release.
func begin(kind: String, visual: Node3D, rig: Skeleton3D = null) -> bool:
	if active() or not is_instance_valid(_root) or not Seq.DURATION.has(kind):
		return false
	if not _patient.attach(visual,rig):
		_patient.release()
		return false
	_matter.dress(visual)
	_age = 0.
	_kind = kind
	return true

# Every harmonic of the optical field divides the 50π cycle. In the distance
# even the shader clocks sleep. No rebuilding, autonomous timers or replay.
func tick(dt: float, observer: Vector3, reduced: bool) -> Dictionary:
	if not is_instance_valid(_root) or _root.is_queued_for_deletion():
		release()
		return {}
	if active() and not _patient.valid():
		release()
		return {}
	var step := dt if is_finite(dt) and dt > 0. else 0.
	var close := active() or (observer.is_finite() and (
		observer.distance_squared_to(Site.at("clinic")) < NEAR or
		observer.distance_squared_to(Site.at("capsules")) < NEAR))
	var quiet := reduced or _intensity <= QUIET
	var gain := minf(_intensity,QUIET) if quiet else _intensity
	var turning := close and not quiet and step > 0.
	var changed := _quiet != quiet or _gain != gain
	_quiet = quiet
	_gain = gain
	if turning:
		_clock = fposmod(_clock+step,TAU*25.)
		_high.spin(_clock*.24)
		_low.spin(-_clock*.16)
	if not active():
		if turning or changed:
			_case.pressure(_clock,0.)
			_matter.atmosphere(_clock,gain,0.)
		return {}
	var duration: float = Seq.DURATION[_kind]
	_age = minf(duration,_age+step)
	var f := Seq.sample(_kind,_age,quiet,_patient.scale)
	var upper := Seq.upper(_kind)
	if upper:
		_high.read(f.plane)
	else:
		_case.pose(f.tilt,f.close,f.rail)
	_case.pressure(_clock,0. if upper or quiet else f.energy)
	_patient.pose(f,upper,quiet)
	_matter.show_patient(_root,f,_kind,gain,quiet)
	_matter.atmosphere(_clock,gain,f.energy*gain)
	return f

func skip() -> void:
	release()

func release() -> void:
	_patient.release()
	if _matter:
		_matter.clear()
	if active() and is_instance_valid(_root):
		_high.read(Seq.REST_HEIGHT)
		_case.pose(0.,0.,Seq.PARK)
		_case.pressure(_clock,0.)
		_matter.atmosphere(_clock,maxf(0.,_gain),0.)
	_age = 0.
	_kind = ""

func unmount() -> void:
	release()
	if is_instance_valid(_root):
		_root.free()
	_root = null
