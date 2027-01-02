# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Presentation only. The simulation and the profile never read this cursor.
const Path = preload("path.gd")
var _shown := {}


static func outcome(row: Array) -> Dictionary:
	var reason: String = ["wide","range","blocked","",""][int(row[2])]
	var bits := int(row[5])
	var loss := (int(row[7])+int(row[8]))*.01
	return {"ok":reason.is_empty(),"reason":reason,"sku":Path.Wire.Catalog.IDS[int(row[3])],
		"mark":bool(bits & Path.MARK),"discharged":bool(bits & Path.DISCHARGE),
		"health_loss":row[7]*.01,"shield_loss":row[8]*.01,"power":loss,
		"feedback":clampf(loss/48.,.12,1.),"surface":"field" if row[8]>0 else "glass",
		"control":row[2]==Path.CONTROL,"targets":int(row[9])}


func take(world) -> Array:
	var events := []
	for key in _shown.keys():
		if not world.actions.has(key): _shown.erase(key)
	for key in world.arms.receipts:
		# Both legs may land on the same command at different ticks.
		var seen: Array = _shown.get(key,[])
		var current := []
		for row: Array in world.arms.recent(key):
			var cursor := [row[0],row[1]]
			if cursor in current: continue
			current.append(cursor)
			if cursor not in seen and world.tick-row[1]<=24: events.append([key,row])
		_shown[key]=current
	return events


func show(world, r, local: String) -> void:
	for pair in take(world):
		var own: bool = pair[0]==local
		var row: Array = pair[1]
		var result := outcome(row)
		var a: Vector3 = r.to_global(world.unpack(row.slice(10,13)))
		var b: Vector3 = r.to_global(world.unpack(row.slice(13,16)))
		var tone: Color = r.FX.ICE if row[8]>0 else r.FX.GOLD
		if result.mark or result.discharged or result.control: tone=r.FX.VIOLET
		if not own and not result.control and row[4]<3:
			r.fx.thread(a,b,tone)
		if result.ok:
			if result.control or result.mark or result.discharged:
				r.fx.ripple(b,.46,tone)
			elif row[8]>0:
				r.fx.burst(b,tone,4)
			r.ship.sound.quay.practice(result,b)
		elif row[2]==Path.WALL:
			r.fx.burst(b,r.FX.GOLD,3)
		elif row[2]==Path.RANGE:
			r.fx.ripple(b,.16,r.FX.ICE)
		if own and r.ship.get("weapons") and r.ship.weapons.has_method("confirmed_weapon"):
			r.ship.weapons.confirmed_weapon(result)
