# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Host-only contact geometry. No IDs, paths or damage are submitted by
## the shooter. Every ray picks the first visible surface in this tick.
const Field = preload("../school_range/expedition.gd")
const Wire = preload("wire.gd")
const Contact = preload("../practice_art/contact.gd")
const Contacts = Wire.Action.Contacts
const STEP := .05
const MISS := 0
const RANGE := 1
const WALL := 2
const HIT := 3
const CONTROL := 4
const MARK := 1
const DISCHARGE := 2
const STOP := 4
const DOWN := 8
const PUSH := 16
var contacts := Contacts.new()
var launch := Transform3D.IDENTITY
var feet := Vector3.ZERO
var move := {}
var event := {}
var touched := {}
var birth := 0
var ticket := 0
var actor := ""
var seen := false
var ended := false
var result := []



func begin(id: String, seq: int, t: int, frame: Transform3D, position: Vector3, m: Dictionary,
		e: Dictionary, permits: Contacts) -> void:
	actor=id
	ticket=seq
	birth=t
	launch=frame
	feet=position
	move=m
	event=e.duplicate()
	if move.mode=="sweep": event.kind="sweep"
	contacts=permits


func _report(world, outcome: int, point: Vector3, target := 0, flags := 0, hp := 0., shield := 0.) -> void:
	if seen and outcome < HIT: return
	if not result.is_empty() and outcome < HIT and outcome <= result[2]: return
	if outcome >= HIT:
		seen = true
		if result and result[2] >= HIT:
			result[2] = HIT if outcome==HIT or result[2]==HIT else CONTROL
			result[5] |= flags
			result[7] += roundi(hp*100.)
			result[8] += roundi(shield*100.)
			result[9] += 1
			return
	result = [ticket,world.tick,outcome,Wire.Catalog.IDS.find(move.sku),world.MOVES.find(Field.shared_move(event)),
		flags,target,roundi(hp*100.),roundi(shield*100.),int(seen)] + world.pack(launch.origin) + world.pack(point)


func _touch(world, e: Dictionary, id: int, at: Vector3, distance: float, angle := 0., height := 0.) -> void:
	var foe = world.weapon_body(id)
	if foe == null or foe.state.evade > 0. or foe.pools.health <= 0.: return
	var centre: Vector3 = world.entities[id].p
	if not world.reachable(feet+Vector3.UP*.94,centre):
		_report(world,WALL,at)
		return
	var target := Field.target(foe,at,distance,angle,height,str(id))
	var effect := Field.resolve(contacts,e,foe,target)
	if not effect.ok:
		if effect.get("reason") == "range": _report(world,RANGE,at)
		return
	var hp: float = foe.pools.health
	var guard: float = foe.pools.shield
	if effect.power > 0.:
		world.weapon_hit(actor,id,foe,Field.effect(e,foe,effect))
	elif effect.mark:
		foe.state.marked = effect.status_time
	var loss: float = hp-foe.pools.health
	var absorbed: float = guard-foe.pools.shield
	if effect.power > 0. and loss+absorbed <= 0.: return
	var flags := MARK if effect.mark else 0
	if effect.discharged: flags |= DISCHARGE
	if foe.pools.health <= 0.:
		flags |= DOWN
	else:
		if effect.power > 0. or not is_zero_approx(effect.push) or effect.lift > 0.:
			if Field.response(foe,effect,world.tick*STEP,id,world.arms.rest,world.weapon_gust.bind(id,foe,feet,at)):
				flags |= STOP
				if foe.gust_end.is_finite(): flags |= PUSH
		world.weapon_sync(id,foe)
	_report(world,HIT if loss+absorbed > 0. else CONTROL,at,id,flags,loss,absorbed)


func _ray(world, e: Dictionary) -> void:
	var pose := Contact.release_frame(e,launch)
	var flying: bool = e.kind == "flight"
	var start: Vector3 = pose * e.from if flying else pose.origin
	var end: Vector3 = pose * e.to if flying else pose.origin - pose.basis.z*move.reach
	var chosen := 0
	var nearest := INF
	var beyond := false
	for id: int in world.entities:
		var p: Vector3 = world.entities[id].p
		var size: float = world.weapon_radius(id)
		var fraction := Field.entry(start,end,p,size)
		if fraction < nearest:
			chosen = id
			nearest = fraction
		elif not flying and is_finite(Field.entry(start,start-pose.basis.z*140.,p,size)):
			beyond = true
	var at := start.lerp(end,nearest) if chosen else end
	if not world.reachable(start,at):
		contacts.contact(e.token,{"clear":false})
		ended = flying
		_report(world,WALL,world.weapon_stop(start,at))
		return
	if chosen:
		var distance := lerpf(e.start,e.end,nearest) if flying else start.distance_to(at)
		_touch(world,e,chosen,at,distance)
		if flying and move.mode != "return": ended = true
	elif not flying:
		_report(world,RANGE if beyond else MISS,end)
	elif move.mode != "return" and e.end >= move.reach-.0001:
		for id: int in world.entities:
			if is_finite(Field.entry(end,end-pose.basis.z*112.,world.entities[id].p,world.weapon_radius(id))):
				beyond = true
		_report(world,RANGE if beyond else MISS,end)


func _exposed(offset: Vector3, world) -> bool:
	var at := launch*offset
	if world.reachable(launch.origin,at): return true
	if not seen and result.is_empty():
		_report(world,WALL,world.weapon_stop(launch.origin,at))
	return false


func _blade(world, lo: float, hi: float) -> void:
	var e := event.duplicate()
	contacts.sweep(move,e,lo,hi,touched)
	var clear := _exposed.bind(world)
	for id: int in world.entities.keys():
		if touched.has(str(id)): continue
		var centre: Vector3 = launch.affine_inverse()*world.entities[id].p
		var offset := Field.edge(e,move,centre,world.weapon_radius(id),clear)
		if not offset.is_finite(): continue
		var at := launch*offset
		_touch(world,e,id,at,offset.length(),rad_to_deg(atan2(offset.x,-offset.z)),offset.y)


func emit(world, events: Array, covered: bool) -> void:
	if covered or not world.reachable(feet+Vector3.UP*.94,launch.origin):
		ended = true
		_report(world,WALL,launch.origin)
		return
	if move.mode in ["return","projectile","sweep"]: return
	for e: Dictionary in events:
		if e.kind == "shot": _ray(world,e)
	ended = true
	if not result: _report(world,MISS,launch.origin-launch.basis.z*move.reach)


func advance(world) -> void:
	var age: float = (world.tick-birth)*STEP
	if age <= 0.: return
	contacts.tick(STEP)
	if move.mode == "sweep":
		_blade(world,clampf((age-STEP)/move.active,0.,1.),minf(age/move.active,1.))
		ended = age >= move.active
	else:
		var events: Array[Dictionary] = []
		contacts.fly(events)
		for e: Dictionary in events:
			_ray(world,e)
			if ended: break
		ended = ended or contacts._flights.is_empty()
	if ended and not seen: _report(world,MISS,launch.origin-launch.basis.z*move.reach)


# A handover carries the launch, age and spent contacts, never calculated
# damage. Contacts.fly recreates the exact segment after the last host tick.
func snapshot() -> Array:
	var out := []
	var back := []
	if move.mode == "sweep":
		out=touched.keys()
	elif contacts._flights:
		out=contacts._flights[0].out.keys()
		back=contacts._flights[0].back.keys()
	var offset: Vector2 = event.get("offset",Vector2.ZERO)
	var p := [ticket,birth,Wire.serial(event.id),Wire.Catalog.IDS.find(move.sku),
		Wire.COMMANDS.find(move.command),move.step,roundi(move.charge*Wire.CHARGE),
		Wire.parts(event.mods),event.wear,event.get("round",1),
		int(event.aiming),int(event.airborne),event.swing,Field.Elements.BASE.find(event.coating.capitalize()),int(seen),roundi(offset.x*10000.),roundi(offset.y*10000.)]
	return [p+Wire.vec(feet)+Wire.vec(launch.origin-feet)+Wire.vec(launch.basis.get_euler(),Wire.ANGLE),
		Wire.numbers(out),Wire.numbers(back)]


func restore(key: String, row: Variant, tick: int, seq: int, serial: int) -> bool:
	if not row is Array or row.size()!=3 or not Wire.ints(row[0],26): return false
	var p := Wire.numbers(row[0])
	if p[0]<1 or p[0]>seq or p[1]<0 or p[1]>tick or tick-p[1]>80 or p[5]<1 or p[5]>3 \
			or p[9]<1 or p[9]>256 or p[6]<0 or p[6]>Wire.CHARGE or p[10] not in [0,1] or p[11] not in [0,1] or p[12]<1 \
			or p[13]<-1 or p[13]>=Field.Elements.BASE.size() or p[14] not in [0,1] or abs(p[15])>1000000 or abs(p[16])>1000000:
		return false
	var d := [1,Wire.DRAW,Wire.BODY if p[2]==0 else 0,p[2],p[3],p[7],0,0,p[8],0,p[4],p[12],maxi(0,p[2])]
	if not Wire.valid_draw(d): return false
	var m := Wire.move(d,p[5],p[6])
	if m.is_empty() or m.mode not in ["sweep","return","projectile"] or (p[6]>0 and m.hold<=0.): return false
	var motor := Wire.Action.new()
	motor._move=m
	motor._wear_penalty({"condition":p[8]})
	var pos := Wire.point(p,17)
	var offset := Wire.point(p,20)
	if pos.length()>850. or offset.distance_to(Vector3.UP)>2.5 or Wire.point(p,23,Wire.ANGLE).length()>5.: return false
	var frame := Transform3D(Basis.from_euler(Wire.point(p,23,Wire.ANGLE)),pos+offset)
	var e := {"kind":"shot","mode":m.mode,"effect":m.effect,"sku":m.sku,"step":m.step,
		"zone":"field","id":Wire.instance(p[2]),"round":p[9],"aiming":bool(p[10]),"airborne":bool(p[11]),"swing":p[12],
		"coating":"" if p[13]<0 else Field.Elements.BASE[p[13]].to_lower(),
		"offset":Vector2(p[15],p[16])*.0001,"mods":Wire.fittings(p[7]),"wear":p[8]}
	begin(key,p[0],p[1],frame,pos,m,e,Contacts.new())
	seen=bool(p[14])
	var age: float = (tick-birth)*STEP
	if m.mode=="sweep":
		if age>=m.active or row[2]!=[]: return false
	else:
		contacts.shot(m,e,0.)
		contacts.tick(age)
		var past: Array[Dictionary] = []
		contacts.fly(past)
		if contacts._flights.is_empty(): return false
	for leg in [1,2]:
		var ids: Variant = row[leg]
		if not ids is Array or ids.size()>Contacts.MAX_CONTACTS or not Wire.ints(ids,ids.size()): return false
		var hits := touched
		if m.mode!="sweep": hits=contacts._flights[0].out if leg==1 else contacts._flights[0].back
		for id in ids:
			var label := str(int(id))
			if id<1 or id>serial or hits.has(label): return false
			hits[label]=true
	return true
