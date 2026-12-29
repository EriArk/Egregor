# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Use the normal address, scroll, confirmation, back and touch behavior
## of the workshop and the station. The rows carry no authority.
const Ledger = preload("ledger.gd")
const Net = Ledger.Net
const ACTION := "kit_strategic"


static func t(key: String) -> String:
	return Ledger.t(key)


static func _name(id: int) -> String:
	return Net.R.CONTACTS[id].name


static func _product(w, id: int) -> String:
	return Ledger.Words.t(w.districts[id].product,"dock")


static func _route(path: Array) -> String:
	return "%s → %s → %s"%[_name(path[0]),_name(path[1]),_name(path[2])]


static func _row(label: String, view: String, tip: String, data := {}, enabled := true) -> Array:
	return [ACTION,label,{"funded":enabled},view,tip,data]


static func _address(book, row: Dictionary) -> String:
	if not row.has("sent"):
		return t("Dispatch at the exchange · %s")%book.address(Ledger.office(row.shop))
	return t("Report to the workshop · %s")%book.address(row.shop)


static func attach(v, rows: Array, station: bool) -> void:
	var w = v.ship.flight.avionics.world
	var ledger: Ledger = w.get("strategic")
	if not ledger:
		return
	var book = v.ship.store.frontier
	var data := ledger.snapshot()
	var order: Dictionary = data.get("order",{})
	if station:
		if order.is_empty() or v.id != Ledger.office(order.shop):
			return
	elif not Ledger.Records.workshop(book,v.id):
		return
	var new_order := order.is_empty()
	var reason := ledger.refusal(w,new_order)
	var read_last: bool = new_order and not data.get("last",{}).is_empty() and ledger.refusal(w,false).is_empty()
	var tip := t("Choose three districts. Sign here and ship at the exchange.")
	if not new_order:
		tip = _address(book,order)
	if not reason.is_empty():
		tip = reason
	rows.append(_row(t("S  ·  District reserve"),"main",tip,{},reason.is_empty() or read_last))


static func _open(v, rows: Array) -> void:
	rows.append(["close",v.t("Back")])
	v.open_menu(rows,v.contact,false)
	v.panel.reset()


static func _offer(rows: Array, v, label: String, tip: String, op: String, path: Array, priority := Net.BOTH) -> void:
	var ledger: Ledger = v.ship.flight.avionics.world.strategic
	var terms := ledger.quote(v.ship,op,path,priority)
	rows.append(_row(label,"review",terms.get("error",tip),terms,not terms.has("error")))


static func _main(v, ledger: Ledger) -> void:
	var w = v.ship.flight.avionics.world
	var book = v.ship.store.frontier
	var data := ledger.snapshot()
	var order: Dictionary = data.get("order",{})
	var rows := []
	if order.is_empty():
		var reason := ledger.refusal(w,true)
		if reason.is_empty():
			for path: Array in Net.offers(w):
				rows.append(_row(_route(path),"plan",_product(w,path[0])+"  →  "+_product(w,path[1]),{"path":path}))
			if rows.is_empty():
				rows.append(_row(t("No spare output"),"main",t("Leave one local batch and cover all orders first.")))
		else:
			rows.append(_row(t("S  ·  District reserve"),"main",reason,{},false))
	else:
		var signing_shop: bool = v.id == order.shop
		var station: bool = v.id == Ledger.office(order.shop)
		if order.has("sent"):
			_history(rows,w,order)
			if signing_shop and Net.complete(w.districts,order):
				_offer(rows,v,t("Sign delivery report"),_route(order.path),Ledger.CLOSE,order.path)
			rows.append(_row(t("Refresh receipts"),"main",_address(book,order)))
		else:
			rows.append(_row(_route(order.path),"plan",_address(book,order),{"path":order.path}))
			if station:
				for priority: int in [Net.BOTH,0,1]:
					var label := t("One shift each") if priority < 0 else t("Two shifts at %s")%_name(order.path[priority+1])
					var tip := t("Dispatch %s ×%d and %s ×%d. No recall.")%[
							_product(w,order.path[0]),Net.batch(w.districts,order.path,priority,0),
							_product(w,order.path[1]),Net.batch(w.districts,order.path,priority,1)]
					_offer(rows,v,label,tip,Ledger.SEND,order.path,priority)
			if signing_shop or station:
				_offer(rows,v,t("Withdraw order"),t("No cargo has left either store."),Ledger.CANCEL,order.path)
	var last: Dictionary = data.get("last",{})
	if not last.is_empty():
		rows.append(_row(t("Delivery report №%d")%last.serial,"last",_route(last.path)))
	_open(v,rows)


static func _plan(v, ledger: Ledger, path: Array) -> void:
	var w = v.ship.flight.avionics.world
	var rows := []
	for i in 2:
		var a: int = path[i]
		var b: int = path[i+1]
		var need: int = w.districts[b].need
		var detail := t("%s · %d spare · %d short · %d s")%[
				_product(w,a),Net.free_output(w,a),w.supply_gap(b,need),Net.arrival(path,i,0)]
		rows.append(_row("%s → %s  ×%d"%[_name(a),_name(b),Net.batch(w.districts,path,Net.BOTH,i)],
				"plan",detail,{"path":path}))
	if ledger.snapshot().get("order",{}).is_empty():
		var target: String = v.ship.store.frontier.address(Ledger.office(v.id))
		_offer(rows,v,t("Sign reserve order"),t("Exchange %s allocates the extra shift.")%target,Ledger.SIGN,path)
	rows.append(_row(t("All routes"),"main",_route(path)))
	_open(v,rows)


static func _history(rows: Array, w, order: Dictionary) -> void:
	for i in 2:
		var lot: Dictionary = order.loads[i]
		var a: int = order.path[i]
		var b: int = order.path[i+1]
		var remaining: int = Net.arrival(order.path,i,order.sent)-w.now
		var n := Net.received(lot)
		var full := Net.batch(w.districts,order.path,order.priority,i)
		var hint := t("At the depot. Waiting for demand and space.")
		if n == full:
			hint = t("Received · %s ×%d")%[_product(w,a),n]
		elif remaining > 0:
			hint = t("%s · In transit · %d s")%[_product(w,a),remaining]
		rows.append(_row("%s → %s  ·  %d/%d"%[_name(a),_name(b),n,full],"events",hint,
				{"serial":order.serial,"leg":i}))


static func _entries(v, order: Dictionary, i: int) -> void:
	var w = v.ship.flight.avionics.world
	var lot: Dictionary = order.loads[i]
	var size := Net.batch(w.districts,order.path,order.priority,i)
	var rows := [_row(t("Dispatched · %s ×%d")%[_product(w,order.path[i]),size],"main",
			t("Output %d → %d · %d committed")%[lot.stock,lot.stock-size,lot.held])]
	for entry: Array in lot.entries:
		var label := "%s  +%d   ·   %d → %d"%[_name(order.path[i+1]),entry[2]-entry[1],entry[1],entry[2]]
		var shortage := Net.missing(w.districts[order.path[i+1]],entry[1],entry[6],entry[4])
		var detail := t("Time %d s · Used %d · Short %d · Room %d")%[entry[0],entry[3],shortage,entry[5]]
		rows.append(_row(label,"main",detail))
	rows.append(_row(t("Refresh receipts"),"main",_route(order.path)))
	_open(v,rows)


static func choose(v, item: Array) -> void:
	if not v.active or not v.visiting or v.ship.paused or v.contact not in ["worker","exchange"] \
			or v.nearby() != v.contact or item.size() != 6:
		v.close_menu()
		return
	var w = v.ship.flight.avionics.world
	var ledger: Ledger = w.get("strategic")
	if not ledger:
		v.close_menu()
		return
	var tip: String = item[4]
	var args: Dictionary = item[5]
	if not item[2].funded:
		v.notify(tip)
		return
	var data := ledger.snapshot()
	var order: Dictionary = data.get("order",{})
	var last: Dictionary = data.get("last",{})
	var problem := ledger.refusal(w,false)
	if not problem.is_empty():
		v.close_menu()
		v.notify(problem)
		return
	match item[3]:
		"main":
			_main(v,ledger)
		"plan":
			_plan(v,ledger,args.path)
		"last":
			if not last.is_empty():
				var rows := []
				_history(rows,w,last)
				rows.append(_row(t("All routes"),"main",_route(last.path)))
				_open(v,rows)
		"events":
			var source := order if order.get("serial",-1) == args.serial else last
			if source.get("serial",-1) == args.serial and source.has("sent"):
				_entries(v,source,args.leg)
		"review":
			var current := ledger.quote(v.ship,args.op,args.path,args.priority)
			if current != args:
				_main(v,ledger)
				v.notify(current.get("error",t("Terms changed. Review the new order.")))
				return
			var confirm := _row(item[1],"commit",tip,current)
			v.open_menu([["close",v.t("Back")],confirm],v.contact,false)
			v.confirm = true
			v.panel.reset()
		"commit":
			if not v.confirm or v.menu.size() != 2 or not is_same(item,v.menu[1]):
				return
			problem = ledger.command(v.ship,args)
			if not problem.is_empty():
				v.close_menu()
				v.notify(problem)
				v.ship.sound.cue("warn",-12.)
				return
			var receipt := ledger.snapshot()
			v.ship.sound.cue("freight",-10.)
			if args.op in [Ledger.SIGN,Ledger.SEND]:
				v.close_menu()
				v.guide = "street" if args.op == Ledger.SIGN else "lift"
				v.notify(_address(v.ship.store.frontier,receipt.order))
			else:
				_main(v,ledger)
				v.notify(t("Order withdrawn") if args.op == Ledger.CANCEL else t("Delivery report №%d")%args.serial)
