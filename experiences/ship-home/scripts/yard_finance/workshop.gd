# SPDX-License-Identifier: GPL-3.0-or-later
extends "../station_workshop.gd"
## Same counter, controls, purchase review and Back behaviour as the yard.
## The extra rows only choose an action. Money moves after services_paper.
const Sale = preload("checkout.gd")
const Words = preload("words.gd")
const Price = Words.Price
const MODES := ["cash", "loan", "save"]
const REPAY := ["half", "pay", "extra"]
var choices: Array[Button] = []
var payments: Array[Button] = []
var pin: Button
var mode := ""
var context: Array = []
var view: Dictionary = {}
var selection: Dictionary = {}
var book: Sale.Ledger


func setup(computer):
	super.setup(computer)
	for i in MODES.size():
		choices.append(hit(Rect2(99, 407 + i * 66, 587, 55), "", pick.bind(MODES[i])))
	for i in REPAY.size():
		payments.append(hit(Rect2(348 + i * 115, 132, 108, 50), "", pick.bind(REPAY[i])))
	pin = hit(Rect2(), "", track)
	visibility_changed.connect(_visibility)
	_reset_buttons()


func _visibility():
	if not visible:
		context.clear()
		mode = ""
		book = null


func _reset_buttons():
	for b in choices + payments:
		b.hide()
	pin.hide()
	view = {}
	selection = {}


func present():
	_reset_buttons()
	var w = pc.ship.flight.avionics.world
	if pc.page not in [pc.FLEET, 2]:
		context.clear()
		mode = ""
		super.present()
		return
	var id: String = pc.items[pc.index].id
	var scope := [pc.page, pc.ship.profile, pc.freight_port(), pc.ship.store.model, id, w.get_instance_id()]
	if context != scope:
		mode = ""
		context = scope
	book = w.get("finance")
	super.present()
	if not book:
		return
	if pc.page == 2:
		if pc.confirmation.is_empty():
			_offer_pin(id, Rect2(392, 132, 294, 50))
		return
	var yard = pc.yard
	if id == Sale.Ledger.HULL and not Sale.Fleet.owned(pc.ship.store, id):
		view = Sale.comparison(pc)
		if not view.is_empty():
			_prepare_offer()
	elif id == yard.current and yard.focus_slot >= 0:
		if mode in REPAY:
			mode = ""
		_offer_pin(yard.module_rows[yard.focus_slot].id, Rect2(780, 457, 401, 56))
		if mode == "goal" and pin.visible:
			pc.action.text = pin.accessibility_name
			pc.action.disabled = false
	elif book.pledged(Sale.Ledger.HULL):
		_prepare_payment()
	else:
		mode = ""
	if mode == "goal" and not pin.visible:
		mode = ""
	if pc.confirmation.has("finance") and pc.confirmation != selection:
		pc.confirmation.clear()
	if id == yard.current and yard.focus_slot < 0 and mode not in REPAY:
		var status := Words.goal_status(pc)
		if not status.is_empty():
			pc.notice.text = status
	message = pc.notice.text
	queue_redraw()


func _offer_pin(sku: String, rect: Rect2):
	selection = Sale.order(pc, "goal", sku)
	if selection.is_empty():
		return
	pin.position = rect.position
	pin.size = rect.size
	pin.accessibility_name = Words.t("Unpin goal" if selection.goal.is_empty() else "Set as goal")
	if selection.goal.is_empty():
		pin.accessibility_name = preload("goal.gd").pin(pc, sku, pin.accessibility_name)
	pin.show()


func _prepare_offer():
	if mode not in MODES:
		mode = "cash"
	for i in pc.items.size():
		buttons[i].size.y = 195
	var names := [Words.t("Buy outright"), Words.t("Loan"), Words.t("Stop saving" if book.saving() else "Save up")]
	var prices := [Price.money(view.cash.price), Words.t("%s now · %s total") % [
			Price.money(view.terms.down), Price.money(view.total)], Words.progress(view.cash)]
	if not view.save.is_empty():
		prices[2] = Words.t("About %d freight runs") % view.save.runs
	for i in choices.size():
		choices[i].show()
		choices[i].accessibility_name = names[i] + " · " + prices[i]
	view.names = names
	view.prices = prices
	if mode == "cash":
		return
	selection = Sale.order(pc, mode, Sale.Ledger.HULL)
	pc.action.disabled = selection.is_empty()
	var reason: String = pc.Ships.access_block(pc, Sale.Ledger.HULL)
	if mode == "loan":
		pc.title.text = Words.t("Loan for Bison")
		pc.action.text = Words.t("Borrow for Bison")
		pc.notice.text = Words.cash_left(view.loan)
		if pc.confirmation == selection and not selection.is_empty():
			pc.notice.text = Words.loan_summary(view)
	else:
		pc.action.text = names[2]
		pc.notice.text = Words.progress(view.cash)
	if reason != "":
		pc.notice.text = reason


func _prepare_payment():
	var linked := Sale.additional(pc.ship.flight.avionics.world) or book.extra_enabled()
	var labels := [Words.t("Half"), Words.t("Max"), Words.t("Jobs +" if book.extra_enabled() else "Jobs")]
	for i in payments.size():
		payments[i].visible = linked or i < 2
		payments[i].position.x = 348 + i * (115 if linked else 173)
		payments[i].size.x = 108 if linked else 165
		payments[i].accessibility_name = labels[i] if linked else Words.t("Pay part" if i == 0 else "Pay up to balance")
	if mode == "extra" and not linked:
		mode = ""
	if mode not in REPAY:
		if pc.yard.selected == pc.yard.current:
			pc.notice.text = Words.paid(book) + "\n" + Words.automatic(book)
		mode = ""
		return
	selection = Sale.order(pc, mode, Sale.Ledger.HULL)
	pc.action.show()
	pc.action.disabled = selection.is_empty()
	pc.title.text = Words.paid(book)
	if mode == "extra" and not selection.is_empty():
		pc.action.text = Words.t("Pay from jobs" if selection.enable else "Freight only")
		pc.notice.text = Words.instruction(selection.enable, pc.confirmation == selection)
		return
	if selection.is_empty():
		pc.action.text = Words.t("Keep return fare")
		pc.notice.text = Words.paid(book)
		return
	pc.action.text = Words.payment(selection.funds.price)
	if pc.confirmation.is_empty():
		pc.notice.text = Words.paid(book)
		return
	var left: int = book.remaining() - selection.funds.price
	pc.notice.text = Words.t("Bison · %s left to pay") % Price.money(left) if left else Words.t("Release Bison")
	pc.notice.text += "\n" + Words.cash_left(selection.funds)


func pick(next: String):
	if pc.page != pc.FLEET or pc.instrument != self or pc.papers.visible:
		return
	mode = next
	pc.confirmation.clear()
	pc.draw_selection()


func track():
	if not pin.visible or pc.instrument != self or pc.papers.visible or not pc.confirmation.is_empty():
		return
	var saved := Sale.commit(pc, selection)
	mode = ""
	pc.draw_selection()
	if not saved:
		pc.notice.text = Words.t("No changes saved")
	queue_redraw()


func move_cursor(dir: Vector2i) -> bool:
	if pc.page != pc.FLEET or not book:
		return super.move_cursor(dir)
	if not view.is_empty() and dir.y:
		pick(MODES[clampi(MODES.find(mode) + dir.y, 0, MODES.size() - 1)])
		return true
	if mode in REPAY:
		if dir.x:
			var last := 2 if payments[2].visible else 1
			pick(REPAY[clampi(REPAY.find(mode) + dir.x, 0, last)])
		elif dir.y > 0:
			pick("")
		return true
	if payments[0].visible and dir.y < 0:
		pick("half")
		return true
	if mode == "goal":
		pick("")
		return true
	var slot: int = pc.yard.focus_slot
	if pin.visible and ((dir.x > 0 and slot >= 3) or (dir.x < 0 and slot < 3)):
		pick("goal")
		return true
	return super.move_cursor(dir)


# Called by FleetDesk only, after the computer has checked port and access.
func finance_action(id: String) -> bool:
	if not book or mode in ["", "cash"]:
		return false
	if id != pc.yard.selected or pc.ship.flight.avionics.world.get("finance") != book \
			or (mode in ["loan", "save"] and id != Sale.Ledger.HULL):
		pc.confirmation.clear()
		pc.refresh()
		return true
	if mode == "goal":
		track()
		return true
	var fresh := Sale.order(pc, mode, Sale.Ledger.HULL)
	if fresh.is_empty() or fresh != selection or (not pc.confirmation.is_empty() and pc.confirmation != fresh):
		pc.confirmation.clear()
		pc.draw_selection()
		pc.notice.text = Words.t("Choose again")
		return true
	if mode != "save" and pc.confirmation.is_empty():
		pc.confirmation = fresh
		pc.draw_selection()
		return true
	var op := mode
	pc.confirmation.clear()
	var ok := Sale.commit(pc, fresh)
	mode = ""
	pc.refresh()
	if not ok:
		pc.notice.text = Words.t("No changes saved")
	elif op == "extra":
		pc.notice.text = Words.t("Freight and job payments on" if fresh.enable else "Freight stays at 25% of profit.")
	elif op in REPAY:
		pc.notice.text = Words.paid(book)
	elif op == "loan":
		pc.notice.text = Words.t("Bison is here · Board or hire a pilot")
	else:
		pc.notice.text = Words.t("Saving for Bison" if book.saving() else "Goal cleared")
	return true


func draw_fleet():
	if view.is_empty():
		super.draw_fleet()
		for i in payments.size():
			if payments[i].visible:
				_badge(payments[i], mode == REPAY[i])
		_draw_pin()
		return
	paper("Shipyard", "ship", pc.latest_label.text)
	for i in pc.items.size():
		var item: Dictionary = pc.items[i]
		var r := buttons[i].get_rect()
		var c := r.get_center()
		# The selected ship is the subject. Only a purchase option has focus.
		card(r, false)
		centered(c.x, r.position.y + 32, Sale.Fleet.MODELS[item.id].title, 260, 23)
		hull(item.id, c, 206)
		P.pill(self, Rect2(c.x - 102, r.end.y - 46, 204, 35), P.HEAD if i == pc.index else P.SOFT)
		centered(c.x, r.end.y - 22, item.status, 184, 19, P.CREAM if i == pc.index else P.HEAD)
	for i in choices.size():
		var r := choices[i].get_rect()
		card(r, mode == MODES[i])
		P.print_at(self, r.position + Vector2(17, 35), view.names[i], 172, 19, P.HEAD)
		P.print_at(self, r.position + Vector2(196, 35), view.prices[i], 371, 19, INK, 2)
	if mode == "loan":
		_draw_loan()
		if pc.confirmation.has("finance"):
			P.lines(self, Rect2(780, 474, 401, 54), Words.cash_left(view.loan), 18, P.MUTED)
			return
	else:
		Comparison.draw(self, pc.yard.current, pc.yard.selected)
	note()


func _draw_loan():
	heading(Words.t("Loan for Bison"), "ship")
	var terms: Dictionary = view.terms
	P.print_at(self, Vector2(780, 219), Words.t("Repay %s") % Price.money(view.debt), 401, 25, P.HEAD)
	P.print_at(self, Vector2(780, 251), Words.t("%s borrowed · 8%% once (%s)") % [
			Price.money(terms.principal), Price.money(terms.fee)], 401, 18, INK)
	P.lines(self, Rect2(780, 270, 401, 55), Words.t("25% of net freight earnings. No charge while away."), 19, INK)
	if not view.work.is_empty():
		P.print_at(self, Vector2(780, 352), Words.t("About %s × %d runs") % [
				Price.money(view.work.payment), view.work.runs], 401, 19, OCEAN)
	P.lines(self, Rect2(780, 368, 401, 96), Words.t("Fly or hire a pilot here. Only Bison is pledged. Pay it off here anytime."), 19, P.HEAD)


func _badge(b: Button, focus: bool):
	var r := b.get_rect()
	P.pill(self, r, P.HEAD if focus else P.SOFT)
	centered(r.get_center().x, r.get_center().y + 7, b.accessibility_name, r.size.x - 18, 19, P.CREAM if focus else P.HEAD)


func _draw_pin():
	if pin.visible:
		_badge(pin, mode == "goal")


func draw_outfitting():
	super.draw_outfitting()
	_draw_pin()
