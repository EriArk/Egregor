# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A sample shared by two merchants. No online rights, currency or clothing
## are implied by this receipt. Field Link still owns identity and all sends.
const Proof = preload("proof.gd")
const L = preload("../game_language.gd")
const KEY := Proof.KEY + "/beret"
const ASK := "punch-ask"
const ISLAND := "punch-island"
const STATION := "punch-station"
const PLACE := "punch-display"
const HOST := "punch-receive"
const CONTACT := "punch-contact"
const OPEN := "punch-link"
const DONE := "punch-leave"
const TOPICS := ["sample","needle","window","tray","table"]


static func t(words: String) -> String:
	return L.t(words,"bazaar-window")


static func reply(id: String, words: String) -> Dictionary:
	return {"id":id,"title":t(words)}


static func topic(gift: Dictionary, who: String) -> String:
	var sample: Dictionary = gift.get("stand",{})
	if who == "Wisp":
		if sample.is_empty():return "sample"
		return "window" if sample.has("display") else "needle"
	if who == "Vale" and not sample.is_empty():
		return "table" if sample.has("display") else "tray"
	return ""


static func opening(value: String) -> Dictionary:
	match value:
		"sample":return reply(ASK,"Who’s the beret for?")
		"tray":return reply(ASK,"Show Wisp’s sample")
		"table":return reply(ASK,"How do I invite a friend?")
		_:return reply(ASK,"Where can I try it on?")


static func fitting(square, row: Dictionary, ticket: Dictionary, host: bool) -> void:
	square.tell(row,[t("You see to your guests. I’ll see to it that this sample doesn’t go home on somebody’s head." if host else "There we go. Tell them to look for the red beret at the rental office. Everybody knows where I sit. Even the gulls.")],
		[reply(CONTACT,"How do I invite a friend?"),reply(DONE,"I’ll catch up with them here")],ticket)


# A shop session can end between pages. Each reply is dispatched by Encounter
# only after a new check of actor, range, pilot, evidence and current receipt.
static func answer(square, row: Dictionary, ticket: Dictionary, id: String, can_host: bool) -> String:
	var pages := []
	var choices := []
	match ticket.topic:
		"sample":
			if id in [ISLAND,STATION]:return id
			if id == ASK:
				pages=[t("Don’t move. There’s a pin in the brim. There, you can breathe now. Two clans want this beret for their stalls, and I’ve only got time to dress one window before supper."),t("The island crew want ribbons to tie it down. On the orbital station, under that lovely glass dome, they want a magnetic stand. Which one shall we take to Vale for the fitting?")]
				choices=[reply(ISLAND,"Ribbons for the island"),reply(STATION,"Magnets for the station"),reply(DONE,"Another time")]
		"needle","window":
			if id == ASK:
				pages=[t("See the gold braid? That’s the Merchant pattern. You can try it on at your ship’s fabricator before you use a single cartridge. My booth’s just round the corner if you’re in a hurry."),t("Tell Vale to keep the tape measure. With the amount he charges for floor space, he ought to know how big his own desk is." if ticket.topic=="needle" else "The other stand is on my workbench. If Vale comes looking for it before supper, tell him I’ve sewn my sleeve to it.")]
				choices=[reply(DONE,"Thanks, Wisp")]
		"tray":
			if id==PLACE or (id==HOST and can_host):return id
			if id == ASK:
				pages=[t("Good knots. Last time that lot held a fair on their island, we were fishing hats out of the harbour till dark." if ticket.gift.stand.terrain=="island" else "That clicks in nicely. Try getting it off. Go on. Easy on the braid, there’s a catch underneath. Station folk think of everything."),t("Sales take a stall. I let those by the week. For a fitting? Here, I’ll move my coffee. Set it on the brass tray.")]
				choices=[reply(PLACE,"Put it on the tray")]
				if can_host:choices.append(reply(HOST,"I’ll host the fitting"))
				choices.append(reply(DONE,"Another time"))
		"table":
			if id in [ASK,CONTACT]:
				pages=[t("Pick a friend in Field Link. “Share stop” puts the island address in a draft. Send it when you’re ready. You can invite them aboard or call them there, too.")]
				choices=[reply(OPEN,"Open Field Link"),reply(DONE,"I’ll catch up with them here")]
			elif id==OPEN:
				# Use the normal contacts view. Do not pick a recipient,
				# overwrite a draft, call, send or auto-accept an invite.
				square.ship.comms.open(false)
	if not pages.is_empty():square.tell(row,pages,choices,ticket)
	return ""


static func change(next: Dictionary, stage: String, id: String, now: int) -> bool:
	if stage=="sample" and id in [ISLAND,STATION]:
		next.stand={"terrain":"island" if id==ISLAND else "station","at":now}
		return true
	if stage=="tray" and id in [PLACE,HOST]:
		next.stand.display=now
		next.stand.host=id==HOST
		return true
	return false


static func page(h, sample: Dictionary, past: bool) -> Dictionary:
	if sample.is_empty() or sample.has("display")!=past:return {}
	var tip := t("A meeting spot at the Bazaar" if past else "Bring the sample to Vale")
	var note := t("Wisp needs to check the fit of a ribbon stand before the berets go to the clan’s island fair. I’ll set it up at Vale’s office." if sample.terrain=="island" else "The clan’s shop under the orbital dome has steel counters. Wisp wants to try the magnetic stand on Vale’s desk before she sends it up.")
	return {"key":KEY,"title":t("One red beret"),"art":"bazaar-punch",
		"ink":"beret","bazaar_stamp":true,"history":past,
		"goal":-1 if past else Proof.SITE,"pay":0,"tip":tip,"steps":[[tip,past]],
		"drop":"","locked":"","contact":t("Vale · Rental office"),"note":t("Wisp’s red beret marks our meeting spot at the rental office. I can send a friend the island address from Field Link.") if past else note,
		"lead":t("Try the Merchant pattern at your fabricator. A fitting uses no cartridges." if past else "Look for the coffee ring on the plan of the stalls. Vale swears that’s a landmark."),"footer":"",
		"pilot":h.profile,"session":h.store.pilot.get_instance_id(),"stamp":sample.duplicate(true),
		"pin":h.store.tracked_job}
