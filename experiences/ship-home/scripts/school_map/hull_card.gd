# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One read-only sheet in the island book. The shared yard and the local
## yard have different clocks and accounts. Never splice their receipts.
const W = preload("words.gd")
const Record = preload("../pilot_card/entries.gd")
const Lots = preload("../keel_book/lots.gd")
const Rules = Lots.R
const Card = W.Card
const P = Card.Paper
const STOCK := {"founding":"Kit from opening stock", "market":"Kit from the market",
	"production":"Kit made at the yard", "delivery":"Kit from a shipment",
	"refit":"Training hull · Kit pending"}
const GOODS := ["Provisions", "Components", "Samples"]
const SERVER_GOODS := {"food":0, "components":1, "medical":2}


static func sheet(serial: String) -> Dictionary:
	return {"key":"wayfarer", "kind":"build", "title":W.t("Build record"),
		"symbol":"ship", "measure":W.book("Wayfarer") + " · " + serial,
		"page":"island", "focus":"yard"}


static func _local(report: Dictionary) -> Dictionary:
	var material: Dictionary = report.get("material", {})
	if not material.get("kind") in ["founding","production"]:
		return {}
	var work: Array = report.work
	var line := []
	for job: Dictionary in work:
		if job.remote:
			return {}
		line.append({"stage":job.stage,"worker":job.worker,"wage":job.wage,"tick":job.tick})
	var inputs := []
	var number := 0
	if material.kind == "production":
		# Use the completed, assigned batch, never the latest or running one.
		number = report.build_batch
		for row: Dictionary in material.batch.inputs:
			var note := ""
			if row.has("leg"):
				note = W.t("Alder service")
			elif row.get("carrier") == Lots.CAPTAIN:
				note = W.t("You delivered this")
			inputs.append({"source":row.source, "good":row.good, "units":row.used, "note":note})
	return {"line":line, "kit":0, "refit":false, "batch":number, "inputs":inputs,
		"units":Rules.Yard.OUTPUT if number > 0 else 0, "cost":material.cost}


static func _materials(body: Array[Dictionary], build: Dictionary, online: bool) -> void:
	if build.batch <= 0:
		return
	var title := W.L.t("Batch %d", "city-freight") % build.batch
	var use := W.t("One part from a batch of %d") % build.units
	body.append(Card.entry(title, P.HEAD, 19, "cargo", use))
	if build.inputs.is_empty():
		return
	body.append(Card.entry(W.t("Materials received"), P.HEAD, 18))
	for item: Dictionary in build.inputs:
		var name := W.contact(item.source)
		if not item.get("note", "").is_empty():
			name += " · " + item.note
		var good: int = SERVER_GOODS[item.good] if online else item.good
		var used := W.L.t(GOODS[good], "city-freight") + " × " + str(item.units)
		body.append(Card.entry(name, P.INK, 18, "", used))


static func _crew(body: Array[Dictionary], build: Dictionary, online: bool) -> int:
	var pay := 0
	body.append(Card.entry(W.t("Crew log"), P.HEAD, 20, "work"))
	for i: int in build.line.size():
		var step: Dictionary = build.line[i]
		var name := W.L.t(step.worker, "academy-day-talk")
		var label := W.book(Record.WORK[Rules.ACTIONS[i]])
		var stamp := W.t("Shift %d · No. %d") % [step.tick,step.turn] if online else Record.world_time(step.tick)
		pay += step.wage
		var task := "%s   %s · %s" % [stamp, label, name]
		body.append(Card.entry(task, P.INK, 18, "", W.credits(step.wage)))
	return pay


static func fill(row: Dictionary, report: Dictionary, online: bool, source: String) -> void:
	var body: Array[Dictionary] = []
	row.body = body
	row.detail_title = W.t("Shipyard · %s") % W.book("Threshold Isle")
	row.detail_icon = W.SYMBOLS.yard
	row.detail_note = W.t("No hull reservation on file")
	if not report.get("booked", false):
		row.status = source
		row.summary = W.t("No hull reservation on file")
		body.append(Card.entry(row.summary, P.INK))
		return
	row.status = W.t("Owner · You" if report.stage == "issued" else "Owner · Shipyard") + "\n" + source
	var action: String = Rules.ACTIONS[Rules.STAGES.find(report.stage) - 1]
	row.detail_note = W.book(Record.WORK[action])
	var trace = report.get("build") if online else _local(report)
	if not trace is Dictionary or trace.is_empty():
		row.summary = W.t("Open dispatch at the pier for the latest work and materials.")
		body.append(Card.entry(row.summary, P.INK))
		return
	var part: String = report.part if online else report.material.kind
	var lines := PackedStringArray([W.t(STOCK[part])])
	if trace.refit:
		row.detail_note = W.t("The yard will replace the training kit. You can keep flying."
			if trace.kit == 0 else "The yard has replaced the training kit. Your hull is unchanged.")
	if trace.kit > 0:
		lines.append(W.t("Kit %d") % trace.kit)
	_materials(body, trace, online)
	var wages := _crew(body, trace, online)
	if part != "refit":
		lines.append(W.t("Kit value · %s") % W.credits(trace.cost))
	lines.append(W.t("Crew pay · %s") % W.credits(wages))
	lines.append(W.t("Paid by the community"))
	row.summary = "\n".join(lines)
