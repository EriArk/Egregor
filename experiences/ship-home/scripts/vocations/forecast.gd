# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local game minutes. 'available' is the worker's contiguous free interval
## including any trip. 'wanted' is demand after existing usable supply,
## 'committed' is further cover already promised against it. Stock contains
## on-hand units only. Budgets and output space are already net of holds.
const Roles = preload("roles.gd")
const Field = preload("phenomena.gd")
const KINDS := ["product", "service", "maintenance", "dispatch", "performance",
		"lesson", "survey", "project", "decision"]
const MAX_COUNT := 2_147_483_647
const MAX_QUOTE := 9_007_199_254_740_991
const DAY := 1440


static func _count(value: Variant, limit: int = MAX_COUNT) -> bool:
	return value is int and value >= 0 and value <= limit


static func _blocked(result: Dictionary, reason: String, detail := "", gap := 0) -> Dictionary:
	result.reason = reason
	result.detail = detail
	result.gap = gap
	return result


static func _within(window: Array, minute: int, duration: int) -> bool:
	var first: int = window[0]
	var last: int = window[1]
	if first == 0 and last == DAY:
		return true
	if last < first:
		last += DAY
		if minute < first:
			minute += DAY
	return first <= minute and minute + duration <= last


static func _check_inputs(result: Dictionary, job: Dictionary, ctx: Dictionary, amount: int) -> Dictionary:
	var stock: Dictionary = ctx.get("stock", {})
	var reserved: Dictionary = ctx.get("reserved", {})
	var changes := {}
	for item: String in job.inputs:
		if not _count(stock.get(item, 0)) or not _count(reserved.get(item, 0)):
			return _blocked(result, "invalid", item)
		var needed: int = job.inputs[item] * (amount if job.get("per_unit", false) else 1)
		var free := maxi(0, stock.get(item, 0) - reserved.get(item, 0))
		if free < needed:
			result.missing[item] = needed - free
		changes[item] = -needed
	if not result.missing.is_empty():
		# A related supplier can be investigated. No standing order,
		# transport or stock availability is inferred from this link.
		for role: String in job.links:
			var source: Dictionary = Roles.JOBS[role]
			if source.kind == "product" and result.missing.has(source.output):
				if not result.sources.has(source.output):
					result.sources[source.output] = []
				result.sources[source.output].append(role)
		var first: String = result.missing.keys()[0]
		if result.sources.has(first):
			result.referral = result.sources[first][0]
			result.referral_method = "standard"
		return _blocked(result, "input", first)
	if job.kind == "product":
		if not _count(ctx.get("space", 0)):
			return _blocked(result, "invalid", "space")
		if ctx.get("space", 0) < amount:
			return _blocked(result, "capacity", job.output, amount - ctx.get("space", 0))
		changes[job.output] = amount
	result.stock_delta = changes
	return result


# Only offer a substitution if the same order could actually proceed.
# A repair or installation in a different place is a separate referral.
static func evaluate(key: String, job: Dictionary, ctx: Dictionary) -> Dictionary:
	var attempt := _project(key, job, ctx)
	if attempt.reason != "input" or attempt.method != "standard" or not job.has("methods"):
		return attempt
	for name: String in job.methods:
		var changes: Dictionary = job.methods[name]
		if changes.get("workplace", job.workplace) != job.workplace or changes.get("output", job.output) != job.output:
			continue
		if _project(key, job, ctx.merged({"method": name}, true)).ok:
			attempt.substitutes.append(name)
	return attempt


static func _project(key: String, job: Dictionary, ctx: Dictionary) -> Dictionary:
	var r := {"key": key, "ok": false, "reason": "", "detail": "", "minutes": job.get("minutes", 0),
			"missing": {}, "referral": "", "sources": {}, "stock_delta": {}, "effect": {}, "cost": 0,
			"budget_delta": {}, "demand_delta": 0, "gap": 0, "referral_method": "", "substitutes": PackedStringArray()}
	if job.is_empty():
		return _blocked(r, "unknown")
	var method: Variant = ctx.get("method", "standard")
	if not method is String:
		return _blocked(r, "invalid", "method")
	if method != "standard":
		var methods: Dictionary = job.get("methods", {})
		if not methods.has(method):
			return _blocked(r, "method")
		job = job.duplicate()
		job.merge(methods[method], true)
	r.minutes = job.minutes
	if job.kind not in KINDS:
		return _blocked(r, "invalid", "kind")
	r.method = method
	r.budget = job.budget
	r.venue = job.workplace
	if not ctx.get("venue") is String or ctx.venue != job.workplace:
		return _blocked(r, "venue", job.workplace)
	if not ctx.get("target") is String or ctx.target.strip_edges().is_empty():
		return _blocked(r, "target", job.target)
	for field in ["day", "minute", "available", "wanted"]:
		if not _count(ctx.get(field)):
			return _blocked(r, "invalid", field)
	if ctx.minute >= DAY:
		return _blocked(r, "invalid", "minute")
	if not _count(ctx.get("committed", 0)):
		return _blocked(r, "invalid", "committed")
	for field in ["skills", "tools", "state", "stock", "reserved", "budget", "route", "evidence"]:
		if ctx.has(field) and not ctx[field] is Dictionary:
			return _blocked(r, "invalid", field)
	var need: int = ctx.wanted - ctx.get("committed", 0)
	if need <= 0:
		return _blocked(r, "covered", job.output)
	var amount := mini(need, job.units)
	var route: Dictionary = ctx.get("route", {})
	if job.kind == "dispatch":
		if not route.get("open") is bool or not route.open:
			return _blocked(r, "route", "closed")
		if not route.get("destination") is String or route.destination.strip_edges().is_empty():
			return _blocked(r, "route", "destination")
		if not _count(route.get("minutes")) or route.minutes == 0:
			return _blocked(r, "route", "minutes")
		if not _count(route.get("capacity")) or route.capacity == 0:
			return _blocked(r, "capacity", job.measure)
		amount = mini(amount, route.capacity)
		r.minutes += route.minutes
	elif job.kind in ["performance", "lesson"]:
		if not _count(ctx.get("places")) or ctx.places == 0:
			return _blocked(r, "capacity", "places")
		amount = mini(amount, ctx.places)
	elif job.kind == "product":
		# A whole oven or mill run has a fixed yield, even for a small
		# order. Its excess needs real storage too.
		amount = job.units
	r.start = ctx.day * DAY + ctx.minute
	r.finish = r.start + r.minutes
	if not _within(job.window, ctx.minute, r.minutes):
		return _blocked(r, "window", job.workplace)
	if ctx.available < r.minutes:
		return _blocked(r, "time", "available", r.minutes - ctx.available)
	if ctx.has("deadline"):
		if not _count(ctx.deadline, MAX_QUOTE):
			return _blocked(r, "invalid", "deadline")
		if r.finish > ctx.deadline:
			return _blocked(r, "deadline", "deadline", r.finish - ctx.deadline)
	var skill: Variant = ctx.get("skills", {}).get(job.skill, 0)
	if not _count(skill):
		return _blocked(r, "invalid", job.skill)
	if skill < job.level:
		return _blocked(r, "skill", job.skill, job.level - skill)
	var tool: Variant = ctx.get("tools", {}).get(job.tool)
	if not tool is bool or not tool:
		return _blocked(r, "tool", job.tool)
	var ready: Variant = ctx.get("state", {}).get(job.condition)
	if not ready is bool or not ready:
		if job.has("blocked_by"):
			r.referral = job.blocked_by
			r.referral_method = job.get("referral_method", "standard")
		return _blocked(r, "condition", job.condition)
	var result := {"kind": job.kind, "output": job.output, "amount": amount,
			"measure": job.measure, "target": ctx.target, "subject": job.target}
	var covered := mini(amount, need)
	match job.kind:
		"product":
			result.surplus = amount - covered
		"dispatch":
			result.destination = route.destination
			result.travel = route.minutes
		"survey":
			result.valid_until = r.finish + job.validity
		"maintenance", "project":
			result.remaining = need - covered
		"lesson", "performance", "service":
			result.waiting = need - covered
		"decision":
			result.recommendation = true
	if job.family == "egregore":
		var problem := Field.review(key, ctx.get("evidence", {}), r.finish, result)
		if not problem.is_empty():
			return _blocked(r, "evidence", problem)
	var fee: Variant = ctx.get("pay", job.pay)
	if not _count(fee, MAX_QUOTE) or fee == 0:
		return _blocked(r, "invalid", "pay")
	var funds: Variant = ctx.get("budget", {}).get(job.budget, 0)
	if not _count(funds, MAX_QUOTE):
		return _blocked(r, "invalid", job.budget)
	if funds < fee:
		return _blocked(r, "budget", job.budget, fee - funds)
	r = _check_inputs(r, job, ctx, amount)
	if not r.reason.is_empty():
		return r
	r.ok = true
	r.reason = "ok"
	r.effect = result
	r.cost = fee
	r.budget_delta = {job.budget: -fee}
	r.demand_delta = -covered
	return r
