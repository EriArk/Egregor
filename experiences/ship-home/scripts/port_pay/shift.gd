# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One paid dock inspection per port and crew rotation. Clock and receipts
## belong to the campaign, across ships, menu visits and reloads.
const R = preload("../egregore_regions.gd")
const Places = preload("../school_map/words.gd")
const Bill = preload("../ship_service/bill.gd")
const L = preload("../game_language.gd")
const Money = preload("settlement.gd")
const Loan = preload("../yard_finance/ledger.gd")
const Outcome = preload("../haul/sheet.gd")
const JOB := "port-shift"
const WAGE := 200
const KEY := Loan.INSPECTION_KEY
const READER := &"port_pay_reader"

static func t(source: String) -> String:
	return L.t(source, "port-pay")

static func gate(site: int) -> int:
	return R.GATE_CONTACT[R.CONTACTS[site].sector]

static func _receipt(row: Variant, site: int, now: int) -> bool:
	if not row is Dictionary:
		return false
	if row.get("v") == 2:
		if row.size() != 8 or not Money.whole(row.get("withheld"), 1, Loan._share(WAGE)):
			return false
	elif row.get("v") != 1 or row.size() != 7:
		return false
	return Money.whole(row.get("at"), 0, now) and row.get("pay") == WAGE \
		and Money.whole(row.get("payer")) and int(row.payer) in [site, gate(site)] \
		and Money.whole(row.get("rack"), 0, Bill.MAGAZINE) \
		and Money.whole(row.get("hull"), 0, 100) and Money.whole(row.get("tank"), 0, Bill.FULL)

static func valid(port: Dictionary, site: int, now: int) -> bool:
	if not port.has(KEY):
		return true
	var book: Variant = port[KEY]
	return site in R.PORT_CONTACT and book is Dictionary and book.size() == 2 \
		and _receipt(book.get("first"), site, now) and _receipt(book.get("last"), site, now) \
		and (book.first == book.last or book.first.at < book.last.at)

# This priority is a claim against spendable cash, never another balance.
# Like the open menu, it cannot survive a reload. No scene reference is
# stored in the port ledger, and volunteers never displace existing holds.
static func _reading(pc) -> bool:
	var h = pc.ship
	if pc.wallet.inspecting_port() or (pc.visible and pc.page == pc.BOARD):
		return true
	if h.get("survey") and h.survey.visible and h.survey.talk.page in ["hello", "why"]:
		return true
	return h.paused and h.get("menu") != null and h.menu.page == "journal" and h.menu.journal.recording.view == "work"

static func release(pc) -> void:
	var w = pc.ship.flight.avionics.world
	if w.has_meta(READER) and w.get_meta(READER).reader.get_ref() == pc:
		w.remove_meta(READER)

static func held(w, payer: int) -> int:
	if not w.has_meta(READER):
		return 0
	var claim: Dictionary = w.get_meta(READER)
	if claim.payer != payer:
		return 0
	var pc = claim.reader.get_ref()
	if not pc or not _reading(pc) or pc.ship.flight.avionics.world != w \
			or pc.freight_port() != claim.site or pc.ship.profile != claim.profile \
			or not is_same(w.ports.get(str(claim.site)), claim.port) or not pc.ship.store.writable \
			or pc.ship.crew.bridge.guest or pc.ship.flight.remote_helm or pc.visiting() \
			or not pc.ship.day.pilot or not pc.ship.day.pilot.course.graduated or pc.ship.day.pilot.actor != claim.actor \
			or pc.ship.day.pilot.get_instance_id() != claim.session:
		w.remove_meta(READER)
		return 0
	return WAGE

static func _payer(pc, site: int) -> int:
	var h = pc.ship
	var w = h.flight.avionics.world
	if w.has_meta(READER):
		var claim: Dictionary = w.get_meta(READER)
		if held(w, claim.payer) and claim.reader.get_ref() == pc and claim.site == site:
			return claim.payer
	# Protect the same meal and staff pay as a new freight order. A quote
	# already in the player's hands stays valid if other work spends down.
	var payer := site if w.new_work_budget(site) >= WAGE else gate(site)
	if not w.ports.has(str(payer)) or w.new_work_budget(payer) < WAGE:
		return -1
	if _reading(pc):
		w.set_meta(READER, {"reader": weakref(pc), "payer": payer, "site": site,
			"port": w.ports[str(site)], "profile": h.profile, "actor": h.day.pilot.actor,
			"session": h.day.pilot.get_instance_id()})
	return payer

static func offer(pc) -> Dictionary:
	var h = pc.ship
	var site: int = pc.freight_port()
	if site not in R.PORT_CONTACT or h.crew.bridge.guest or h.flight.remote_helm or pc.visiting() \
			or not h.store.writable or not h.day.ready() or not h.day.pilot.course.graduated:
		return {}
	var w = h.flight.avionics.world
	var port: Dictionary = w.ports[str(site)]
	if not valid(port, site, w.now):
		return {}
	var last := int(port[KEY].last.at) if port.has(KEY) else -1
	if last >= 0 and w.now - last < w.Service.SHIFT:
		return {}
	# The regional station may commission the inspection if the local
	# invoices leave too little. Never borrow freight or workshop holds.
	var payer := _payer(pc, site)
	if payer < 0:
		return {}
	return {"id": JOB, "site": site, "payer": payer, "pay": WAGE, "last": last,
		"pilot": h.profile, "actor": h.day.pilot.actor, "model": h.store.model,
		"session": h.day.pilot.get_instance_id()}

static func describe(terms: Dictionary) -> Dictionary:
	if terms.is_empty():
		return {}
	return {"id": JOB, "name": t("Dock inspection"), "pay": WAGE,
		"site": terms.site, "payer": terms.payer, "price": 0,
		"measure": Outcome.cash(WAGE),
		"body": t("Inspect the hull, missile rack and fuel tank.")}

static func take_home(receipt: Dictionary) -> int:
	return int(receipt.pay) - int(receipt.get("withheld", 0))

static func paid(receipt: Dictionary) -> String:
	if receipt.has("withheld"):
		return Places.port_name(int(receipt.payer)) + " · " + Outcome.deposit(receipt.pay, receipt)
	return t("%s paid +%d local cr") % [Places.port_name(int(receipt.payer)), int(receipt.pay)]

static func finish(pc, terms: Dictionary, readings: Array) -> String:
	var h = pc.ship
	var a = h.flight.avionics
	var w = a.world
	if terms.is_empty() or terms != offer(pc) or readings != [floori(a.hull), a.missiles, Bill.reading(a.fuel)]:
		return t("Inspection changed. Check the offer again.")
	var site: int = terms.site
	var payer: int = terms.payer
	var port: Dictionary = w.ports[str(site)]
	var previous: Dictionary = port.get(KEY, {})
	var receipt := {"v": 1, "at": w.now, "pay": WAGE, "payer": payer,
		"hull": readings[0], "rack": readings[1], "tank": readings[2]}
	var repayment: Dictionary = {}
	if w.get("finance") and w.finance.extra_enabled():
		repayment = pc.YardSale.before_inspection(pc, terms)
	release(pc)
	if w.pay_local(payer, WAGE) != WAGE:
		return t("Inspection changed. Check the offer again.")
	port[KEY] = {"first": previous.get("first", receipt.duplicate()), "last": receipt}
	var part: int = pc.YardSale.after_inspection(pc, repayment, receipt) if not repayment.is_empty() else 0
	# after_inspection verifies the original gross wage against the same
	# receipt and both tills. Save only the actual voluntary deduction.
	if part > 0:
		receipt.v = 2
		receipt.withheld = part
		if previous.is_empty():
			port[KEY].first = receipt.duplicate()
	var region: Dictionary = h.store.region_state
	var systems: Dictionary = h.store.systems
	if not h.store.save(h.rows):
		if not repayment.is_empty():
			w.finance.restore(repayment.finance)
			w.captain_credits += part
		w.undo_local_payment(payer, WAGE)
		if previous.is_empty():
			port.erase(KEY)
		else:
			port[KEY] = previous
		h.store.region_state = region
		h.store.systems = systems
		return L.t("Save failed · Repeat the shift.", "ship-receipts")
	var note := paid(receipt)
	if a.fuel < a.TANK:
		if a.blocker("service") == "":
			if not w.devices.online("fuel-loop"):
				return note + "\n" + w.devices.hint("fuel-loop")
			return note + "\n" + t("Select Refuel or go back.")
		var near: int = h.flight.autopilot.nearest_service(h.flight)
		if near >= 0 and near != site:
			return note + "\n" + t("Fly on thrusters to %s for fuel.") % Places.port_name(near)
	return note + "\n" + t("Go back to resume your work.")
