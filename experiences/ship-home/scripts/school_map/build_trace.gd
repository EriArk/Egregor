# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Optional, read-only detail for a personal manifest already accepted by Board.
const Yard = preload("../keel_book/rules.gd")
const Regions = preload("../egregore_regions.gd")
const FIELDS := ["kit", "batch", "units", "inputs", "line"]
const INPUT := ["source", "good", "units", "tick"]
const WORK := ["stage", "worker", "tick", "wage"]
const GOODS := ["food", "medical", "components"]


static func _port(value: Variant) -> int:
	if value is String:
		for id: int in Regions.PORT_CONTACT:
			if id != Yard.HOME and value == "port-%d" % id:
				return id
	return -1


static func _job(row: Dictionary, i: int) -> bool:
	# A volunteer assignment pays zero when the fund cannot cover the rate.
	return row.stage is String and row.stage == Yard.STAGES[i + 1] \
		and row.worker is String and row.worker == Yard.WORKERS[i] \
		and Yard.whole(row.tick, 0, Yard.MAX_TOTAL) and Yard.whole(row.wage, 0, Yard.WAGES[i]) \
		and int(row.wage) in [0, Yard.WAGES[i]]


static func _line(rows: Variant, work: Variant, step: int) -> Array:
	if step < 1 or step >= Yard.STAGES.size() or not rows is Array or not work is Array \
			or rows.size() != step or work.size() != step:
		return []
	var result := []
	var turns := {}
	var tick := -1
	for i: int in step:
		var row = rows[i]
		var job = work[i]
		if not Yard.exact(row, WORK + ["turn"]) or not Yard.exact(job, WORK) \
				or not _job(row, i) or not _job(job, i) or int(row.tick) != int(job.tick) \
				or int(row.wage) != int(job.wage) or int(row.tick) < tick:
			return []
		if int(row.tick) != tick:
			tick = int(row.tick)
			turns.clear()
		# Other captains can occupy intervening turns at this same tick.
		var worker: String = Yard.WORKERS[i]
		if not Yard.whole(row.turn, int(turns.get(worker, 0)) + 1, Yard.MAX_TOTAL):
			return []
		turns[worker] = int(row.turn)
		result.append({"stage":Yard.STAGES[i + 1], "worker":worker, "tick":tick,
			"wage":int(job.wage), "turn":int(row.turn)})
	return result


static func _input(row: Variant, earliest: int, latest: int) -> Dictionary:
	if not Yard.exact(row, INPUT) or not row.good is String \
			or not Yard.whole(row.units, 1, Yard.MAX_TOTAL) or not Yard.whole(row.tick, earliest, latest):
		return {}
	var source := _port(row.source)
	var good := GOODS.find(row.good)
	if source < 0 or good < 0:
		return {}
	return {"source":source, "good":GOODS[good], "units":int(row.units), "tick":int(row.tick)}


static func project(yard: Dictionary, step: int) -> Variant:
	var build = yard.get("build")
	if not Yard.exact(build, FIELDS) or not build.inputs is Array or build.inputs.size() > 6 \
			or not Yard.whole(build.units, 0, Yard.MAX_TOTAL):
		return null
	var line := _line(build.line, yard.get("work"), step)
	if line.is_empty():
		return null
	# Board has checked the booking, material kind and refit flag. A refit
	# stays in the history even when a later delivery replaces the loan.
	var material: Dictionary = yard.material
	if not material.has_all(["tick", "cost", "source"]):
		return null
	var delivery: bool = material.kind == "delivery"
	var supplier := _port(material.source) if delivery else -1
	if delivery and (supplier < 0 or (material.get("lot") != null and not material.lot is String)):
		return null
	if not delivery and (material.source != null or material.get("lot") != null):
		return null
	var kit := 0
	var tick := 0
	var cost := 0
	if material.kind == null:
		if not material.refit or build.kit != null or material.tick != null or material.cost != null:
			return null
	else:
		if not Yard.whole(build.kit, 1, Yard.MAX_TOTAL) or not Yard.whole(material.tick, 0, Yard.MAX_TOTAL) \
				or not Yard.whole(material.cost, 0, Yard.MAX_TOTAL):
			return null
		kit = int(build.kit)
		tick = int(material.tick)
		cost = int(material.cost)
		if (material.refit and tick < line[0].tick) or (not material.refit and tick > line[0].tick):
			return null
		if material.kind == "founding" and (tick != 0 or cost != 0):
			return null
	var batch := 0
	var inputs := []
	if build.batch == null:
		# The server can have the kit but no longer find a matching shift.
		if int(build.units) != 0 or not build.inputs.is_empty():
			return null
	else:
		if not Yard.whole(build.batch, 1, Yard.MAX_TOTAL) or int(build.units) == 0 \
				or material.kind not in ["delivery", "production"]:
			return null
		batch = int(build.batch)
		var earliest := 0
		for row: Variant in build.inputs:
			var item := _input(row, earliest, tick)
			if item.is_empty() or (item.good == "components") != delivery:
				return null
			inputs.append(item)
			earliest = item.tick
		# One of the shipment's components went into this kit. Production
		# can draw entirely on public stock and have no traced inputs.
		if delivery and (inputs.size() != 1 or inputs[0].units != 1 or inputs[0].source != supplier):
			return null
	return {"kit":kit, "batch":batch, "units":int(build.units), "refit":material.refit,
		"tick":tick, "cost":cost, "inputs":inputs, "line":line}
