# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local shore coordinates, one set per pilot. Bind the live loan Action.
## Pass the ordinary practice ray/trace as prior. After world cover checks
## route only hit.service to contact() in place of a second Action.contact.
const Layout = preload("layout.gd")
const Contact = preload("contact.gd")
const Action = preload("../armory/action.gd")
const Gesture = preload("../armory_pose/gesture.gd")
const Catalog = Action.Catalog
const P = Layout.POINTS

# point is the centre of the exposed -X face. Build backing and props
# towards +X, inside bounds(). feet is a suggested stance, never a warp.
const TARGETS := {
	"service_signal": {
		"point":P.line_near+Vector3(4.6,1.28,-1.15), "size":Vector3(.12,.70,.42),
		"feet":P.line_near, "tag":"anchor", "material":"metal",
		"effects":{"thread":"tethered","beacon":"lit"}},
	"service_seam": {
		"point":P.line_mid+Vector3(5.,1.13,-1.5), "size":Vector3(.12,.64,.38),
		"feet":P.line_mid, "tag":"seam", "material":"metal", "effects":{"weld":"sealed"}},
	"service_circuit": {
		"point":P.line_mid+Vector3(5.6,.94,1.5), "size":Vector3(.12,.46,.50),
		"feet":P.line_mid, "tag":"circuit", "material":"metal", "effects":{"bridge":"powered"}},
	"service_soil": {
		"point":P.line_far+Vector3(4.85,.59,1.8), "size":Vector3(.12,.52,.62),
		"feet":P.line_far, "tag":"soil", "material":"soil", "effects":{"seed":"sprouted"}},
	# Inboard of the left banner post, outside the sparring boom's arc.
	"service_handle": {
		"point":P.guard+Vector3(1.5,.96,-3.35), "size":Vector3(.12,.64,.50),
		"feet":P.guard+Vector3(-.6,0,-3.18), "tag":"handle", "material":"metal",
		"effects":{"latch":"pulled","anchor":"pulled"}},
}

var _action: Action
var _gear: Action.Loadout
var _session := -1
var _states := {}
var _pending := {}


func reset() -> void:
	_action = null
	_gear = null
	_session = -1
	_states.clear()
	_pending.clear()


func _live() -> bool:
	if _action and _action.training_kit() == _gear and _gear.session() == _session:
		return true
	reset()
	return false


func bind(action: Action) -> bool:
	if action == _action and _live():
		return true
	reset()
	# Borrowed ids and ticket numbers can coincide on two different pilots.
	if not action or not action.training_kit():
		return false
	_action = action
	_gear = action.training_kit()
	_session = _gear.session()
	return true


func belongs(gear: Action.Loadout, ticket: int) -> bool:
	return _gear == gear and _session == ticket


func accepts(action: Action) -> bool:
	return action != null and action == _action and _live()


# A changed flag also carries its local impact point, e.g. lit_at. A line
# and beacon can coexist. Both ways of pulling the lever share one detent.
func state(id: String) -> Dictionary:
	if not TARGETS.has(id):
		return {}
	_live()
	var view: Dictionary = _states.get(id,{}).duplicate()
	for flag: String in TARGETS[id].effects.values():
		if not view.has(flag):
			view[flag] = false
	return view


static func bounds(id: String) -> AABB:
	var size: Vector3 = TARGETS[id].size
	return AABB(TARGETS[id].point-Vector3(0,size.y,size.z)*.5,size)


static func at(id: String, feet: Vector3) -> bool:
	if not feet.is_finite() or not TARGETS.has(id):
		return false
	var d: Vector3 = feet-TARGETS[id].feet
	if id == "service_handle":
		return absf(d.y) <= .14 and absf(d.z) <= .35 and absf(d.x) <= .65
	return Contact.at_line(feet) and absf(d.z) <= 1.13


# Sight can converge on a fixture but grants no permission. Preserve a
# nearer plate, screen, floor or blocked muzzle, including ties at the face.
static func ray(a: Vector3, b: Vector3, prior: Dictionary = {}) -> Dictionary:
	if not a.is_finite() or not b.is_finite() or a.distance_squared_to(b) < .00000001:
		return prior
	if not prior.is_empty() and not prior.get("position") is Vector3:
		return prior
	var best := INF if prior.is_empty() else a.distance_squared_to(prior.position)
	var hit := prior
	for id: String in TARGETS:
		var box := bounds(id)
		var p: Variant = a if box.has_point(a) else box.intersects_segment(a,b)
		if p is Vector3 and a.distance_squared_to(p) < best:
			best = a.distance_squared_to(p)
			hit = {"fixture":id,"position":p,"clear":false,"allowed":false,
					"fraction":sqrt(best)/a.distance_to(b)}
	return hit


func trace(e: Dictionary, frame: Transform3D, feet: Vector3, prior: Dictionary = {}) -> Dictionary:
	_pending.clear()
	if e.get("zone") != "range" or e.get("token",0) <= 0 or not frame.is_finite() \
			or e.get("kind","") not in ["shot","flight","sweep"]:
		return prior
	var hit: Dictionary
	if e.kind == "sweep":
		if not prior.is_empty() or e.sku not in ["whip","chain"]:
			return prior
		hit = _hook(e,frame)
	elif e.kind in ["shot","flight"]:
		var pose := Contact.release_frame(e,frame)
		if not Contact._muzzle(pose.origin) or pose.basis.z.x >= 0.:
			return prior
		# Use the retained launch frame and this flight segment only. No
		# chord from the original muzzle, no second application of scatter.
		var flying: bool = e.kind == "flight"
		var a: Vector3 = pose*e.from if flying else pose.origin
		var b: Vector3 = pose*e.to if flying else a-pose.basis.z*e.reach
		hit = ray(a,b,prior)
		if is_same(hit,prior):
			return hit
		var face: Vector3 = TARGETS[hit.fixture].point
		if a.x >= face.x or absf(hit.position.x-face.x) > .0001 or (flying and e.back):
			return hit
		hit.distance = lerpf(e.start,e.end,hit.fraction) if flying else a.distance_to(hit.position)
		hit.angle = 0.
		hit.height = 0.
	else:
		return prior
	if hit.is_empty() or not _live() or not at(hit.fixture,feet):
		return hit
	var spec: Dictionary = TARGETS[hit.fixture]
	if not spec.effects.has(e.effect) or spec.tag not in Action.Contacts.WORK.get(e.effect,[]):
		return hit
	var item := _gear.item(e.id)
	if item.get("source") != "loan" or item.sku != e.sku:
		return hit
	var move := Catalog.move(e.sku,"alt",e.step)
	if move.is_empty() or move.effect != e.effect or move.mode != e.mode \
			or (e.kind == "flight") != (move.mode == "projectile"):
		return hit
	hit.merge({"service":true,"kind":"object","practice":true,"id":hit.fixture,
			"clear":true,"allowed":true,"tag":spec.tag,"material":spec.material,
			"normal":Vector3.LEFT,"instance":e.id,"swing":e.swing},true)
	_pending = {"event":e.duplicate(),"hit":hit,"expected":hit.duplicate()}
	return hit


static func _hook(e: Dictionary, frame: Transform3D) -> Dictionary:
	var m := Catalog.move(e.sku,"alt",e.step)
	if m.is_empty() or e.effect != m.effect or e.mode != "sweep" or not (e.start >= 0.
			and e.start < e.end and e.end <= 1.) or not Catalog.curve(m,e.start).is_equal_approx(e.from) \
			or not Catalog.curve(m,e.end).is_equal_approx(e.to):
		return {}
	var face: Vector3 = TARGETS.service_handle.point
	var a := frame.origin
	if not Layout.BOUNDS.ring.has_point(a) or a.x >= face.x:
		return {}
	var box := bounds("service_handle")
	# The flexible line leaves the handle along local +Y. Its 113 degree
	# downstroke crosses the receiver as the links uncoil. The horizontal
	# 22 degree fan alone would catch it while the line is still overhead.
	var beat := {"sku":e.sku,"move":m,"phase":"active","t":0.}
	var count := maxi(1,ceili((e.end-e.start)*36.))
	for i in count+1:
		beat.t = lerpf(e.start,e.end,float(i)/count)
		var direction := Gesture._swing(beat,1.).basis.y
		var tip := direction*Catalog.curve(m,beat.t).length()
		var b := frame*tip
		if b.x < face.x:
			continue
		var f := (face.x-a.x)/(b.x-a.x)
		var local := tip*f
		var p := a.lerp(b,f)
		p.x = face.x
		if local.length() < m.near or local.length() > m.reach or not box.has_point(p):
			continue
		return {"fixture":"service_handle","position":p,"clear":false,"allowed":false,
				"fraction":f,"distance":local.length(),"height":local.y,
				"angle":rad_to_deg(atan2(local.x,-local.z))}
	return {}


# Synchronous, after cover checks. Only this Action can spend its ticket;
# neither a sight ray nor an externally constructed result operates a prop.
func contact(e: Dictionary, hit: Dictionary) -> Dictionary:
	if not _live() or _pending.is_empty() or not is_same(_pending.hit,hit) \
			or hit != _pending.expected or e != _pending.event:
		return {"ok":false,"reason":"denied"}
	_pending.clear()
	var result := _action.contact(e.token,hit)
	if not result.ok:
		return result
	if not result.training or result.zone != "range" or result.id != hit.id or result.sku != e.sku \
			or result.instance != e.id or result.swing != e.swing or result.effect != e.effect \
			or result.health_loss != 0. or result.shield_loss != 0.:
		return {"ok":false,"reason":"denied"}
	var flag: String = TARGETS[hit.id].effects[result.effect]
	var row: Dictionary = _states.get(hit.id,{})
	if row.has(flag):
		return {"ok":false,"reason":"duplicate"}
	row[flag] = true
	row[flag+"_at"] = hit.position
	_states[hit.id] = row
	result.service = flag
	return result
