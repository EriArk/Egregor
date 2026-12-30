# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## This page can start from either real document. Choosing a second
## delivery never changes the paper a captain showed at the counter.
const Proof = preload("proof.gd")
const L = preload("../game_language.gd")
const Wharf = preload("../workrooms/logbook.gd")
const Dinner = preload("../supper/receipt.gd")
const Routes = preload("../journal_route.gd")
const KEY := Proof.KEY
const TEA := KEY + "/tea"
const Showroom = preload("window.gd")
const HAT := Showroom.KEY
const Trip = preload("../linden_people/words.gd")
const ORS := Trip.KEY
const Tape = preload("../crown_signal/words.gd")
const CROWN := Tape.KEY
const Regulator = preload("../meridian_watch/inscription.gd")
const CLOCK := Regulator.KEY
const Letters = preload("../meridian_watch/pages.gd")
const LETTER := Letters.KEY


static func t(words: String) -> String:
	return L.t(words,"bazaar-punch")


static func evidence(w) -> Dictionary:
	var receipt := Wharf._signed(w)
	if not receipt.is_empty():
		return {"kind":"bill","at":receipt.time,"source":receipt.source,"dest":receipt.dest,
			"firm":receipt.get("firm",false),"signed":receipt.signed}
	var meal: Dictionary = w.record.dinner
	if meal.get("photo") == Dinner.SOUVENIR: return {"kind":"photo","at":meal.at}
	return {}


static func present(h) -> bool:
	return Dinner.owner(h) and h.store.pilot.world == h.flight.avionics.world \
		and is_instance_valid(h.flight.market)


static func row(h, past := false, key := KEY) -> Dictionary:
	if not present(h) or key not in [KEY,TEA,HAT,ORS,CROWN,CLOCK,LETTER]:return {}
	if key==LETTER:return Letters.entry(h,past)
	if key==CLOCK:return Regulator.entry(h,past)
	if key==CROWN:return Tape.entry(h,past)
	if key==ORS:return Trip.entry(h,past)
	var w = h.flight.avionics.world
	var gift: Dictionary = w.record.punch
	if key==HAT:return Showroom.page(h,gift.get("stand",{}),past)
	var tea: bool = key == TEA
	var stamp: Dictionary
	if tea:
		stamp = gift.get("tea",{})
		if stamp.is_empty() or stamp.has("served") != past:return {}
	else:
		if gift.is_empty() == past:return {}
		stamp = gift.evidence if past else evidence(w)
		if stamp.is_empty():return {}
	var photo: bool = stamp.get("kind") == "photo"
	var note := t("In the café photo there’s a black 03 sign to the left of the clock. Do any of the antique dealers on Bazaar Island know where it came from?" if photo else "Who stamped the back of my waybill? I could try the dealers on Bazaar Island. Somebody there must collect old tickets.")
	var lead := t("Rook keeps a ticket punch on his counter at CURIOS. He talks shop at either end of the counter.")
	var tip := t("Bazaar Island · CURIOS")
	var label := t("Rook’s curiosity shop")
	var footer := ""
	if tea:
		label=t("Moss · MOSS & TEA")
		note=t("Moss spotted all six holes. She put five cups on Rook’s tab and poured me the sixth. It smelt of apricots." if past else "Moss is trying out Rook’s punch at the café. I’ve got her first tea card, already punched six times.")
		lead=t("Five cups on my tab? That woman can count through solid brass. All right. I’d better go drink them." if past else "I’m waiting to see what Moss says about that card. Don’t give the game away.")
		tip=t("One cup of tea" if past else "Rook’s tea card")
	elif past:
		label=t("Rook · Transit service")
		tip=t("A ticket punch for my shelf")
		note=t("Rook recognised the old transit sign to the left of the clock. He used to repair their ticket punches. The one on his counter came from Pier 03." if photo else "Rook punched a strip of paper and held it up against my waybill. Every hole lined up. Even the gap, second from the left.")
		lead=Trip.t("punch") if not w.record.waiting_room.is_empty() else t("A conductor asked Rook to leave that gap alone. He’s with the Linden crew now. I’d like to ask him why.")
		footer=t("The replica fits on my specimen shelf aboard ship.")
	return {"key":key,"title":t("One cup of tea" if tea else "Second from the left"),"art":"bazaar-punch",
		"ink":"tea" if tea else "punch","bazaar_stamp":true,"history":past,
		"goal":-1 if past else Proof.SITE,"pay":0,"tip":tip,"steps":[[tip,past]],
		"drop":"","locked":"","contact":label,"note":note,"lead":lead,"footer":footer,
		"pilot":h.profile,"session":h.store.pilot.get_instance_id(),"stamp":stamp.duplicate(true),
		"pin":h.store.tracked_job}


static func append_pages(book) -> void:
	if book.tab == book.LATER:return
	for key in [KEY,TEA,HAT,ORS,CROWN,CLOCK,LETTER]:
		var page := row(book.ship,book.archive,key)
		if not page.is_empty():book.pages.append(page)


static func current(h, page: Dictionary) -> bool:
	if not present(h) or page.pilot != h.profile or page.session != h.store.pilot.get_instance_id():return false
	var fresh := row(h,page.history,page.key)
	return not fresh.is_empty() and page.stamp == fresh.stamp and fresh.goal == page.goal


static func act(book, page: Dictionary, slot: int) -> bool:
	return Routes.act(book,page,slot,current(book.ship,page) and not page.history)
