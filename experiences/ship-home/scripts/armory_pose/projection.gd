# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Optional visual channel beside CrewActivity. No inventory objects, owner,
## IDs, paths, user lettering, reserves, authority, world positions or events.
const Catalog = preload("../armory/catalog.gd")
const Harness = preload("harness.gd")
const PHASES := ["idle", "windup", "charge", "active", "recovery", "reload", "stagger"]
const COMMANDS := ["", "primary", "alt", "reload", "light", "heavy", "charge", "lunge", "dash",
	"launch", "air", "plunge", "finish", "block", "parry", "riposte", "dodge"]
const COUNT := 18


static func _id(item: Dictionary) -> int:
	return Catalog.IDS.find(item.get("sku", "")) + 1


static func pack(b: Dictionary, rack: Dictionary, carry: bool) -> Array:
	if b.is_empty() and (not carry or rack.is_empty()):
		return []
	var packet := [1, 0, 0, 0, 1, 0, 0, 0, 100, -1, 0, 100, 0, 0, int(carry)]
	if not b.is_empty():
		packet[1] = _id(b)
		packet[2] = PHASES.find(b.phase)
		packet[3] = COMMANDS.find(b.move.get("command", ""))
		packet[4] = b.move.get("step", 1)
		packet[5] = roundi(b.t * 100.)
		packet[6] = roundi(b.charge * 100.)
		packet[7] = roundi(b.aim * 100.)
		packet[8] = roundi(b.shoulder * 100.)
		packet[9] = -1 if b.fire < 0. else roundi(b.fire * 100.)
		packet[10] = roundi(b.kick * 100.)
		packet[11] = roundi(b.raise_weight * 100.)
		packet[12] = int(b.quick)
		packet[13] = int(b.sku in ["bow", "crossbow"] and b.level > 0.)
		if b.sku == "chakram":
			packet[13] = roundi(100. * b.get("distance", 0.))
	for slot: String in Harness.STATIONS:
		packet.append(_id(rack.get(slot, {})) if carry else 0)
	return packet


static func _item(code: int) -> Dictionary:
	return {} if code == 0 else {"sku":Catalog.IDS[code - 1]}


## A wire JSON number may arrive as a float. Check the bounds before casting.
## Invalid input decodes to {}, distinct from a valid empty (SDK) pose.
static func read(packet: Variant) -> Dictionary:
	if not packet is Array:
		return {}
	if packet.is_empty():
		return {"beat":{}, "rack":{}, "carry":false}
	if packet.size() != COUNT:
		return {}
	var n: Array[int] = []
	for i in COUNT:
		var value: Variant = packet[i]
		if not (value is int or value is float) or not is_finite(value) or absf(value) > 100.:
			return {}
		if value != int(value) or (value < 0 and i not in [8, 9]):
			return {}
		n.append(int(value))
	if n[0] != 1 or n[1] > Catalog.IDS.size() or n[2] >= PHASES.size() or n[3] >= COMMANDS.size() \
			or n[4] < 1 or n[4] > 3 or n[9] < -1 or maxi(n[12], n[14]) > 1:
		return {}
	var rack := {}
	for i in Harness.STATIONS.size():
		var code := n[15 + i]
		if code == 0:
			continue
		if n[14] == 0 or code > Catalog.IDS.size():
			return {}
		var item := _item(code)
		if item.sku == "hands" or Harness.station(item.sku) != Harness.STATIONS[i]:
			return {}
		rack[Harness.STATIONS[i]] = item
	var result := {"beat":{}, "rack":rack, "carry":n[14] == 1}
	if n[1] == 0:
		if n.slice(2, 14) != [0, 0, 1, 0, 0, 0, 100, -1, 0, 100, 0, 0] or rack.is_empty():
			return {}
		return result
	var sku: String = Catalog.IDS[n[1] - 1]
	var phase: String = PHASES[n[2]]
	var command: String = COMMANDS[n[3]]
	var move := {}
	if command != "":
		move = Catalog.move(sku, command, n[4], n[6] * .01)
		if move.is_empty() or phase in ["idle", "stagger"] or (phase == "reload") != (command == "reload"):
			return {}
		if phase == "charge" and move.hold <= 0.:
			return {}
	elif phase not in ["idle", "stagger", "recovery"]:
		return {}
	var bow := sku in ["bow", "crossbow"]
	var ring: bool = sku == "chakram" and move.get("mode", "") == "return" and phase in ["active", "recovery"]
	if not ring and n[13] > int(bow):
		return {}
	result.beat = {"sku":sku, "phase":phase, "move":move, "t":n[5] * .01, "charge":n[6] * .01,
		"aim":n[7] * .01, "shoulder":n[8] * .01, "fire":-1. if n[9] < 0 else n[9] * .01,
		"kick":n[10] * .01, "raise_weight":n[11] * .01, "quick":n[12] == 1,
		"level":float(n[13]) if bow else 1., "heat":0., "distance":n[13] * .01 if ring else 0.}
	return result
