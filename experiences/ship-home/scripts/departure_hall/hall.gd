# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The departure garden exists only during a visit. All transforms are
## hall-local. The visit controller owns the visitor, guest and lenses.
const OFFSET := Vector3(46.,41.,32.5)
const Ports = preload("res://scripts/anchorages/port.gd")
const Worker = preload("res://scripts/frontier_art/worker.gd")
const Deck = preload("deck.gd")
const Fit = preload("fittings.gd")

var gate := Vector3(-13.66,0.,0.)
var spawn := Vector3(-10.85,.08,0.)
var yaw := -PI*.5
var desk := Vector3(5.6,.85,0.)
var approach := Vector3(4.25,0.,0.)
var guest := Transform3D(Basis(Vector3.UP,-1.349),Vector3(4.113,.006,-2.339))
var portrait := Transform3D.IDENTITY
var family: String
var clerk: Worker
var _deck: Deck
var _kit: Fit
var _clock := .0
var _last_pose := -1.


func build(entry: Dictionary, walk_layer: int, art: ShipInterior) -> void:
	if _deck or entry.get("kind")!="station":
		return
	name = "DepartureGarden"
	family = Ports.distant_style(entry)
	_deck = Deck.new()
	_deck.name = "ConservatoryFloor"
	_deck.collision_layer = walk_layer
	_deck.collision_mask = 0
	add_child(_deck)
	_kit = Fit.new(entry,family)
	_kit.install(self,_deck)
	var address := String(entry.key).get_base_dir().get_file()
	if art and address.is_valid_int():
		art.label(self,"EG–%04d A"%(int(address)+1),Vector3(5.138,2.773,0.),yaw,62,Color("ffefac"))
		get_child(-1).name = "StationAddress"
	_deck.directions(approach,gate,guest.origin)
	var eye := guest.origin+Vector3(-1.526,1.115,.563)
	portrait = Transform3D(Basis.IDENTITY,eye).looking_at(guest.origin+Vector3(.021,.805,.501))
	clerk = Worker.new()
	add_child(clerk)
	clerk.position = Vector3(6.941,.251,.202)
	clerk.rotation.y = yaw
	clerk.outfit("garden/"+entry.key+"/check-in","attendant",_kit.uniform_colour)
	clerk.name = "CheckIn"
	tick(0.,spawn)


func turn(local: Vector3, to_lift: bool) -> Vector3:
	return _deck.turn(local,to_lift)


func outside(local: Vector3) -> bool:
	return not local.is_finite() or absf(local.x)>15.38 or absf(local.z)>10.36 or local.y< -1.12 or local.y>16.


func lookout(t: float) -> Transform3D:
	# Start under the lanterns, pass under the mobile, rise over the
	# ticket office, then face the real mast through the observation rose.
	var f := smoothstep(0.,1.,t)
	var s := smoothstep(.38,1.,f)
	var y := 2.146+2.14*smoothstep(.04,.61,f)-1.33*smoothstep(.787,1.,f)
	var eye := Vector3(lerpf(-9.61,13.32,f),y,.73-1.62*f+.661*sin(f*TAU))
	var forward := Vector3(1.,.177-.31*s+.043*sin(f*TAU),-.17+.274*sin(f*PI))
	var heading := forward.normalized().lerp(eye.direction_to(Vector3(66.,5.38,-32.5)),s)
	return Transform3D(Basis.IDENTITY,eye).looking_at(eye+heading)


func tick(dt: float, walker_position: Vector3) -> void:
	if not _kit or not is_finite(dt) or dt<0.:
		return
	_clock += dt
	_kit.wind(dt)
	var delta := walker_position-clerk.position
	var distance := delta.length_squared()
	if _clock-_last_pose<(.105 if distance>49. else .041) or not is_inside_tree():
		return
	_last_pose = _clock
	var attend := (1.-smoothstep(2.5,5.45,sqrt(distance)))*smoothstep(.0,1.29,-delta.x)
	var angle := clampf(atan2(delta.z,maxf(.06,-delta.x)),-.741,.741)
	var scan := sin(_clock*1.88+clerk.clock)
	clerk.look_at_work(_clock,lerpf(.491,-.012,attend),lerpf(.111*scan,angle,attend),.132+.072*scan)
	var pad := _kit.ledger
	pad.position = Vector3(6.64+.014*scan,.893+.018*scan,.202)
	pad.rotation = Vector3(-.033*(1.+scan),yaw,.0)
	for side: float in [-1.,1.]:
		clerk.hold_at(side>0.,pad.transform*Vector3(.141*side,.042,-.031),-1.19,-side*.112)
