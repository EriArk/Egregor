# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Right leaf of the same company book, including the operator's own receipt.
const D = preload("desk.gd")
const Shop = D.Shop
const P = preload("../world_paper.gd")


static func t(s: String) -> String:
	return D.t(s)


static func _quote(p, row: Dictionary) -> void:
	var d: Dictionary = row.data
	p.heading(row.measure.get_slice(" · ",0),"cargo")
	if row.why.is_empty():
		P.lines(p,Rect2(780,218,401,141),D.task(d.offer),23,P.DARK)
		p.total(375, D.L.t("Your pay", "port-tasks"), D.price(d.reward))
	p.note(row.why)


static func _flying(p, w, row: Dictionary) -> void:
	var b: Dictionary = w.workshop.book
	var f: Dictionary = b.flight
	if f.is_empty(): return
	var pilot := D.worker(b.home,"pilot")
	var flown := clampi(w.now - f.start + f.offset, 0, f.duration)
	var sec: int = f.duration - flown
	p.heading(D.phase(f),"ship",P.BLUE,p.OCEAN)
	p.hull(f.hull,Rect2(785,186,165,95))
	p.centered(1065,239,t("Send %s") % pilot,219,22,P.HEAD)
	if f.origin != f.target:
		p.route_bar(D.port(f.origin),D.port(f.target),float(flown)/f.duration,295)
	else: p.centered(980,321,D.port(f.target),393,25,P.HEAD)
	p.total(402,t("Next stop in"),"%d:%02d" % [sec/60,sec%60],p.OCEAN,P.BLUE)
	p.note(t("Until the handover, you can recall the crates. Look for %s in Contacts.") % pilot if row.data.has("op") else row.body)


static func _receipt(p, w, row: Dictionary) -> void:
	var own: bool = row.id == D.OWNER
	var b: Dictionary = w.company.book if own else w.workshop.book
	var r: Dictionary = row.data.receipt
	p.heading(row.name,"list")
	p.route_bar(D.port(row.data.source),D.port(r.dest),1.,260)
	if r.expenses.recalled > 0:
		p.centered(980,350,t("Recalled flights · %d") % r.expenses.recalled,396,19,p.RUST)
	p.total(382,D.income("Your earnings"),D.price(row.data.reward))
	var story := t("A second address is stamped on the back, right through the carbon. “Pier 03. Waiting hall. Left window.” That pier has no waiting hall.")
	if not own and b.runs>=3:
		story=D.worker(b.home,"pilot")+"   ·   "+t("I still have my very first slip. You put me on the roster when my whole logbook was just my name on the cover.")
	P.lines(p, Rect2(780,462,401,135),story,21,P.DARK)


static func draw(p, w, row: Dictionary) -> void:
	var key: String = row.id.get_slice("/",0)
	if key in [D.CHART,D.FLEET_CHART]:
		preload("../ship_comparison.gd").draw(p,Shop.Fleet.HOME,Shop.Fleet.INDUSTRIAL)
		p.note(row.body)
	elif key in D.MODES: _quote(p,row)
	elif key in [Shop.BACK, D.FLIGHT]: _flying(p,w,row)
	elif key in [D.RECEIPT, D.OWNER]: _receipt(p,w,row)
	else:
		p.heading(row.name,row.symbol)
		if key == D.SHELF or (key == D.NAV and row.data.has("reward")):
			P.lines(p,Rect2(780,218,401,225),row.body,23,P.DARK)
			if row.data.has("reward"):
				p.total(383,t("Packing · yours"),D.price(row.data.reward))
			return
		var b: Dictionary = w.workshop.book
		if b.is_empty() or b.order.is_empty(): return
		var o: Dictionary = b.order
		p.line_item(240,t("Deliver to"),D.port(o.dest))
		if key in [Shop.LAND,Shop.LOAD,Shop.LEAVE,D.NAV] and row.why.is_empty():
			p.total(302,t("On delivery · yours"),D.price(Shop.delivery_fee(w,b.home,o)))
		var words: String = D.task(row.data.offer) if key in [Shop.LAND,Shop.LOAD] and row.why.is_empty() else row.body
		P.lines(p,Rect2(780,408,401,120),row.why if row.why!="" else words,21,P.DARK)
