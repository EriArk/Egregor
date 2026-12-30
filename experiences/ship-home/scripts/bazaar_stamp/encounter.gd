# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Branches are replies of the live merchant, never a second input layer.
## The square must still own the merchant AND the document when we commit.
const Book = preload("leaf.gd")
const Proof = Book.Proof
const Showroom = Book.Showroom
const Campaign = preload("../yard_work/desk.gd")
const Sample = preload("keepsake.gd")
const Front = preload("front.gd")
const KEEPERS := {"Moss":"tea","Vale":"office","Wisp":"tailor","Rook":"curios"}
const ASK := "punch-ask"
const LOOK := "punch-look"
const KEEP := "punch-keep"
const HOST := "punch-host"
const ORDER := "punch-order"
const SERVE := "punch-serve"
const LEAVE := "punch-leave"


static func t(line: String) -> String:
	return Book.t(line)


static func counter(square, who: String, worn: bool) -> Node3D:
	return Sample.place(_pad(square,who),worn)


static func _pad(square, who: String) -> Node3D:
	var row: Dictionary = square.counters[who]
	var front := Vector3.BACK.rotated(Vector3.UP,row.yaw)
	var stand := Node3D.new()
	square.add_child(stand)
	stand.position = row.position - front*1.206 + Vector3.UP.cross(front)*Front.EDGE + Vector3.UP*(Front.TOP+Front.RISER)
	stand.rotation.y = row.yaw
	return stand


static func display_case(square, gift: Dictionary) -> void:
	var order: Dictionary=gift.get("stand",{})
	var request: String=order.terrain if order.has("display") else ""
	if is_instance_valid(square.window_case):
		if square.window_case.get_meta("terrain")==request:return
		square.window_case.hide()
		square.window_case.queue_free()
		square.window_case=null
	if request.is_empty() or not square.counters.has("Vale"):return
	square.window_case=_pad(square,"Vale")
	square.window_case.set_meta("terrain",request)
	preload("hat_stand.gd").place(square.window_case,request)


static func host_at(data: Dictionary) -> bool:
	var pilot: Variant = data.get("player_id")
	if not pilot is String or pilot.is_empty():return false
	if data.get("owner_id") == pilot:return true
	for place in data.get("places",[]):
		if place.get("tenant_id")==pilot:return true
	return false


static func _topic(gift: Dictionary, who: String) -> String:
	if gift.is_empty():return "evidence"
	if who == "Moss" and gift.tea.has("out") and not gift.tea.has("served"):return "card"
	if who != "Rook":return Showroom.topic(gift,who)
	if gift.tea.is_empty():return "order"
	return "paid" if gift.tea.has("served") else "pending"


static func offer(square, row: Dictionary) -> Dictionary:
	var h=square.ship
	if not Book.present(h) or not h.outside or h.passage_site()!=Proof.SITE \
			or h.flight.market!=square or not row.has("counter"):return {}
	var who: String=row.actor.speaker
	if not KEEPERS.has(who) or row.counter!=square.counters.get(who) \
			or row.counter.get("service")!=KEEPERS[who] or not square._still_here(row):return {}
	var w=h.flight.avionics.world
	var gift: Dictionary=w.record.punch
	var topic:=_topic(gift,who)
	if topic=="":return {}
	var proof: Dictionary=Book.evidence(w) if gift.is_empty() else gift.evidence
	if proof.is_empty():return {}
	return {"who":who,"topic":topic,"pilot":h.profile,"session":h.store.pilot.get_instance_id(),
		"evidence":proof.duplicate(true),"gift":gift.duplicate(true)}


static func choice(id: String, line: String) -> Dictionary:
	return {"id":id,"title":t(line)}


static func opening(ticket: Dictionary) -> Dictionary:
	if ticket.topic in Showroom.TOPICS:return Showroom.opening(ticket.topic)
	match ticket.topic:
		"evidence":return choice(ASK,"Show the café photo" if ticket.evidence.kind=="photo" else "Show the waybill")
		"card":return choice(ASK,"Hand over the tea card")
		"order":return choice(ASK,"Need a hand?")
		_:return choice(ASK,"How’s the punch?")


static func answer(square, row: Dictionary, ticket: Dictionary, answer_id: String) -> void:
	if ticket.is_empty() or answer_id==LEAVE:return
	if offer(square,row)!=ticket:return
	var pages: Array=[]
	var choices: Array=[]
	var data: Dictionary=square.desk.services.world_data
	var speaker: String=ticket.who
	var change:=""
	var photo: bool=ticket.evidence.kind=="photo"
	if ticket.topic in Showroom.TOPICS:
		change=Showroom.answer(square,row,ticket,answer_id,host_at(data))
		if change.is_empty():return
	match ticket.topic:
		"evidence":
			if speaker!="Rook":
				if answer_id!=ASK:return
				var clues={"Moss":"That silly thing of Rook’s! He put six little holes in my tea order. Now the CURIOS boy brings me six sacks every Wednesday.","Vale":"Transit used to rent a stall here to sell tickets. The keys came back to me. The brasswork went to Rook at CURIOS. I got the wrong end of that deal.","Wisp":"Try Rook, over at CURIOS. He brought me an old conductor’s coat to mend. Guess what I found in the lining. Three hundred tiny circles of blue paper."}
				pages=[t("Rook at CURIOS used to make those signs. You can tell by the corners. He clips them so the wind won’t knock a chip out of the enamel." if photo else clues[speaker])]
			elif answer_id==ASK:
				pages=[t("Forget the plank for a second. See the little 03 to the left of the clock? Black enamel in a brass frame. I know the fellow who made it." if photo else "A ticket on a freight bill? Oh, that takes me back. Hold your copy up to the light, would you? I’ll punch a strip off this price tag."),t("Me. I made the ticket punch too. The transit people sent it back for repairs the week they boarded up that departure." if photo else "There. Slide them together. Six little stars and a gap where the seventh ought to be. That’s my punch, all right. I made it for the transit office at Pier 03.")]
				choices=[choice(LOOK,"Let me see that punch"),choice(LEAVE,"Maybe later")]
			elif answer_id==LOOK:
				preload("../ticket_punch.gd").ring(square.ship)
				pages=[t("See that chip? I’d just picked up my file when the conductor grabbed my wrist. “Fix the spring, Rook. Leave the second tooth alone.”"),t("He’s with the Linden crew these days. Here, take the spare and ask him yourself. I copied it down to the chip. Cost me a perfectly good tooth.")]
				choices=[choice(KEEP,"Thanks, Rook")]
				if host_at(data):choices.append(choice(HOST,"I can host at the Bazaar"))
				choices.append(choice(LEAVE,"Maybe later"))
			elif answer_id==KEEP or (answer_id==HOST and host_at(data)):
				change=answer_id
		"card":
			if answer_id==ASK:
				pages=[t("Six cups? Rook still owes me for five. This one’s yours. Smell the leaves first. Apricots, right? And not an apricot in the pot.")]
				choices=[choice(SERVE,"Smells wonderful")]
			elif answer_id==SERVE:change=SERVE
		"order":
			if answer_id==ASK:
				pages=[t("I’ve put a new spring in the old one. Here, listen. One click to cut the ticket, another to let it go. Good for another thirty years."),t("Moss wants a punch for the café. We’re testing it on the tea cards. Mind taking the first one over? I’ve punched all six holes. I want to see if she spots it.")]
				choices=[choice(ORDER,"I’ll take it to Moss"),choice(LEAVE,"Maybe later")]
			elif answer_id==ORDER:change=ORDER
		"pending","paid":
			if answer_id==ASK:pages=[t("I’m waiting to see what Moss says about that card. Don’t give the game away." if ticket.topic=="pending" else "Five cups on my tab? That woman can count through solid brass. All right. I’d better go drink them.")]
	if not change.is_empty():
		var h=square.ship
		if not commit(h,ticket,change):
			h.notify(t("Couldn’t save the visit. Show Rook the evidence again." if ticket.topic=="evidence" else "Couldn’t save. Talk to me again and we’ll pick up here."))
			return
		square.refresh_punch()
		if change in [Showroom.PLACE,Showroom.HOST]:
			var current := offer(square,row)
			if not current.is_empty():Showroom.fitting(square,row,current,change==Showroom.HOST)
			return
		if change in [Showroom.ISLAND,Showroom.STATION]:
			h.notify(Showroom.t("Vale · Rental office"))
			return
		if change==ORDER:preload("../ticket_punch.gd").ring(h)
		if change==HOST:pages=[t("You get the guests together and I’ll get the punch. We can show them that trick with the light.")]
		elif change==KEEP:h.notify(t("The replica fits on my specimen shelf aboard ship."))
		elif change==ORDER:h.notify(t("Moss · MOSS & TEA"))
	if not pages.is_empty():square.tell(row,pages,choices,ticket)


# Only a completed reply from the same actor reaches here. No change in
# checkout, money, cargo, tenants or the player's replicated appearance.
static func commit(h, ticket: Dictionary, change: String) -> bool:
	if not h.store.writable or not Book.present(h) or ticket.pilot!=h.profile \
			or h.store.pilot.get_instance_id()!=ticket.session or not h.outside or h.passage_site()!=Proof.SITE:return false
	var w=h.flight.avionics.world
	var prev: Dictionary=w.record.punch
	if prev!=ticket.gift or ticket.topic!=_topic(prev,ticket.who):return false
	var next:=prev.duplicate(true)
	if change in [KEEP,HOST] and prev.is_empty() and ticket.who=="Rook" and ticket.evidence==Book.evidence(w):
		next={"version":1,"gift":Proof.ID,"host":change==HOST,"at":w.now,
			"evidence":ticket.evidence.duplicate(true),"tea":{}}
	elif change==ORDER and ticket.topic=="order":next.tea={"out":w.now}
	elif change==SERVE and ticket.topic=="card":next.tea.served=w.now
	elif not Showroom.change(next,ticket.topic,change,w.now):return false
	if not Proof.valid(next,w.now,w.record.dinner):return false
	w.record.punch=next
	if Campaign.save_campaign(h):return true
	w.record.punch=prev
	return false
