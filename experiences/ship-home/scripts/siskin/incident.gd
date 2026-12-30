# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Personal postal cutter on the campaign market, never a substitute for a
## public fleet vessel. One physical address, one waybill, one rescue log.
const R = preload("../egregore_regions.gd")
const Board = preload("../contract_board.gd")
const Refit = preload("../yard_work/refit.gd")
const L = preload("../game_language.gd")
const YARD := 0
const PIER := 1
const PARTY := "siskin-01"
const CREW := "Enno & Veika"
const SEATS := 2
const HOLD := Vector3(-335, 185, -344)
const SHELF := Vector3(-164, 105, 35)
const TUG := Vector3(37, 17, -43)
const TOW_TIME := 18
const SEARCH := 900
const FLIGHT := 24
var book: Dictionary = {}
# Ephemeral interlock while the suit is inside. Never restore an EVA on load.
var boarding := false
# Set only at real order transitions. A failed write is retried by the owner.
var dirty := false
var retry_at := 0


static func text(s: String) -> String:
	return L.t(s, "siskin")


func restore(data: Dictionary) -> void:
	book = data.duplicate(true)
	dirty = false
	retry_at = 0
	Refit.normalize(book)
	for k in book:
		if book[k] is float: book[k] = int(book[k])


func met() -> bool:
	return not book.is_empty()


func stranded() -> bool:
	return book.has("lost") and not book.has("tow")


func known() -> bool:
	return book.has("decoded") or book.has("fix") or book.has("tow")


func beacon() -> bool:
	return book.has("lost") and not book.has("decoded") and not book.has("recorder")


func decode(w) -> bool:
	# Once captured, an authentic packet can finish after the rescue.
	if not book.has("lost") or book.has("decoded"): return false
	book.decoded = w.now
	return true


func fix(w) -> bool:
	if not stranded() or known(): return false
	book.fix = w.now
	return true


func released() -> bool:
	return book.has("returned")


func on_run() -> bool:
	return book.has("depart") and not book.has("lost")


func taking_home() -> bool:
	return book.get("crew", "") == "aboard"


func ready_for_tug(now: int) -> bool:
	return stranded() and (book.has("evacuated") or now - int(book.lost) >= SEARCH)


func towing() -> bool:
	return book.has("tow") and not book.has("docked")


func secured() -> bool:
	return book.has("docked") and (book.units == 0 or book.has("received"))


func member(i: int) -> Dictionary:
	return {"id": PARTY + "/" + str(i), "label": text("Enno" if i == 0 else "Veika"),
		"model": "Casual_Male" if i == 0 else "Casual_Female",
		"wardrobe": "attendant" if i == 0 else "fitter",
		"uniform": Color("216e75") if i == 0 else Color("bd552d")}


# Reserve only an actual open Echo shipment. A busy market leaves the mail
# pouch as sole cargo. A mail flight creates no seller, fee or inventory.
func meet(w) -> bool:
	if met() or w.ships.has(str(R.SISKIN)): return false
	var s: Dictionary = w.new_hauler(PIER)
	w.ships[str(R.SISKIN)] = s
	book = {"version": 1, "met": w.now, "units": 0, "step": 0, "crew": ""}
	var job: Dictionary = w.jobs.get(str(YARD), {})
	if job.get("phase") == "open" and job.source == PIER and job.good == 0 \
			and not job.has("manifest") and not job.has("lines") and not job.has("facility"):
		w.assign_job(R.SISKIN, s, str(YARD))
	if not s.job.is_empty():
		book.units = job.units
		book.born = job.born
		book.lot = Board.freight_id(job)
	else:
		book.lot = "mail-%d-%d-%d" % [PIER, YARD, w.now]
		s.until = w.now + w.SERVICE_TIME
	return true


func departed(w, s: Dictionary) -> void:
	if released():
		Refit.departure(w, book, s)
		return
	if book.has("depart") or s.to != YARD or s.site != PIER: return
	book.depart = w.now
	s.until = w.now + FLIGHT


func received(w, job: Dictionary) -> void:
	if released():
		Refit.delivery(w, book, job)
		return
	if book.has("docked") and not book.has("received") and book.units > 0 and Board.freight_id(job) == book.lot:
		book.received = w.now
		dirty = true


# The normal board handles the two quays, the invoice, wages, unloading
# and every subsequent run. Only the interrupted leg belongs to the case.
func advance(w, s: Dictionary) -> bool:
	if released(): return false
	if secured():
		Refit.tick(w, YARD)
		return true
	if not book.has("depart"):
		if book.units == 0 and w.now >= s.until:
			s.phase = "post"
			s.start = w.now
			s.to = YARD
			s.fuel -= w.leg_fuel(PIER, YARD)
			departed(w, s)
		return true
	if on_run():
		if w.now < s.until: return true
		if book.units > 0: s.plan.pop_front()
		s.site = YARD
		s.start = w.now
		s.phase = "distress"
		book.lost = w.now
		w.report(R.SISKIN, text("Siskin missed check-in. No answer from Enno."))
	elif towing() and w.now >= book.tow + TOW_TIME:
		book.docked = w.now
		dirty = true
		if book.crew == "service":
			book.landed = w.now
			w.report(YARD, text("Lantern rescue brought Enno and Veika ashore."))
		w.next_step(R.SISKIN, s)
	return true


func position(w, offset := 0.0) -> Vector3:
	if not met(): return w.port_position(PIER, R.SISKIN)
	if released():
		var s: Dictionary = w.ships[str(R.SISKIN)]
		return w.leg_position(R.SISKIN, s.site, s.to, 1 if w.underway(R.SISKIN) else (2 if s.phase == "service" else 0),
			w.now + w.fraction + offset - s.start, s.until - s.start)
	if not book.has("depart"): return w.port_position(PIER, R.SISKIN)
	var t: float = w.now + w.fraction + offset
	if on_run():
		return w.port_position(PIER, R.SISKIN).lerp(HOLD, smoothstep(0., FLIGHT, t - book.depart))
	if not book.has("tow"): return HOLD
	return HOLD.lerp(w.port_position(YARD, R.SISKIN), smoothstep(0., TOW_TIME, t - book.tow))


func tender_position(w, id: int, offset: float) -> Vector3:
	if not met() or released() or id != w.RESPONDERS[0]: return Vector3.INF
	var t: Dictionary = w.tenders[str(id)]
	if t.patient == R.SISKIN:
		if t.phase == "repair": return HOLD + TUG
		var x: float = w.now + w.fraction + offset - t.start
		return w.port_position(t.site, id).lerp(HOLD + TUG, smoothstep(0., t.until - t.start, x))
	if towing() and t.phase == "return":
		var progress: float = (w.now + w.fraction + offset - book.tow) / TOW_TIME
		return position(w, offset) + TUG.lerp(w.port_position(YARD, id) - w.port_position(YARD, R.SISKIN),
			smoothstep(.72, 1., progress))
	return Vector3.INF


func take_in_tow(w) -> bool:
	if not ready_for_tug(w.now) or boarding: return false
	var t: Dictionary = w.tenders[str(w.RESPONDERS[0])]
	if t.patient != R.SISKIN or t.phase != "repair" or t.until > w.now: return false
	if book.crew == "":
		book.crew = "service"
		book.evacuated = w.now
	book.tow = w.now
	w.report(YARD, text("Siskin under tow to Lantern Station."))
	return true


# Only a verified, reachable EVA interaction calls this. No seat reservation
# at radio acquisition and no paid orbital contract on a rescue.
func work(w, index: int, call_tender := false) -> bool:
	if not boarding or not stranded() or not known() or book.step != index or index not in range(5): return false
	if call_tender and index != 4: return false
	if index == 4:
		if not call_tender and not w.embark_party(PARTY, CREW, SEATS): return false
		book.crew = "service" if call_tender else "aboard"
		book.evacuated = w.now
	elif index == 3:
		book.recorder = w.now
	book.step += 1
	return true


func land(w, site: int) -> bool:
	if site != YARD or not taking_home() or not w.disembark_party(PARTY): return false
	book.crew = "landed"
	book.landed = w.now
	w.report(YARD, text("Enno and Veika met by the medical team at Lantern Station."))
	return true


# The rescue team brings the recorder with the hull. Reading it ashore
# cannot award an EVA, passenger trip, decode, repair or shift.
func read_ashore(w) -> bool:
	if not book.has("docked") or book.has("recorder"): return false
	book.recorder = w.now
	return true


func transmission() -> String:
	if not met(): return text("Enno on Siskin. We carry the mail from Echo Orchard to Lantern Station.")
	if taking_home(): return text("Enno and Veika are aboard. Take them to Lantern Station.")
	if stranded():
		if book.has("landed"): return text("Enno and Veika are safely ashore. Siskin’s adrift, waiting for the tug.")
		if book.get("crew", "") == "service": return text("Rescue requested. The pod is clear.")
		if not known(): return text("No answer. An emergency carrier is repeating on the scanner.")
		return text("Damaged hull. Approach the open lock in a suit.")
	if towing(): return text("Siskin under tow to Lantern Station.")
	if secured(): return text("Grounded at the Lantern yard.")
	if book.has("docked"): return text("Waiting to unload at Lantern Station.")
	return text("Enno on Siskin. We carry the mail from Echo Orchard to Lantern Station.")
