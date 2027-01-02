# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Same clock and sender identity as Crown's original spell journal.
const Rack = preload("rack.gd")
const Wire = Rack.Wire
const Path = preload("path.gd")
var racks := {}
var paths: Array[Path] = []
var receipts := {}
# The 8 Hz shore feed can carry several releases between two frames.
const HISTORY := 4
var _recent := {}
var rest := {}


func forget(key: String) -> void:
	racks.erase(key)
	receipts.erase(key)
	_recent.erase(key)
	for path in paths.duplicate():
		if path.actor == key: paths.erase(path)


func chamber(key: String) -> Rack:
	if not racks.has(key): racks[key]=Rack.new()
	return racks[key]


func _publish(path: Path) -> void:
	if path.result.is_empty(): return
	var rows: Array = _recent.get(path.actor,[])
	rows.append(path.result)
	while rows.size() > HISTORY: rows.pop_front()
	_recent[path.actor] = rows
	receipts[path.actor] = path.result
	path.result = []


func recent(key: String) -> Array:
	return _recent.get(key,[])


static func _reject(clock: Array, cmd: Array) -> bool:
	# Keep the previous chamber and its receipts intact. USE references
	# the exact draw serial, so the rejected binding cannot release it.
	clock[0]=int(cmd[0])
	return true


func command(world, key: String, feet: Vector3, cmd: Array, clock: Array) -> bool:
	if not world.weapon_allowed(key,feet):
		clock[0] = int(cmd[0])
		return true
	var held := chamber(key)
	if cmd[1] == Wire.DRAW:
		if clock[1] > world.tick: return false
		if not held.open(cmd,world.tick): return _reject(clock,cmd)
		clock[0]=int(cmd[0])
		return true
	if not Wire.valid_release(cmd): return false
	var wear: int = held.drawn[Wire.D.WEAR] if held.drawn else 0
	var shot := held.discharge(cmd,world.tick,clock)
	if shot.get("wait",false): return false
	clock[0]=int(cmd[0])
	if shot.is_empty() or shot.move.mode=="reload": return true
	var motor: Wire.Action = shot.action
	var m: Dictionary = shot.move
	var path := Path.new()
	var e: Dictionary = shot.events[0] if m.mode=="sweep" else shot.events[1]
	e.wear = wear
	e.mods = motor._kit.current().mods
	path.begin(key,clock[0],world.tick,Wire.frame(cmd,feet),feet,m,e,motor._contacts)
	path.emit(world,shot.events,bool(int(cmd[Wire.U.FLAGS]) & Wire.COVER))
	_publish(path)
	if not path.ended: paths.append(path)
	world.weapon_growth(feet)
	return true


func step(world) -> void:
	for rows: Array in _recent.values():
		while rows.size()>1 and world.tick-rows[0][1]>24: rows.pop_front()
	for id in rest.keys():
		if rest[id] <= world.tick*Path.STEP or not world.entities.has(id): rest.erase(id)
	for path: Path in paths.duplicate():
		# A missing pose cannot cancel a projectile already released. No
		# fresh input is accepted without a current pilot in the room.
		path.advance(world)
		_publish(path)
		if path.ended:
			paths.erase(path)
			world.weapon_growth(path.feet)


func snapshot(actions: Dictionary) -> Array:
	if racks.is_empty() and rest.is_empty(): return []
	var roster := actions.keys()
	roster.sort()
	var peers := []
	for key in roster:
		if not racks.has(key): continue
		var flying := []
		for path: Path in paths:
			if path.actor == key: flying.append(path.snapshot())
		peers.append([roster.find(key),racks[key].snapshot(),recent(key).duplicate(true),flying])
	var cooling := []
	for id in rest: cooling.append([id,ceili(rest[id]/Path.STEP)])
	return [peers,cooling]


static func valid_receipt(row: Variant, seq: int, tick: int, serial: int) -> bool:
	if not Wire.ints(row,16) or row[0]<1 or row[0]>seq or row[1]<0 or row[1]>tick: return false
	if row[2]<0 or row[2]>Path.CONTROL or row[3]<0 or row[3]>=Wire.Catalog.IDS.size() \
			or row[4]<0 or row[4]>5 or row[5]<0 or row[5]>31 or row[6]<0 or row[6]>serial \
			or row[7]<0 or row[7]>400000 or row[8]<0 or row[8]>400000 or row[9]<0 or row[9]>32: return false
	if (row[2]>=Path.HIT) != (row[6]>0 and row[9]>0): return false
	for n in row.slice(10):
		if absf(n)>85000: return false
	return true


func restore(raw: Variant, actions: Dictionary, tick: int, serial: int) -> bool:
	if raw == []: return true
	if not raw is Array or raw.size()!=2 or not raw[0] is Array or raw[0].size()>4 \
			or not raw[1] is Array or raw[1].size()>24: return false
	var roster := actions.keys()
	roster.sort()
	for peer in raw[0]:
		if not peer is Array or peer.size()!=4 or not Wire.ints([peer[0]],1) or peer[0]<0 or peer[0]>=roster.size(): return false
		var key: String = roster[int(peer[0])]
		var seq := int(actions[key][0])
		if racks.has(key) or not chamber(key).restore(peer[1],tick,seq): return false
		if not peer[2] is Array or peer[2].size()>HISTORY: return false
		var previous := -1
		_recent[key]=[]
		for note in peer[2]:
			if not valid_receipt(note,seq,tick,serial) or note[1]<previous: return false
			previous=int(note[1])
			receipts[key]=Wire.numbers(note)
			_recent[key].append(receipts[key])
		if not peer[3] is Array or peer[3].size()>6: return false
		var ids := {}
		for row in peer[3]:
			var path := Path.new()
			if not path.restore(key,row,tick,seq,serial) or ids.has(path.ticket): return false
			ids[path.ticket]=true
			paths.append(path)
	for record in raw[1]:
		if not Wire.ints(record,2) or record[0]<1 or record[0]>serial or rest.has(int(record[0])) \
				or record[1]<0 or record[1]>tick+120: return false
		rest[int(record[0])]=int(record[1])*Path.STEP
	return true
