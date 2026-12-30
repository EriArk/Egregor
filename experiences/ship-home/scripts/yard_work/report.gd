# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Clerk, captain's log and conversation read the same local ledger. There is
## no parallel quest clock, and consulting the report never changes an order.
const Work = preload("refit.gd")
const Shift = preload("../trade_office/output_card.gd")
const Ports = preload("../school_map/words.gd")
const L = preload("../game_language.gd")


static func t(key: String) -> String:
	return L.t(key, "yard-return")


static func inventory(w) -> Dictionary:
	var yard: int = w.siskin.YARD
	return Shift.read(w, yard, w.port_service(yard))


static func material(part: Dictionary) -> String:
	return Shift.t(str(part.good).capitalize()) + " ×%d" % part.missing


static func supplier(i: Dictionary) -> String:
	if i.carrier == Work.R.SISKIN: return t("Siskin")
	if i.carrier == -2: return t("Your delivery")
	return Ports.port_name(i.source)


static func trace(k: Dictionary) -> Array[String]:
	var entries: Array[String] = []
	if k.origin != "batch": return entries
	var tally := 0
	for i: Dictionary in k.inputs:
		entries.append("%s ×%d · %s" % [supplier(i), i.used, str(i.lot).to_upper()])
		tally += i.used
	if tally < int(Work.Yard.INPUTS[0] + Work.Yard.INPUTS[2]):
		entries.append(t("Other material came from stock."))
	return entries


static func receipt(k: Dictionary) -> String:
	match k.origin:
		"purchase": return t("The clerk took %d cr and carried the box to the slip himself. Veika was waiting, screwdriver in hand.") % k.cost
		"stock": return t("One of the kits already in the warehouse went to Siskin. The consignments promised to other ports stayed on the shelf.")
		"casting": return t("Two recovered plates went into the crucible. The yard set aside one kit from batch %d for Siskin.") % k.number
		_: return t("The yard gave Siskin one kit from batch %d. These are the quantities actually used on that shift.") % k.number


static func source(k: Dictionary) -> String:
	match k.origin:
		"purchase": return t("Paid · %d cr") % k.cost
		"stock": return t("Yard stock")
		"casting": return t("Batch %d · %s") % [k.number, t("Recast plates")]
		_: return t("Materials for batch %d") % k.number


static func dispatch(v: Dictionary) -> String:
	var start := Ports.port_name(v.source)
	var end := Ports.port_name(v.dest)
	if v.has("received"): return t("Siskin’s first run since the accident is in the book. Loaded at %s, signed for at %s. All there.") % [start, end]
	return t("Siskin has left %s with her first load since the accident. Enno’s next stop is %s.") % [start, end]


static func request(w, line: Dictionary) -> String:
	var shift: Dictionary = line.local_shift
	if shift.remaining or shift.assembly or shift.melt >= 0: return t("The crew have the materials. One kit from the next available batch will go to Siskin.")
	if shift.slots == 0: return t("Finished parts are taking up the racks. An outgoing shipment will clear space for the next batch.")
	if shift.ready: return t("The crew have the materials. One kit from the next available batch will go to Siskin.")
	var j: Dictionary = w.jobs.get(str(w.siskin.YARD), {})
	var change: Dictionary = w.siskin.book.get("change", {})
	var missing := {}
	for part: Dictionary in line.inputs:
		if part.missing > 0: missing[w.GOODS.find(part.good)] = part
	var relevant := missing.has(j.get("good")) and not j.has("lines")
	if relevant:
		var port := Ports.port_name(j.source)
		var mine: bool = j.get("owner") == w.CAPTAIN
		if j.phase == "aboard": return (t("I have the shipment from %s. The Lantern warehouse can sign for it.") if mine else t("A shipment from %s is on its way. The shift can use it once the warehouse signs for it.")) % port
		if j.phase == "claimed": return (t("My booking is still open at %s. I can pick up the load there.") if mine else t("The load at %s has a carrier, but it’s still on the quay.")) % port
		if change.get("good") == j.good:
			if change.reason == "cancel" and j.born == change.born and j.source == change.source:
				return t("You gave up the booking. The job is open again at %s. You can still pick it up if nobody beats you to it.") % port
			if change.reason == "replace" and change.next == j.source:
				return t("The first run fell through. Instead of %s, the yard now expects a shipment from %s.") % [Ports.port_name(change.source), port]
		if j.phase == "open": return t("The yard has an open order at %s. You can pick up the cargo there or call a carrier.") % port
	if missing.has(change.get("good")):
		return t("The shift lost its delivery from %s. Before you set out, see who can still take the order.") % Ports.port_name(change.source)
	if missing.has(0): return t("The crew need provisions for the shift. Check the yard’s order before loading.")
	if missing.has(2): return t("Bring samples on a freight order, sell the yard some ore or take two hull plates to the foundry.")
	return t("The refit is booked. The yard will call when the next part is free.")


static func describe(w, line := {}) -> Dictionary:
	var b: Dictionary = w.siskin.book
	var d := {"state": t("Awaiting the tug"), "tip": t("Yard counter · Lantern Station"), "contact": t("Siskin · Yard order"),
		"note": t("“I can patch that hole with scrap,” Veika says. “But I’d like a proper relay between Enno and the next power surge.”"), "lead": t("Once the tug gets her into the cradle, the yard can open her up and see what’s salvageable."), "footer": ""}
	if not b.has("docked"): return d
	if not w.siskin.secured():
		d.state = t("Unloading at Lantern")
		d.lead = t("The tug has Siskin safely in dock. The warehouse still has to sign for the crates.")
		return d
	d.footer = t("Echo Orchard · %d crates accepted") % b.units if b.units else t("No goods on this run. Only mail.")
	if not b.has("kit"):
		if line.is_empty(): line = inventory(w)
		var needs: Array[String] = []
		if line.local_shift.remaining == 0 and line.local_shift.melt < 0 and line.local_shift.slots:
			for part: Dictionary in line.inputs:
				if part.missing: needs.append(material(part))
		d.state = t("Waiting for parts")
		if needs.size(): d.contact = t("Still needed · %s") % " · ".join(needs)
		d.lead = request(w, line)
		return d
	var k: Dictionary = b.kit
	d.contact = source(k)
	d.note = receipt(k)
	d.state = t("Fitting the drive")
	d.tip = t("Fitting · %d s left") % maxi(0, k.at + Work.FIT - w.now)
	d.lead = t("The yard is fitting the relay. The drive has to pass its checks before dispatch can give Enno another job.")
	if w.siskin.taking_home():
		d.state = t("Waiting for the crew")
		d.tip = t("Yard counter · Lantern Station")
		d.lead = t("The kit is ready. Enno and Veika are still on your ship. Take them to Lantern so they can sail again.")
	elif b.has("returned"):
		d.state = t("Cleared to sail")
		d.tip = t("Lantern shipyard")
		d.lead = t("The drive passed its checks. Enno and Veika are waiting for dispatch to find their next load.")
		if b.has("voyage"):
			d.state = t("First load delivered") if b.voyage.has("received") else t("Back on the line")
			d.tip = "%s → %s" % [Ports.port_name(b.voyage.source), Ports.port_name(b.voyage.dest)]
			d.lead = dispatch(b.voyage)
			var cargo: String = w.GOODS[b.voyage.good].capitalize()
			var product := L.t(cargo, "trade-office") if b.voyage.good == 3 else Shift.t(cargo)
			d.footer = t("First run · %s ×%d") % [product, b.voyage.units]
	return d


static func chat(w) -> Array:
	var b: Dictionary = w.siskin.book
	if not b.has("docked"): return [t("Once the tug gets her into the cradle, the yard can open her up and see what’s salvageable.")]
	if not w.siskin.secured(): return [t("The tug has Siskin safely in dock. The warehouse still has to sign for the crates.")]
	if not b.has("kit"): return [t("Veika wants a new relay. Says Enno’s no good as a fuse. He blows long before the lights go out."), t("See the gang at the yard counter. They’ll show you which load they’re waiting for. Don’t let Enno talk you into paying for it all.")]
	if not b.has("returned"): return [t("Veika’s got her relay. Enno came by to borrow a screwdriver and she chased him right back out of the shop.")]
	if b.has("voyage"): return [t("The first thing Enno did was ask for another load. Veika says that’s the surest sign the repairs took."), dispatch(b.voyage)]
	return [t("“Enno’s got the mailbag on his lap. I told him to keep his feet off my new wiring.”")]
