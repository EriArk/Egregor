# SPDX-License-Identifier: GPL-3.0-or-later
extends "notice.gd"
## Rows for the existing counter sheet. Each offer keeps its actual destination
## and terms. A closed job is informative and never replaces a public service.
const Orders = preload("orders.gd")


static func entry(v) -> Array:
	var stamp := Orders.session(v)
	if stamp.is_empty():
		return []
	var book = v.ship.store.frontier
	var order: Dictionary = book.council.pending
	var label := t("Village escorts")
	var text := t("Walk our neighbours across the bridge. No fare, nothing to bring from your hold.")
	if not order.is_empty():
		label += " · " + t(JOBS[order.job])
		text = destination(book, order)
	return ["ward_open", label, {"session": stamp}, text]


static func start(v) -> Array:
	var rows := []
	var order: Dictionary = v.ship.store.frontier.council.pending
	if not order.is_empty():
		if Orders.arrived(v, order):
			rows = actions(order)
		else:
			rows.append(route(v, order))
		rows.append(["ward_cancel", t("Hand back the assignment"), order.duplicate(true),
				t("Hand it back and this walk won’t count. The services you’ve opened will keep running.")])
	elif v.contact == "town":
		rows.append(["ward_find", counter("desk"), {}, t("Ask at the trade post. You can walk the bridge or help with the shifts.")])
	else:
		for first: int in [Watch.PATH, Watch.ROUND]:
			var path := Watch.track(first)
			var label := Career.career_name(path)
			var tip := t("Walk from the quay to the village and see what the crossing needs." if first == 0 else "We need guides morning and evening. Can you draw up the roster?")
			var career: Career = v.ship.store.pilot.career
			var homecoming := return_note(career, path)
			if not homecoming.is_empty():
				tip += " " + homecoming
			rows.append(["ward_group", label, {"job": first, "track": path}, tip])
	return rows


static func route(v, order: Dictionary) -> Array:
	var book = v.ship.store.frontier
	var goal := Watch.goal(order)
	var where := destination(book, order)
	if goal == v.id:
		return ["ward_find", where, {}, clue(order) if order.step == 0 else t("Pass both bridge markers in order. Watch for the lights to turn green.")]
	if goal % 6 in book.lines(v.ship.flight.expedition.plan, v.id % 6) and Ledger.pair(book, v.id, goal):
		return ["ward_tram" if v.contact == "town" else "ward_find",
				book.t("Orbital tram") + " · " + book.address(goal), {"tram": true}, where]
	return ["ward_find", book.t("Return to helm"), {}, where]


static func _reason(v, job: int, other: int) -> String:
	var book = v.ship.store.frontier
	var pilot = v.ship.store.pilot
	if not Watch.allowed(pilot.career, job):
		return t("Requires %s · %d") % [Career.career_name(Watch.track(job)), Career.Catalog.STEPS[job % Watch.ROUND - 1]]
	if job in Watch.TWIN:
		if book.towing:
			return Guests.t("Finish the escort before boarding")
		if other < 0:
			var stops := Orders.partners(v, job)
			if stops.is_empty():
				return t("Look for two villages in the same region that both still need this service.")
			for candidate: int in stops:
				if not Orders.offer(v, job, candidate).is_empty():
					return ""
			return t("Both villages need a hand. You could share supper in one and check the bridge in the other.")
	if Orders.offer(v, job, other).is_empty():
		return t("Both villages need a hand. You could share supper in one and check the bridge in the other.") if job in Watch.TWIN \
				else t("You could check our bridge, then stay for supper or tend the tide pool.")
	return ""


static func _job(v, job: int, peer: int) -> Array:
	var book = v.ship.store.frontier
	var word: int = book.council.word(v.id)
	var label: String = book.address(peer) if peer >= 0 else t(JOBS[job])
	var info := {"job": job, "peer": peer}
	if Watch.has(word, job):
		var detail := t("In service")
		if job in Watch.SPLIT:
			detail += " · " + shift(Watch.preference(word, job))
		if job in Watch.TWIN:
			detail += " · " + book.address(Watch.peer(v.id, word, job))
		return ["ward_done", label + " · " + t("In service"), info, detail]
	var problem := _reason(v, job, peer)
	info.funded = problem.is_empty()
	var op := "ward_pair" if job in Watch.TWIN and peer < 0 else "ward_job"
	if info.funded and op == "ward_job":
		info.offer = Orders.offer(v, job, peer)
	return [op, label, info, t(TASKS[job]) if info.funded else problem]


static func jobs(v, first: int) -> Array:
	var rows := []
	for job in range(first, first + Watch.ROUND):
		rows.append(_job(v, job, -1))
	return rows


static func pairs(v, job: int) -> Array:
	var rows := []
	for id: int in Orders.partners(v, job):
		rows.append(_job(v, job, id))
	return rows


static func actions(order: Dictionary) -> Array:
	var rows := []
	for i in Watch.choices(order):
		var tip := clue(order) if Watch.choices(order) > 1 else t(TASKS[order.job])
		if order.step == 0 and order.job in Watch.SPLIT:
			tip = t(TASKS[order.job])
		rows.append(["ward_step", action(order, i), {"offer": order.duplicate(true), "option": i}, tip])
	return rows
