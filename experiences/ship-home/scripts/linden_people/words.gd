# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The testimony and the next ride use different times. Remember the
## account as it was heard, but take directions from the current service.
const L=preload("../game_language.gd")
const R=preload("../egregore_regions.gd")
const Line=preload("../public_line.gd")
const KEY:="return-flight/linden"
const ARCHIVE:=19
const COPY:={
	"name":"Ors · Conductor",
	"approach":"Talk to Ors",
	"hello":"The board over my head can be a minute or two out. That timetable in the brass frame once shorted me a whole stop.",
	"again":"You’re back! I know that look. Is it the old timetable again or have you got a question about your ticket?",
	"ask":"Which stop did it miss?",
	"rook":"Rook told me about the chipped tooth",
	"show":"Show me the old timetable again",
	"ticket":"Do I need another ticket?",
	"slip":"The trial run from Echo Orchard to Glass Atoll. See that empty line in between? I had the pen in my hand and no idea what to write.",
	"stub":"Now look at the stub. Second circle from the left, still whole. That was the first ticket I punched after we shut the doors.",
	"hall":"I’d been looking out the left window, straight into a waiting room. A woman under the clock was after an apple with her broom. Out from under one bench it came, straight under the next.",
	"snap":"I leaned right in to see if she’d catch it. Clamped my punch on the brass window trim like a fool. By the time I prised it loose the doors were shut and all I could see was stars.",
	"sound":"Rook wanted to file the teeth even. I wouldn’t let him. I wanted that exact click. The Crown Isle expedition made a recording of it. Even had me stand by the left window again.",
	"through":"Your ticket’s good all the way back to %s. We’re coming up on %s. For the next leg, look for %s at Pier %s.",
	"back":"It’s a return. You’ve already paid your way home to %s. Just keep the ticket and look for %s at Pier %s when you’re ready to go back.",
	"home":"We’ll set you down at %s. That’s your last stop. Next time, buy a return at the pier where you leave your ship.",
	"failed":"Couldn’t save Ors’s account. Ask him again.",
	"title":"One stop short",
	"tip":"The missing tooth",
	"reason":"Rook left a chip in his ticket punch at a conductor’s insistence. His name’s Ors. I’d like to hear his side of it.",
	"active":"Ors works on %s. Take the ferry between %s and %s. I’ll find him up front by the arrivals board.",
	"pier":"Pier %s · Return tickets",
	"onboard":"I’m on board. Ors is at the front, next to the old timetable in a brass frame.",
	"heard":"Ors saw a waiting room through the left window. He trapped the punch in the brass trim. That’s why the second circle on the ticket is still whole.",
	"next":"The Crown Isle expedition recorded that click. Why did they need Ors to stand at the same window?",
	"punch":"Ors told me about the waiting room. Now I know why he kept that chip."
}

static func t(key:String)->String:
	return L.t(COPY[key],"linden-ors")

static func duty(w)->int:
	# Ors works the atoll run until the new boat actually enters service.
	return Line.LINK if w.corridor in Line.PLANS else Line.IRIS

static func ticket_help(ticket:Dictionary)->String:
	var path:=Line.itinerary(ticket)
	var next:=Line.progress(ticket)+1
	var home:String=R.CONTACTS[path.front()].name
	if next==path.size()-1:return t("home")%home
	var line:=Line.route_at(path,next)
	if next==(path.size()>>1):return t("back")%[home,Line.NAMES[line],Line.PIERS[line]]
	return t("through")%[home,R.CONTACTS[path[next]].name,Line.NAMES[line],Line.PIERS[line]]

static func entry(h,past:bool)->Dictionary:
	var w=h.flight.avionics.world
	var saved:Dictionary=w.record.waiting_room
	if past:
		if saved.is_empty():return {}
	elif not saved.is_empty() or w.record.punch.is_empty():return {}
	var line:=duty(w)
	var route:Array=Line.ROUTES[line]
	var aboard:=Line.travelling(w.passage) and Line.route(w.passage)==line
	var site:int=h.passage_site()
	var goal:=site if site in route else ARCHIVE
	var detail:=t("onboard") if aboard else t("active")%[Line.NAMES[line],R.CONTACTS[route[0]].name,R.CONTACTS[route[1]].name]
	var contact:=t("name")
	if past:
		var trip:=Line.voyage(saved.ticket)
		contact+="  ·  "+Line.NAMES[Line.route(saved.ticket)]+" "+str(trip.number+1)
	return {"key":KEY,"title":t("title"),"art":"bazaar-punch","ink":"timetable",
		"bazaar_stamp":true,"history":past,"goal":-1 if past or aboard else goal,"pay":0,
		"tip":t("tip"),"steps":[[t("tip"),past]],"drop":"","locked":"","contact":contact,
		"note":t("heard" if past else "reason"),"lead":t("next") if past else detail,
		"footer":Line.NAMES[line]+"  ·  "+t("pier")%Line.PIERS[line],
		"pilot":h.profile,"session":h.store.pilot.get_instance_id(),
		"stamp":{"line":line,"aboard":aboard,"memory":saved.duplicate(true)},"pin":h.store.tracked_job}
