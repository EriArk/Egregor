# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The counter and the notice beside it show the same terms. Only the last
## confirmation reaches the book. Looking, backing out and voting previews
## do not reserve a ticket, a supply or a wage.
const Ticket = preload("ticket.gd")
const Paper = preload("res://scripts/world_paper.gd")
const Sheet = preload("../fares/choice_sheet.gd")
const Trial = Ticket.Trial
const Duty = Ticket.Orders.Duty
const Jobs = Trial.Jobs
const ALTERNATE := ["Use millet flour","Draw on canvas","Grow from seed"]
const BLOCKED := ["Flour has run out.","No chart paper left.","No cuttings left."]
const SOURCE := ["A mill or a ferry can bring flour.","The observatory or the ferry can send a sheet.",
		"A nursery or a ferry can bring cuttings."]
const ORIGIN := ["From this district","Master of the craft","A familiar face","By ferry"]
const READY_LINES := ["All ready! Shall we let the neighbours have a taste?",
		"There, the chart’s ready. Recognise that bend in our coast?",
		"The saplings can go out now. Easy with those roots!"]


static func t(s: String) -> String:
	return Ticket.t(s)


static func _show(v, g, slot: int, rows: Array, safe := false, back_at := -1, speaking := false) -> void:
	var back := rows.size() if back_at<0 else back_at
	if not g.goods:
		rows.insert(back,["close",v.t("Back")])
	v.open_menu(rows,g.KEYS[slot],false)
	if safe:
		v.cursor=back
	v.panel.reset()
	g.room.lens(v,slot,g.goods,speaking)


static func worker_rows(world, card: Dictionary) -> Array:
	var why := Duty.why(world, "hire")
	var council := ["shift_pick",t("Let the council decide"),card.id,card.slot,card.council,true]
	var worker := ["shift_workers",t("Choose a worker"),card.id,card.slot]
	if why.is_empty():
		return [worker,council]
	worker[1]+="  ·  "+why
	return [council,worker]


static func open(v, g, slot: int, safe := false) -> void:
	g.shut()
	var card: Dictionary = g.room.offers[slot]
	var rows := []
	if card.can_enlist:
		rows=worker_rows(v.ship.flight.avionics.world,card)
	elif card.can_supply:
		var method := t("Use the new delivery") if card.supply_recipe==Trial.REGULAR else t(ALTERNATE[slot])
		rows.append(["shift_offer",method,v.id,slot,Ticket.intent(card,"supply")])
	elif card.can_deliver:
		var label := t("File the old chart" if card.archive_only else Ticket.ISSUE[slot])
		rows.append(["shift_offer",label,v.id,slot,Ticket.intent(card,"deliver")])
	rows.append(["shift_detail",t("See the work up close"),v.id,slot])
	if not card.statement.is_empty():
		rows.append(["shift_accounts",t("View the accounts"),v.id,slot])
	# Keep the safe exit on the same reply page as the finished work.
	# Directions stay together on the next page, even on an automatic refresh.
	var ready: bool = card.here and card.phase==Trial.READY
	var back_at := rows.size() if ready else -1
	var next := (slot+1)%3
	for step in range(1,3):
		var other := (slot+step)%3
		if g.room.offers[other].phase not in [Trial.RESTING,Trial.SERVED]:
			next=other
			break
	rows.append(["shift_find",g.label(g.KEYS[next]),v.id,g.KEYS[next]])
	rows.append(["shift_find",g.label(g.DOOR),v.id,g.DOOR])
	var speaking: bool = card.here and card.phase in [Trial.PLEDGED,Trial.WORKING,Trial.READY]
	_show(v,g,slot,rows,safe,back_at,speaking)
	if not speaking:
		return
	var saying: String
	var detail := Ticket.product(card)
	if ready:
		# The shared bubble replaces the statement while the worker speaks.
		saying=t("These soundings are out of date.") if card.archive_only else Ticket.Lang.t(READY_LINES[slot],"shift-reply")
		detail+="   ·   "+_stock(card.statement)+"   ·   "+t("Work paid for")
	else:
		var waiting: bool = card.phase==Trial.PLEDGED
		var variant_id: int = (v.id+slot+card.pick)%2
		# Both second lines in the general catalogue specify bread in some languages.
		if slot==Trial.Needs.BREAD and variant_id==1:
			saying=t("Any sign of the flour? I keep looking up at the door." if waiting else "Hotter at the back. One turn of the tray evens it out.")
		else:
			saying=Jobs.line(card.role,"request" if waiting else "work",variant_id)
		if waiting:
			detail=detail+"  ·  "+t(BLOCKED[slot]) if slot==Trial.Needs.BREAD else t(BLOCKED[slot])
	v.conversation.show(v,card.name+"  ·  "+Jobs.title(card.role),saying,detail,card.actor,"warm",card.trade)


static func _stock(report: Dictionary) -> String:
	return t("On the shelf · %d") % report.shelf+"   ·   "+t("Still needed · %d") % report.remaining


static func _candidates(v, g, slot: int) -> void:
	g.shut()
	var card: Dictionary = g.room.offers[slot]
	var rows := []
	for pick in card.choices:
		var person: Dictionary = card.candidates[pick]
		rows.append(["shift_pick",person.name+"  ·  "+t(ORIGIN[pick]),v.id,slot,pick,false])
	rows.append(["shift_counter",t("Back to the counter"),v.id,slot])
	_show(v,g,slot,rows)


static func _method(v, g, slot: int, pick: int, delegated: bool) -> void:
	var card: Dictionary = g.room.offers[slot]
	if pick not in card.choices or (delegated and card.council!=pick):
		return
	g.picked=pick
	g.delegated=delegated
	var rows := []
	for recipe in card.recipes:
		var offer := Ticket.intent(card,"hire",pick,recipe,delegated)
		var method := t(["Wait for a delivery","Start the shift",ALTERNATE[slot]][recipe])
		rows.append(["shift_offer",method,v.id,slot,offer])
	if Duty.allows(v.ship.flight.avionics.world, "hire"):
		rows.append(["shift_workers",t("Change worker"),v.id,slot])
	else:
		rows.append(["shift_counter",t("Back to the counter"),v.id,slot])
	_show(v,g,slot,rows)


static func _detail(v, g, slot: int, detail: bool) -> void:
	g.goods=detail
	g.accounts=not detail
	_show(v,g,slot,[["shift_counter",t("Back to the counter"),v.id,slot]])


static func _confirm(v, g, slot: int, row: Array) -> void:
	var offer: Dictionary = row[4]
	if offer.is_empty():
		return
	var label: String = row[1]
	if offer.operation=="hire":
		label=t("Confirm the order")
	g.promise = offer.duplicate()
	# Back has initial focus. Holding Interact never signs the next screen.
	v.open_menu([["shift_counter",v.t("Back"),v.id,slot],["shift_sign",label,v.id,slot,offer]],
			g.KEYS[slot],false)
	v.confirm=true
	v.panel.reset()
	g.room.lens(v,slot)


static func choose(v, g, row: Array) -> void:
	if row.size()<3 or row[2]!=v.id or v.ship.paused:
		return
	var cmd: String = row[0]
	if not g.inside():
		g.entrance(v,row)
		return
	if cmd=="shift_find":
		var key: String=row[3]
		if key in g.KEYS or key==g.DOOR:
			v.close_menu()
			v.guide=key
			v.notify(g.label(key))
		return
	var slot: int=g.slot(v.contact)
	if slot<0 or row.size()<4 or row[3]!=slot or g.nearby(v)!=v.contact:
		return
	var card: Dictionary=g.room.offers[slot]
	# A mandate can change between the counter, the shortlist and the quote.
	if cmd=="shift_workers" or (cmd=="shift_pick" and not row[5]) \
			or (cmd=="shift_offer" and row[4].get("operation")=="hire" and not row[4].council):
		var why := Duty.why(v.ship.flight.avionics.world, "hire")
		if not why.is_empty():
			open(v,g,slot)
			v.notify(why)
			return
	match cmd:
		"shift_counter":
			if v.confirm:
				g.room.song.touch("decline",slot)
			open(v,g,slot)
		"shift_workers":
			if card.can_enlist:
				_candidates(v,g,slot)
		"shift_pick":
			if card.can_enlist:
				_method(v,g,slot,row[4],row[5])
		"shift_detail","shift_accounts":
			_detail(v,g,slot,cmd=="shift_detail")
		"shift_offer":
			_confirm(v,g,slot,row)
		"shift_sign":
			if not v.confirm or row[4]!=g.promise or g.promise.is_empty():
				return
			var op: String = g.promise.operation
			var answer := Ticket.commit(v,g.promise)
			if not answer.is_empty():
				v.close_menu()
				v.notify(answer)
				return
			if not g.room.refresh(v,slot):
				v.reset_position()
				return
			g.room.song.touch({"hire":"consent","supply":"supply","deliver":"receive"}[op],slot)
			g.room.tick(v,0.)
			v.guide=g.next(v) if op=="deliver" else g.KEYS[slot]
			open(v,g,slot,true)


static func hint(v, g, row: Array) -> String:
	match row[0]:
		"shift_entry","shift_map": return t("First shift")
		"shift_more": return v.tidal.t("More paths")
		"shift_find": return g.label(row[3])
		"shift_pick":
			var person: Dictionary=g.room.offers[row[3]].candidates[row[4]]
			return person.name+"  ·  "+t("Skill %d  ·  %d cr") % [person.level,person.cost]
		"shift_offer","shift_sign":
			var token: Dictionary=row[4]
			if token.operation=="hire":
				return t("Co-op pays %d cr") % token.amount
			return t("Confirm the order") if v.confirm else row[1]
	if g.inside() and g.slot(v.contact)>=0:
		return Ticket.next(g.room.offers[g.slot(v.contact)],v.ship.flight.avionics.world.now)
	return t("Trades hall")


# During inspection the job remains live. Park its lone return action
# below the mechanism instead of occluding the pen, bell or oven door.
static func show_piece(v, g, p) -> void:
	var slot: int = g.slot(v.contact)
	if slot<0:
		return
	var card: Dictionary = g.room.offers[slot]
	var box: Rect2 = p.area(0)
	Paper.card(p,Rect2(24.,614.,1232.,89.))
	Paper.pill(p,Rect2(43.,634.,50.,50.),Paper.SOFT)
	Paper.Icons.draw(p,"work",Vector2(68.,659.),28.,Paper.HEAD)
	var width := box.position.x-128.
	var title := t(Ticket.SHOPS[slot])+"   ·   "+Ticket.product(card)
	Sheet.words(p,Rect2(108.,622.,width,37.),title,23,Paper.DARK)
	Sheet.words(p,Rect2(108.,659.,width,34.),Ticket.next(card,v.ship.flight.avionics.world.now),20,Paper.HEAD,800)
	Sheet.choice(p,v.menu[0],box,v.cursor==0,false,false,p.hover==0,p.held==0,v.ship.prompts)


# Keep the top edge below the working surfaces. Allow the worker's title
# and the complete co-op statement, including a ferry fare, to wrap.
static func paint(v, g, p) -> void:
	var slot: int = g.slot(v.contact)
	if slot<0 or v.menu.is_empty() or g.goods or v.conversation.active():
		return
	var card: Dictionary = g.room.offers[slot]
	var now: int = v.ship.flight.avionics.world.now
	var row: Array = v.menu[v.cursor]
	var chosen: int = row[4] if row[0]=="shift_pick" else g.picked
	var product := Ticket.product(card)
	var title := product+"   ·   "+t("People · %d") % card.profile.people
	var first := t("Needed %d  ·  in stock %d") % [card.profile.demand[slot],card.profile.supply[slot]]
	var line := t("Shortfall · %d") % card.need if card.need>0 else t("There is enough for everyone today.")
	var bottom := Ticket.next(card,now)
	if card.can_enlist:
		if chosen>=0 and card.candidates.has(chosen):
			var person: Dictionary=card.candidates[chosen]
			title=person.name+"  ·  "+Jobs.title(card.role)
			if slot==Trial.Needs.BREAD:
				title+="  ·  "+product
			if g.delegated:
				title=t("Council choice")+"  ·  "+title
			first=t("Skill %d  ·  %d cr") % [person.level,person.pay]
			first+="   ·   "+t("Transport · %d cr") % person.commute
			line=t("Co-op pays %d cr") % person.cost+"   ·   "+t("Take-home savings · %d cr") % person.savings
		if v.confirm and g.promise.get("operation")=="hire":
			bottom=t(["Wait for a delivery","Start the shift",ALTERNATE[slot]][g.promise.recipe])
			if card.candidates[g.promise.pick].fare>0:
				bottom+="    ·    "+t("Ferry paid by co-op · %d cr") % card.candidates[g.promise.pick].fare
		elif Trial.WAIT in card.recipes:
			bottom=t(BLOCKED[slot])+"  "+t(SOURCE[slot])
		else:
			bottom=t("The co-op covers this shift.")
	elif not card.statement.is_empty():
		var report: Dictionary=card.statement
		title=card.name+"  ·  "+Jobs.title(card.role)
		if slot==Trial.Needs.BREAD:
			title+="  ·  "+product
		first=Ticket.next(card,now)
		if card.can_supply:
			line=t(BLOCKED[slot])
			bottom=t("Supplies have arrived.") if card.supply_recipe==Trial.REGULAR else t(SOURCE[slot])
		elif card.phase>=Trial.READY:
			line=_stock(report)
			bottom=t("These soundings are out of date.") if card.archive_only else t("Work paid for")
		else:
			bottom=t("The co-op covers this shift.")
		if g.accounts:
			first=t("Wages · %d cr") % report.wage+"   ·   "+t("Transport · %d cr") % report.commute
			line=t("Food and rent · %d cr") % report.food+"   ·   "+t("Take-home savings · %d cr") % report.saved
			bottom=t("Co-op balance · %d cr") % report.left+"   ·   "+t("Reserved · %d cr") % report.reserved
			if report.fare>0:
				bottom+="   ·   "+t("Ferry paid by co-op · %d cr") % report.fare
	Paper.card(p,Rect2(24.,497.,700.,199.))
	Paper.pill(p,Rect2(44.,510.,44.,44.),Paper.SUN if v.confirm else Paper.SOFT)
	Paper.Icons.draw(p,"work",Vector2(66.,532.),25.,Paper.DARK if v.confirm else Paper.HEAD)
	Sheet.words(p,Rect2(101.,503.,600.,58.),title,23,Paper.DARK)
	p.draw_dashed_line(Vector2(48.,563.),Vector2(700.,563.),Paper.RULE,1.5,5.)
	Sheet.words(p,Rect2(48.,566.,652.,30.),first,20,Paper.DARK,800)
	Sheet.words(p,Rect2(48.,596.,652.,32.),line,21,Paper.HEAD)
	var band := Rect2(40.,631.,668.,55.)
	Paper.pill(p,band,Paper.SUN if v.confirm else Paper.FERN)
	Sheet.words(p,band.grow_individual(-19.,0.,-19.,0.),bottom,19,Paper.DARK,900,HORIZONTAL_ALIGNMENT_CENTER)
