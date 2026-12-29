# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Enumerate at the supplier, never grant a live remote price feed. A request
## consists solely of choices. Recompute all quantities and money on acceptance.
const M = preload("market.gd")
const Line = M.Line


static func available(w, source: int, job: String, good: int, line: int, trust: int) -> Dictionary:
	if source not in w.PORTS or job == "transfer_rerouted" or M.authority(w, job) != "":
		return {}
	if (job == "transfer_kept") != (line >= 0):
		return {}
	if good == M.FUEL:
		if source != w.fuel_platform(source) or job not in ["special_cargo", "line_opened", "line_restored"]:
			return {}
	elif good != w.PORTS[source][0] or job in ["special_cargo", "line_restored"]:
		return {}
	var stock := M.surplus(w, source, good)
	var limit := mini(M.limit(trust), stock)
	if limit < 1:
		return {}
	var hub := -1
	var leg := -1
	var plan := ""
	if line >= 0:
		var run := M.sailing(w, source, line)
		if run.is_empty():
			return {}
		hub = run.dest
		leg = run.number
		plan = w.corridor
		limit = mini(limit, w.Exchange.capacity(line, plan))
	var price: int = w.goods_unit_price(good, stock)
	return {"source": source, "good": good, "job": job, "price": price, "line": line,
			"leg": leg, "plan": plan, "limit": limit, "hub": hub}


static func bid(w, links: Dictionary, base: Dictionary, dest: int) -> Dictionary:
	var row := M.buyer(w, base.source, dest, base.good, base.price, base.hub)
	if row.is_empty():
		return {}
	var link: Array = links.get(M.key(base.source, dest, base.good), [0, 0, 0])
	match base.job:
		"outlet_opened":
			if (int(link[0]) & M.OUTLET) != 0 and row.before >= link[1]:
				return {}
		"batch_verified":
			if row.units < 2 or base.limit < 2 or w.R.CONTACTS[dest].sector != w.R.CONTACTS[base.source].sector:
				return {}
		"shortage_relieved":
			# When the automatic board already covers the emergency, a broker
			# may still supply the next real shift. Only a true zero earns relief.
			if row.gap > 0:
				row.units = mini(row.units, row.gap)
		"exchange_restored":
			if w.port_service(dest).is_empty() and w.port_service(base.source).is_empty():
				return {}
		"line_opened":
			# A second run needs consumption, even if the buyer still has room.
			if (int(link[0]) & M.TRIAL) != 0 and (row.before >= link[1] or row.before > link[2]):
				return {}
		"line_restored":
			if w.ports[str(dest)].fuel != 0:
				return {}
	row.units = mini(row.units, base.limit)
	return row


static func request(base: Dictionary, allocations: Array, threshold := 0) -> Dictionary:
	return {"job": base.job, "good": base.good, "line": base.line, "allocations": allocations, "threshold": threshold}


static func quote(w, links: Dictionary, source: int, req: Dictionary, trust: int) -> Dictionary:
	if not req.get("job") is String or not req.get("good") is int or not req.get("line") is int \
			or not req.get("threshold") is int or not req.get("allocations") is Array:
		return {}
	var base := available(w, source, req.job, req.good, req.line, trust)
	if base.is_empty() or req.allocations.size() not in [1, 2]:
		return {}
	var paired: bool = req.allocations.size() == 2
	if (req.job == "shortage_relieved" and not paired) or (paired and req.job not in ["shortage_relieved", "special_cargo"]):
		return {}
	var stops := []
	var left: int = base.limit
	for part in req.allocations:
		if not part is Array or part.size() != 2 or not part[0] is int or not part[1] is int \
				or part[1] <= 0 or part[1] > left or (not stops.is_empty() and part[0] == stops[0].dest):
			return {}
		var stop := bid(w, links, base, part[0])
		if stop.is_empty() or part[1] > stop.units or (req.job == "batch_verified" and part[1] < 2):
			return {}
		stop.units = part[1]
		left -= int(stop.units)
		stops.append(stop)
	var first: Dictionary = stops[0]
	if req.job == "line_opened":
		if req.threshold < 0 or req.threshold >= first.before + first.units:
			return {}
	elif req.threshold != 0:
		return {}
	var mill := -1
	if req.job == "exchange_restored":
		if M.restart(w, source, base.good, first.units, true) or w.port_service(first.dest).is_empty():
			mill = source
		else:
			mill = first.dest
	# The signed invoice has no references into world or UI dictionaries.
	base.erase("hub")
	base.erase("limit")
	base.merge({"stops": stops, "threshold": req.threshold, "mill": mill})
	return base


static func choices(w, links: Dictionary, source: int, job: String, trust: int) -> Array:
	var result := []
	if source not in w.PORTS or M.authority(w, job) != "":
		return result
	var goods := [w.PORTS[source][0]]
	if job in ["line_opened", "special_cargo", "line_restored"]:
		goods.append(M.FUEL)
	var lines: Array = range(Line.ROUTES.size()) if job == "transfer_kept" else [-1]
	for good: int in goods:
		for line: int in lines:
			var base := available(w, source, job, good, line, trust)
			if base.is_empty():
				continue
			var bids := []
			for dest: int in w.PORTS:
				var row := bid(w, links, base, dest)
				if not row.is_empty():
					var link: Array = links.get(M.key(source, dest, good), [0, 0, 0])
					row.repeat_order = job in ["outlet_opened", "line_opened"] \
							and (link[0] & (M.OUTLET if job == "outlet_opened" else M.TRIAL)) != 0
					bids.append(row)
			bids.sort_custom(func(a, b):
				if a.repeat_order != b.repeat_order:
					return a.repeat_order
				if a.gap != b.gap:
					return a.gap > b.gap
				return a.dest < b.dest)
			if not bids.is_empty() and (job != "shortage_relieved" or (bids.size() > 1 and base.limit >= 2)):
				result.append({"base": base, "bids": bids})
	return result
