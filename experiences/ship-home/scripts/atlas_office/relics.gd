# SPDX-License-Identifier: GPL-3.0-or-later
extends "catalog.gd"
## Reconstruct a recommended walk, not an invented history of the order
## in which an explorer visited independent layers or habitat controls.


static func r(line: String) -> String:
	return L.t(line, "frontier-relic")


static func xz(p: Vector3) -> String:
	return "X %d   Z %d m" % [roundi(p.x), roundi(p.z)]


static func describe(f, entry: Dictionary, m) -> void:
	if entry.style == "excavation":
		_dig(f, entry, m)
	elif f.job == E.LEVELS:
		_lifts(f, m)
	else:
		_collection(f, entry, m)


static func _dig(f, entry: Dictionary, m) -> void:
	var names := []
	var fields := []
	var stamps := []
	var points := PackedVector2Array()
	var gate: Vector3 = m.nodes[m.stops.gate].p
	var core: Vector3 = m.nodes[m.stops.crown].p
	points.append(Vector2(gate.x, gate.z))
	for i in 2:
		var n: Dictionary = m.nodes[m.circuit[i]]
		names.append(r(n.name))
		fields.append(r(m.LABELS[m.laws[i]]))
		stamps.append(r("%d cycles  ·  %s") % [entry.age * 100 - i * 70, names[i]])
		points.append(Vector2(n.p.x, n.p.z))
	points.append(Vector2(core.x, core.z))
	var art := {"dig": points}
	if f.job == E.LAW:
		var wind: int = m.laws.find(1)
		var z := roundi(points[wind + 1].y)
		var end := roundi(core.z)
		f.verify(t("Where can you jump higher?"), [names[0] + "  ·  " + fields[0], names[1] + "  ·  " + fields[1]],
				names[1 - wind], [names[wind]])
		f.verify(t("How far along +Z to the resonator?"), [names[wind] + "   Z %d m" % z, r("Resonator") + "   Z %d m" % end],
				"%d m" % (end - z), ["%d m" % (end + z), "%d m" % end])
	else:
		f.verify(t("File the older layer first"), stamps, names[0] + " → " + names[1], [names[1] + " → " + names[0]])
		_fold(f, gate, core)
	for i in 2:
		var side: String = ["A", "B"][i] + "  ·  " + names[i]
		if f.job == E.LAW:
			var effect := r("Low gravity  ·  Higher jumps") if m.laws[i] == 0 else r("Tail current  ·  Faster to core")
			f.leaf(side, fields[i], [xz(m.nodes[m.circuit[i]].p), effect,
					"g × 0.42" if m.laws[i] == 0 else "+Z  →  " + xz(core),
					r("Dampen  ·  %s") % fields[i] + "  /  " + r("Restore  ·  %s") % fields[i]], art)
		else:
			var trace: String = m.Clusters.PURPOSES[entry.purpose][i + 3]
			f.leaf(side, r(entry.label), [stamps[i], r(trace), r("Resonator") + "  ·  " + xz(core)], art)


static func _fold(f, gate: Vector3, core: Vector3) -> void:
	var dock := t("Landing pad") + "   Z 0 m"
	var mark := r("Return gate") + "   Z %d m" % roundi(gate.z)
	var top := r("At the crown") + "   Z %d m" % roundi(core.z)
	f.verify(t("Plot the last leg from the gate to the landing pad"), [top, mark, dock],
			"−Z   %d m" % roundi(gate.z), ["+Z   %d m" % roundi(gate.z), "−Z   %d m" % roundi(gate.z + 10)])
	f.leaf(r("Return gate"), r("Follow the pier to your ship"), [top, mark, dock], {"route": [r("Return gate"), r("Ship")]})


static func _collection(f, entry: Dictionary, m) -> void:
	var ark: bool = entry.style in ["reef", "canopy"]
	var start := 0 if ark else 1
	for i in range(start, m.decks):
		var a: int = m.tier[i].pump if ark else m.circuit[i * 2 - 1]
		var b: int = m.tier[i].nest if ark else m.circuit[i * 2]
		var p: Vector3 = m.nodes[a].p
		var q: Vector3 = m.nodes[b].p
		var first := r("Tide lock" if m.reef else "Solar vane") if ark else r(m.GLYPHS[m.nodes[a].glyph])
		var second := r("Nursery" if m.reef else "Orchard") if ark else r(m.GLYPHS[m.nodes[b].glyph])
		var order := first + " → " + second
		var use := r("Call a sailfin" if m.reef else "Call a lantern moth") if ark else r("Read circuit")
		f.leaf("%02d  ·  " % (i + 1) + r(entry.label), order, [first + "   " + xz(p), second + "   " + xz(q), use],
				{"route": [first, second]})
		if i == m.decks - 1:
			if ark:
				f.verify(t("Locate the habitat control"), [first + "   " + xz(p), second + "   " + xz(q), use], xz(p), [xz(q)])
			else:
				var labels := "1   " + r(m.GLYPHS[0]) + "      2   " + r(m.GLYPHS[1])
				var dial := "%d → %d" % [1 + m.nodes[a].glyph, 1 + m.nodes[b].glyph]
				f.verify(t("Decode the top relay pair"), [labels, r("Ignition") + " … " + dial], order, [second + " → " + first])
	_fold(f, m.nodes[m.stops.gate].p, m.nodes[m.stops.crown].p)


static func _lifts(f, m) -> void:
	var heights := PackedInt32Array([0])
	var rises := PackedStringArray()
	for i in range(1, m.decks):
		var lower: int = m.floors[i - 1][-1]
		var upper: int = m.lifts[lower]
		var p: Vector3 = m.nodes[upper].p
		var rise := roundi(p.y - m.nodes[lower].p.y)
		rises.append(str(rise))
		heights.append(roundi(p.y))
		var floor_name := r("Lift ↑ %d") % (i + 1)
		var down := r("Lift ↓ %d") % i
		var lines := [floor_name + "   +%d m" % rise, xz(p), down + "   −%d m" % rise]
		f.leaf(floor_name, "Y  %d → %d m" % [heights[-2], heights[-1]], lines, {"levels": heights, "floor": i})
	var top := heights[-1]
	var ascent := " + ".join(rises) + " m"
	f.verify(t("Total rise from the dock"), ["Y 0 m", ascent], "%d m" % top, ["%d m" % (top + 2), "%d m" % (top - 3)])
	var stop: int = 1 + f.id % (m.decks - 1)
	var next: Vector3 = m.nodes[m.floors[stop][-1]].p
	var back: Vector3 = m.nodes[m.floors[stop][0]].p
	var label := r("Lift ↓ %d") % stop
	f.verify(t("Locate the descent"), [label + "   " + xz(back), r("Return gate") + "   " + xz(m.nodes[m.stops.gate].p)], xz(back), [xz(next)])
	f.leaf(t("Lift section"), ascent, ["Y 0 → %d m" % top, r("Fold open  ·  Crown ↔ dock")], {"levels": heights, "floor": 0})
