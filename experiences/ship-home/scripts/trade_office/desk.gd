# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Small navigation stack inside the existing Local market. The confirmation
## sheet retains only a detached quote. Navigation cannot execute a contract.
const Offers = preload("offers.gd")
const M = Offers.M
const Paper = preload("paper.gd")
const Records = Paper.Records

var _trail := []
var _site := -1
var _identity := []
var _note := ""
var epoch := 0


func reset() -> void:
	if not _trail.is_empty():
		epoch += 1
	_trail.clear()
	_identity.clear()
	_site = -1
	_note = ""


static func _row(pc, title: String, measure: String, body: String, op: String, data := {}, symbol := "cargo") -> void:
	pc.add_entry(title, measure, body, "supply-" + op + "-" + str(pc.items.size()))
	var row: Dictionary = pc.items.back()
	row.office_action = op
	row.data = data.duplicate(true)
	row.symbol = symbol


# The buyer pays the supplier for the goods. Only the delivery fee goes
# to the captain. Keep the complete invoice in row.data for acceptance.
static func _cargo(w, r: Dictionary, op := "") -> String:
	var lines := PackedStringArray([Paper.path(w, r)])
	if r.stops.size() == 1:
		lines.append("%s ×%d" % [Paper.product(r.good), r.stops[0].units])
	else:
		lines.append(Paper.product(r.good))
		for i in r.stops.size():
			var stop: Dictionary = r.stops[i]
			var done := " ✓" if i < r.get("step", 0) else ""
			lines.append("%s ×%d%s" % [Paper.name_at(w, stop.dest), stop.units, done])
	if r.line >= 0 and not r.get("direct", false) \
			and (op in ["retry", "redirect"] or r.get("phase", "") in ["", "waiting", "crossing", "quay"]):
		var run := Records.voyage(r)
		lines.append(M.t("%s #%d · pickup by %d s") % [M.Line.NAMES[r.line], r.leg, run.arrive + M.WINDOW])
	if r.mill >= 0:
		lines.append(M.t("Workshop · %s") % Paper.name_at(w, r.mill))
	if r.job == "line_opened" and op != "sign":
		lines.append(M.t("Reorder at %d") % r.threshold)
	if r.has("step") and r.step < r.stops.size() and op not in ["cancel", "return"]:
		var next: Dictionary = r.stops[r.step]
		lines.append(M.Duty.Lang.t("Next handover · %d cr", "port-tasks") % (next.units * next.fee))
	return "\n".join(lines)


static func entry(pc, w, site: int) -> void:
	if not w.get("trade_office") or M.berth(pc.ship, w) != site:
		return
	var r: Dictionary = w.trade_office.order
	var info := M.t("Take a market order or pick up a shipment from the ferry.")
	if not r.is_empty():
		info = Paper.state(w, r) + "\n" + _cargo(w, r)
	_row(pc, Paper.title(""), Paper.name_at(w, site), info, "open", {}, "market")


func populate(pc, w, site: int) -> bool:
	if _trail.is_empty():
		return false
	if not w.get("trade_office") or _site != site or _identity != M.Identity.local(pc.ship) or M.berth(pc.ship, w) != site:
		reset()
		return false
	var office = w.trade_office
	var view: Dictionary = _trail.back()
	if not office.order.is_empty():
		_active(pc, w, office)
	elif not view.has("job"):
		_home(pc, w)
	else:
		_catalog(pc, w, office, view)
	if pc.items.is_empty():
		_row(pc, M.t("No funded route here"), Paper.title(view.get("job", "")),
				M.t("Try another producer. You need stock to spare and a buyer who wants it and can cover both goods and freight."), "refresh")
		if view.get("job") in ["special_cargo", "line_restored"] and w.fuel_platform(site) != site:
			_pin(pc, w, w.fuel_platform(site))
	return true


func _home(pc, w) -> void:
	var rules := M.Duty.Career.rules()
	for job: String in M.TRADE + M.LOGISTICS:
		var line := M.profession(job)
		var level := ""
		var text := Paper.brief(job)
		var reason := M.authority(w, job)
		if not reason.is_empty():
			level = M.Duty.Career.stage_title(line, rules.responsibility[job])
		else:
			reason = M.hold(pc.ship, w)
		if reason != "":
			text += "\n" + reason
		var allowed := reason == "" and job != "transfer_rerouted"
		_row(pc, Paper.title(job), level, text, "select" if allowed else "info", {"job": job},
				"market" if line == "trade" else "ship")


func _catalog(pc, w, office, view: Dictionary) -> void:
	var trust: int = M.Duty.current(w).trust(M.issuer(w, _site))
	var groups := Offers.choices(w, office.links, _site, view.job, trust)
	for group: Dictionary in groups:
		var base: Dictionary = group.base
		if view.has("good") and (base.good != view.good or base.line != view.line):
			continue
		for bid: Dictionary in group.bids:
			var next := {"job": view.job, "good": base.good, "line": base.line, "dest": bid.dest}
			if view.has("first"):
				if bid.dest != view.first[0]:
					_volumes(pc, w, office, base, bid, view.first)
			elif view.has("dest"):
				if bid.dest == view.dest:
					_volumes(pc, w, office, base, bid, [])
			else:
				var detail := M.Duty.Lang.t("Delivery pay per unit · %d cr", "port-tasks") % bid.fee
				if base.hub >= 0:
					detail += "\n" + M.Line.NAMES[base.line] + " → " + Paper.name_at(w, base.hub)
				if bid.repeat_order:
					detail += "\n" + M.Duty.Lang.t("The buyer has ordered again.", "port-tasks")
				if not bid.repeat_order or base.job == "line_opened":
					detail += "\n" + Paper.brief(base.job)
				var caption := Paper.product(base.good) + " ×" + str(bid.units)
				if base.line >= 0:
					caption += " · " + M.Line.NAMES[base.line]
				_row(pc, Paper.name_at(w, bid.dest), caption, detail, "select", next)


func _volumes(pc, w, office, base: Dictionary, bid: Dictionary, first: Array) -> void:
	var left: int = base.limit - (0 if first.is_empty() else int(first[1]))
	for n in range(2 if base.job == "batch_verified" else 1, mini(left, bid.units) + 1):
		var part := [bid.dest, n]
		if first.is_empty() and base.job in ["shortage_relieved", "special_cargo"] and left > n:
			var next := {"job": base.job, "line": base.line, "good": base.good, "first": part}
			_row(pc, M.t("Add a second stop"), Paper.name_at(w, bid.dest) + " ×" + str(n),
					M.t("Set the first buyer’s share. Then pick a second buyer and how much to send."), "select", next, "course")
		if base.job == "shortage_relieved" and first.is_empty():
			continue
		var allocations := [part] if first.is_empty() else [first, part]
		var marks := [0]
		if base.job == "line_opened":
			marks = [bid.before + n - 1]
			if marks[0] > 0:
				marks.append(maxi(0, bid.before - 1))
		for mark: int in marks:
			_command(pc, w, office, "sign", Offers.request(base, allocations, mark))


func _active(pc, w, office) -> void:
	var r: Dictionary = office.order
	var next: int = r.source
	match r.phase:
		"reserved":
			if _site == next:
				_command(pc, w, office, "load")
		"waiting", "crossing", "quay":
			next = M.Line.other(r.source, r.line)
			if r.phase == "quay" and _site == next:
				_command(pc, w, office, "pickup")
		"blocked":
			if _site == next:
				_command(pc, w, office, "retry")
				if M.authority(w, "transfer_rerouted") == "":
					_command(pc, w, office, "express")
					for line in M.Line.ROUTES.size():
						if line != r.line and next in M.Line.ROUTES[line]:
							_command(pc, w, office, "redirect", {"line": line})
		"aboard":
			next = r.stops[r.step].dest
			if _site == next:
				_command(pc, w, office, "deliver")
			elif _site == r.source:
				_command(pc, w, office, "return")
		"audit":
			next = r.mill if r.mill >= 0 else r.stops[0].dest
			if _site == next and r.done:
				_command(pc, w, office, "close")
	if _site != next:
		_pin(pc, w, next)
	if pc.items.is_empty() or r.phase in ["waiting", "crossing", "audit", "blocked"]:
		_row(pc, Paper.title(r.job), Paper.action("refresh"),
				Paper.state(w, r) + "\n" + _cargo(w, r), "refresh")
	if r.phase in Records.STORED:
		_command(pc, w, office, "cancel")
	elif r.phase == "audit":
		_command(pc, w, office, "waive")
	elif r.phase == "aboard" and _site != r.source:
		_pin(pc, w, r.source)


static func _pin(pc, w, dest: int) -> void:
	var r: Dictionary = w.trade_office.order
	var text := Paper.name_at(w, dest)
	if not r.is_empty():
		text = Paper.state(w, r) + "\n" + _cargo(w, r)
	_row(pc, Paper.name_at(w, dest), Paper.action("route"), text, "route", {"dest": dest}, "course")


static func _command(pc, w, office, op: String, req := {}) -> void:
	var data: Dictionary = office.quote(pc.ship, op, req)
	if data.is_empty():
		return
	if data.has("error"):
		_row(pc, Paper.action(op), data.error, data.error, "info")
		return
	var r: Dictionary = data.get("invoice", data.order)
	var title := Paper.action(op)
	var detail: String
	var label := Paper.title(r.job)
	if op == "sign":
		var fee := 0
		for stop: Dictionary in r.stops:
			fee += int(stop.units) * int(stop.fee)
		title = Paper.name_at(w, r.stops.back().dest) + " ×" + str(r.stops.back().units)
		label = "+%d cr" % fee
		if r.job == "line_opened":
			label += " · " + (M.t("Reorder at %d") % r.threshold)
		detail = _cargo(w, r, op)
		if r.job != "outlet_opened":
			detail += "\n" + Paper.brief(r.job)
	else:
		var route := r
		if op in ["retry", "redirect"]:
			label = M.Line.NAMES[data.line] + " → " + Paper.name_at(w, M.Line.other(r.source, data.line))
			route = r.merged({"line": data.line, "leg": data.leg, "plan": data.plan}, true)
		elif op == "express":
			route = r.merged({"direct": true}, true)
		detail = Paper.state(w, r) + "\n" + _cargo(w, route, op)
		if op in ["cancel", "return", "waive"]:
			detail = M.t("No further payment. You keep the fees for stops already served.") + "\n" + detail
	_row(pc, title, label, detail, op, data)


func button(pc, row: Dictionary) -> void:
	pc.action.visible = row.office_action != "info"
	pc.action.disabled = not pc.action.visible
	pc.action.text = Paper.action(row.office_action)
	pc.notice.text = _note


func _reopen(pc, index: int) -> void:
	epoch += 1
	pc.confirmation.clear()
	pc.index = 0
	pc.refresh()
	if not pc.items.is_empty():
		pc.select(clampi(index, 0, pc.items.size() - 1))


func back(pc) -> bool:
	if _trail.is_empty():
		return false
	var old: Dictionary = _trail.pop_back()
	_note = ""
	var target: int = old.get("back", 0)
	if _trail.is_empty():
		reset()
	_reopen(pc, target)
	return true


func act(pc, row: Dictionary) -> void:
	var w = pc.ship.flight.avionics.world
	if not pc.visible or pc.page != pc.LOCAL or pc.index < 0 or pc.index >= pc.items.size() \
			or not is_same(pc.items[pc.index], row) or pc.local_port() < 0 or M.berth(pc.ship, w) != pc.local_port():
		return
	var op: String = row.office_action
	if op == "open":
		_site = pc.local_port()
		_identity = M.Identity.local(pc.ship)
		_trail = [{"back": pc.index}]
		_reopen(pc, 0)
		return
	if _trail.is_empty() or _identity != M.Identity.local(pc.ship) or _site != pc.local_port():
		return
	_note = ""
	match op:
		"info": return
		"select":
			_trail.append(row.data.merged({"back": pc.index}))
		"route":
			var a = pc.ship.flight.avionics
			a.navigate_to(row.data.dest)
			pc.notice.text = a.reply
			return
		"refresh": pass
		_:
			if pc.confirmation.is_empty():
				pc.confirmation = {"supply": row.data.duplicate(true)}
				pc.draw_selection()
				return
			if pc.confirmation.get("supply") != row.data or row.data.get("op") != op:
				pc.confirmation.clear()
				return
			_note = w.trade_office.command(pc.ship, row.data)
			if _note.is_empty():
				_note = Paper.action(op) + " ✓"
				_trail.resize(1)
	_reopen(pc, 0)
