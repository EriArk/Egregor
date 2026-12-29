# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Survey in shore metres. The Atlas entrance and the nearest boarding circle
## can be different points of the same address (notably the park).
const District = preload("../nearshore/district.gd")
const IDS := ["depot", "green", "college", "residence", "utility", "forge"]
const LIFT := 6.4
const REVERSE := "forge"
const POSTS := [
	Vector3(0, 0, 1.65), Vector3(1.65, 0, 0), Vector3(0, 0, 1.65),
	Vector3(1.65, 0, 1.65), Vector3(0, 0, 1.65), Vector3(1.65, 0, 0)
]
# A control polygon per departure, excluding its two berths. The first
# and last straight cuts preserve the heading at the gate. The twin-ended
# car runs tail first from the works to the depot, north of the slipway.
const VIAS := [
	[Vector3(2, 10, 69), Vector3(2, 12, 66), Vector3(14, 15, 64),
		Vector3(75, 15, 64), Vector3(87, 13, 64), Vector3(87, 11, 59)],
	[Vector3(87, 15, 43), Vector3(87, 20, 32), Vector3(67, 24, 26),
		Vector3(38, 24, 25), Vector3(26, 24, 18), Vector3(26, 24, -5),
		Vector3(28, 24, -9), Vector3(28, 19, -12)],
	[Vector3(28, 13.2, -19.6), Vector3(26, 14, -21.32),
		Vector3(17, 16, -22), Vector3(-13, 16, -22)],
	[Vector3(-48, 16, -22), Vector3(-60, 15, -21.45)],
	[Vector3(-60, 15, -10), Vector3(-59, 17, 2), Vector3(-59, 16, 24)],
	[Vector3(-59, 12, 32), Vector3(-57, 18, 23), Vector3(-45, 23, 21),
		Vector3(-10, 23, 21), Vector3(-3, 22, 30), Vector3(-3, 18, 60),
		Vector3(2, 12, 71), Vector3(2, 9, 75)]
]

static func stops() -> Array[Dictionary]:
	var points := [
		District.ENTRIES.depot + Vector3.LEFT * 4.,
		District.JUNCTIONS.trampark,
		District.ENTRIES.college + Vector3.LEFT * 4.,
		District.JUNCTIONS.residential,
		District.ENTRIES.utility + Vector3.RIGHT * 4.,
		District.ENTRIES.forge + Vector3.RIGHT * 3.
	]
	var out: Array[Dictionary] = []
	for i in IDS.size():
		var id: String = IDS[i]
		var point: Vector3 = points[i]
		out.append({"id":id, "number":i+1, "next":IDS[(i+1)%IDS.size()],
			"point":point, "lever":point + POSTS[i], "title":District.PLACES[id],
			"domain":"school-map", "dock":point + Vector3.UP * LIFT,
			"via":VIAS[i], "reverse":id == REVERSE})
	return out
