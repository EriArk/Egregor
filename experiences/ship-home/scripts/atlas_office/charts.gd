# SPDX-License-Identifier: GPL-3.0-or-later
extends "catalog.gd"
const Cut = preload("../geodes/cut.gd")
const Coast = preload("../atlas_coast.gd")


static func describe(f, book, plan, entry: Dictionary) -> void:
	var port: int = f.id - f.id % 6
	match f.job:
		E.COAST: _coast(f, book, entry)
		E.RETURN: _return_plot(f, book, port + 2, entry.p - plan.echoes[2].p)
		E.GUIDE: _guide(f, book, entry)
		E.PASSAGE: _ferry(f, book, port, entry.p - plan.echoes[0].p)


static func _coast(f, book, e: Dictionary) -> void:
	var coast := Coast.new(true)
	var rim := PackedVector2Array()
	var box := Rect2()
	for i in Coast.SEGMENTS:
		var a := TAU * i / Coast.SEGMENTS
		var p := coast.polar(a, e.land.radius * coast.headland(a, e.land.angle))
		rim.append(p)
		box = box.expand(p)
	var west := roundi(box.position.x)
	var east := roundi(box.end.x)
	var pad := roundi(Coast.PAD_FROM_CENTER.x)
	var bounds := "X   %d … %d m" % [west, east]
	var landing := "X %d   Z %d m" % [pad, Coast.PAD_FROM_CENTER.y]
	f.verify(t("Span across X"), [bounds, "Z   %d … %d m" % [roundi(box.position.y), roundi(box.end.y)]],
			"%d m" % (east - west), ["%d m" % east, "%d m" % absi(east + west)])
	f.verify(t("X offset from pad to eastern edge"), [t("Landing pad") + "  ·  " + landing, bounds],
			"+%d m" % (east - pad), ["+%d m" % (east + pad), "−%d m" % (east - pad)])
	var map := {"rim": rim, "pad": Coast.PAD_FROM_CENTER}
	var title := L.t(e.label, "atlas-sounding")
	f.leaf(title, t("Local grid"), [bounds, "Z   %d … %d m" % [roundi(box.position.y), roundi(box.end.y)],
			"%d × %d m" % [east - west, roundi(box.end.y) - roundi(box.position.y)]], map)
	f.leaf(t("Landing pad"), title, [landing, t("From the pad") + "   −X %d m   +X %d m" % [pad - west, east - pad],
			"−Z %d m   +Z %d m" % [Coast.PAD_FROM_CENTER.y - roundi(box.position.y), roundi(box.end.y) - Coast.PAD_FROM_CENTER.y]], map)
	if book.album.includes(f.id):
		var track: Array = book.Album.TRACKS[e.habitat.biome]
		f.leaf(t("Album"), book.Album.t(track[0]), [book.Album.t(track[1])], {"photo": e.habitat.biome})


# Local formation centres. Bearings use -Z as zero, clockwise toward +X.
# They are chart readings, never a promised safe straight flight or fuel cost.
static func bearing(d: Vector3) -> String:
	return "%03d°" % posmod(roundi(rad_to_deg(atan2(d.x, -d.z))), 360)


static func _azimuth(f, d: Vector3) -> void:
	var angle := posmod(roundi(rad_to_deg(atan2(d.x, -d.z))), 360)
	f.verify(t("Set the reciprocal bearing"), [t("Outbound") + "  ·  " + bearing(d), "−Z  000°    +X  090°"],
			"%03d°" % posmod(angle + 180, 360), [bearing(d), "%03d°" % posmod(angle + 90, 360)])


static func _leg(f, book, a: int, b: int, d: Vector3) -> void:
	var start: String = book.address(a)
	var end: String = book.address(b)
	f.leaf(end, bearing(d) + "   ·   %.2f km" % (d.length() / 1000.0),
			[start + " → " + end, "ΔX %+.0f    ΔY %+.0f    ΔZ %+.0f m" % [d.x, d.y, d.z],
			t("Straight line between centres. Allow for obstacles.")], {"vector": d, "heading": bearing(d)}, b)


static func _return_plot(f, book, ruin: int, d: Vector3) -> void:
	_azimuth(f, d)
	var y := roundi(d.y)
	f.verify(t("Find the height change on return"), [book.address(ruin) + " → " + book.address(f.id), "ΔY %+.0f m" % d.y],
			"ΔY %+d m" % -y, ["ΔY %+d m" % (y if y != 0 else 1), "ΔY %+d m" % (-y - 3)])
	_leg(f, book, ruin, f.id, d)
	_leg(f, book, f.id, ruin, -d)


static func _guide(f, book, e: Dictionary) -> void:
	var cave := Cut.new(e)
	var trail := cave.tread.slice(Cut.GATE, Cut.SPRING + 1)
	var seam := cave.seam - Cut.GATE
	var lengths := [0.0, 0.0]
	for i in range(1, trail.size()):
		lengths[int(i > seam)] += trail[i].distance_to(trail[i - 1])
	var a := roundi(lengths[0])
	var b := roundi(lengths[1])
	var ab := "A → B   %d m" % a
	var bc := "B → C   %d m" % b
	var stones: String = book.Springs.t("Mineral vein")
	var spring: String = book.Springs.t("Underground spring")
	var gate: String = book.Springs.t("Entrance to the cavern")
	f.verify(t("Length via the vein, to whole metres"), [ab, bc], "%d m" % (a + b), ["%d m" % a, "%d m" % absi(b - a)])
	var home := "C → B → A"
	var entrance := roundi(trail[0].y)
	var source_y := roundi(trail[-1].y)
	var dy := entrance - source_y
	var evidence := ["A  ·  " + gate + "   Y %d m" % entrance, "B  ·  " + stones, "C  ·  " + spring + "   Y %d m" % source_y]
	f.verify(t("Mark the way out via the vein"), evidence, home + "   ΔY %+d m" % dy,
			["A → B → C   ΔY %+d m" % -dy, home + "   ΔY %+d m" % (dy + 2)])
	var source: int = book.passengers.records[f.id]
	f.leaf(t("From"), book.Passengers.caption(book, f.id), [book.Passengers.caption(book, f.id), book.Springs.t("Find the cavern")],
			{"route": [book.address(source), book.address(f.id)]})
	var art := {"trail": trail, "seam": seam}
	f.leaf(stones, ab, ["A  ·  " + gate, "B  ·  " + stones, ab + "     " + bc], art)
	f.leaf(spring, home, ["C  ·  " + spring, home + "   %.1f m   ΔY %+d m" % [lengths[0] + lengths[1], dy],
			book.Springs.t("Follow the lights back to the entrance.")], art)


static func _ferry(f, book, port: int, d: Vector3) -> void:
	var lamps = book.Berths.Lights
	var order: Array = lamps.CALLS[lamps.pattern(port, f.id)]
	var signals := []
	var labels := []
	for i in 3:
		var name: String = book.Berths.t(lamps.LAMP_NAMES[order[i]])
		labels.append(name)
		signals.append("%d → %d m   ·   " % [lamps.BREAKS[i], lamps.BREAKS[i + 1]] + name)
	f.verify(t("Which lamp clears the middle leg?"), [signals[2], signals[0], signals[1]], labels[1], [labels[2], labels[0]])
	_azimuth(f, d)
	var active: int = book.berths.line(port)
	var current: bool = active == f.id
	var source: String = book.address(port)
	var stop: String = book.address(f.id)
	var state := t("In service") if current else t("Archived stop")
	var status := [book.Berths.t("Regular ferry"), source + " → " + book.address(active)]
	if current:
		status.append(book.berths.frequency(active))
	f.leaf(state, stop, status, {"route": [source, book.address(active)]}, port)
	f.leaf(stop, state, signals, {"lamps": order}, f.id if current else port)
	if current:
		_leg(f, book, f.id, port, -d)
