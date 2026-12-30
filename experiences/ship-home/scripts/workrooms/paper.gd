# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Right leaf of the same company book, including the operator's own receipt.
const D = preload("desk.gd")
const Shop = D.Shop
const P = preload("../world_paper.gd")


static func t(s: String) -> String:
	return D.t(s)


static func _profit(p, income: int, y := 403.0, own := false) -> void:
	p.total(y,t("Owner’s share") if own else t("Workshop profit"),D.price(income),
		P.HEAD if income >= 0 else p.RUST, P.SOFT if income >= 0 else P.PEACH)


static func _quote(p, w, row: Dictionary) -> void:
	var d: Dictionary = row.data
	var lot: Dictionary = d.lot
	var sale: Dictionary = d.offer
	var own: bool = d.op == Shop.CARRY
	p.heading(D.port(d.dest),"cargo")
	if sale.is_empty():
		p.line_item(294, t("Buyer pays"), D.price(lot.pay))
		p.line_item(338, t("Goods paid by buyer"), D.price(lot.raw))
		p.total(394, t("Workshop till"), D.price(w.workshop.book.cash if w.workshop.active(d.source) else Shop.FLOAT))
		p.note(row.why)
		return
	var payment: int = sale.delivery if own else sale.bid.cost
	var cash: int = sale.cash if sale.home == d.source else Shop.FLOAT
	p.line_item(272,t("Workshop till"),D.price(cash) + "  →  " + D.price(cash - Shop.SHIFT - (0 if own else payment)))
	p.line_item(302,t("Buyer pays"),D.price(lot.pay))
	p.line_item(332,t("Packing · yours"),"+" + D.price(Shop.SHIFT),P.HEAD)
	if own: p.line_item(362,t("On delivery · yours"),"+" + D.price(payment),P.HEAD)
	else: p.line_item(362,t("Pilot & fuel"),D.price(Shop.PILOT) + " + " + D.price(payment-Shop.PILOT))
	_profit(p,lot.pay-Shop.SHIFT-payment,384.)
	p.note(t("Personal fuel costs are yours. The workshop supplies the cargo.") if own else t("Packing, crew and fuel must come to %d cr or less.") % Shop.FLOAT)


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
	if not b.order.is_empty(): p.line_item(383,t("Expenses so far"),D.price(b.order.spent))
	else: p.line_item(383,t("Workshop till"),D.price(b.cash))
	p.total(402,t("Next stop in"),"%d:%02d" % [sec/60,sec%60],p.OCEAN,P.BLUE)
	p.note(t("Until the handover, you can recall the crates. Look for %s in Contacts.") % pilot if row.data.has("op") else row.body)


static func _receipt(p, w, row: Dictionary) -> void:
	var own: bool = row.id == D.OWNER
	var b: Dictionary = w.company.book if own else w.workshop.book
	var r: Dictionary = row.data.receipt
	var e: Dictionary = r.expenses
	p.heading(row.name,"list")
	p.line_item(217,t("Goods paid by buyer"),D.price(r.raw))
	p.line_item(250,t("Buyer pays"),D.price(r.pay))
	p.line_item(283,t("Packing") if own or e.has("delivery") else t("Packing · yours"),D.price(e.packing))
	p.line_item(316,t("Pilot & fuel"),D.price(e.wages) + " + " + D.price(e.fuel))
	if e.get("delivery",0)>0: p.line_item(349,t("This order paid you"),D.price(e.packing)+" + "+D.price(e.delivery),P.HEAD)
	elif e.recalled > 0: p.centered(980,349,t("Recalled flights · %d") % e.recalled,396,19,p.RUST)
	p.line_item(380,t("Workshop till"),D.price(b.cash))
	_profit(p,r.pay-r.spent,397.,own)
	var story := t("A second address is stamped on the back, right through the carbon. “Pier 03. Waiting hall. Left window.” That pier has no waiting hall.")
	if not own and b.runs>=3:
		story=D.worker(b.home,"pilot")+"   ·   "+t("I still have my very first slip. You put me on the roster when my whole logbook was just my name on the cover.")
	P.lines(p, Rect2(780,462,401,135),story,21,P.DARK)


static func draw(p, w, row: Dictionary) -> void:
	var key: String = row.id.get_slice("/",0)
	if key in [D.CHART,D.FLEET_CHART]:
		preload("../ship_comparison.gd").draw(p,Shop.Fleet.HOME,Shop.Fleet.INDUSTRIAL)
		p.note(row.body)
	elif key in D.MODES: _quote(p,w,row)
	elif key in [Shop.BACK, D.FLIGHT]: _flying(p,w,row)
	elif key in [D.RECEIPT, D.OWNER]: _receipt(p,w,row)
	else:
		p.heading(row.name,row.symbol)
		if key == D.SHELF:
			P.lines(p,Rect2(780,218,401,225),row.body,23,P.DARK)
			return
		var b: Dictionary = w.workshop.book
		if b.is_empty() or b.order.is_empty(): return
		var o: Dictionary = b.order
		p.line_item(224,t("Buyer pays"),D.price(o.pay))
		p.line_item(264,t("Expenses so far"),D.price(o.spent))
		var expense := 0
		if row.data.has("offer"):
			var q: Dictionary = row.data.offer
			if q.has("delivery"):
				expense=q.delivery
				p.line_item(304,t("On delivery · yours"),"+"+D.price(expense),P.HEAD)
			elif q.has("bid"):
				expense=q.bid.cost
				p.line_item(304,t("Pilot & fuel"),D.price(Shop.PILOT)+" + "+D.price(expense-Shop.PILOT))
		if expense: _profit(p,o.pay-o.spent-expense,338.)
		else: p.total(338,t("Workshop till"),D.price(b.cash))
		P.lines(p,Rect2(780,408,401,120),row.why if row.why!="" else row.body,21,P.DARK)
