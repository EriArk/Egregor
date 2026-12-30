# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same speaker on land, at the rail and after the handover.
const Ledger=preload("ledger.gd")
const Guest=Ledger.Guest
const REQUEST:=[
 "Those pots are too small for my seedlings. Roots poking out the bottom!",
 "Hear our pump knock? There. Once on every stroke.",
 "Open water, according to my chart. There’s a shoal right in the middle.",
 "Three little pans. That’s what we baked in this morning, with a whole quay to feed.",
 "Three weeks’ worth of letters on that boat. You should see the faces when I go by.",
 "I had to steady the mirror by hand. You could see my pulse in the stars."
]
const DETAIL:=[
 "I’ve got a spot for the seed trays on the shady side of the pier.",
 "Leave the new piston wrapped till I can fit it. I want it going in clean.",
 "I’ll set the buoys where they’ll show the safe way through, even at night.",
 "One batch in that oven and I’ve got bread for the whole quay!",
 "One envelope’s come all the way from the first camp. Imagine the trip it’s had.",
 "Once the mount holds the mirror steady, I can plot even the faint stars."
]
const RESULT:=[
 "The first roots have reached the water. Just the very tips.",
 "Listen to that pump now. Smooth as you please, stroke after stroke.",
 "Now there’s a string of lights through the shoal. I can trace it with my finger.",
 "Smell that? The first loaves are cooling. I’ve got my eye on a heel.",
 "I knocked on every door in the village today. Every last one.",
 "Come by at dusk. I’ve got a double star to show you."
]
static func t(line:String)->String:return Ledger.t(line)
static func row(v,items:Array)->void:
 var book=v.ship.store.frontier
 var phase:int=book.moorings.phase(v.id)
 var label:=Ledger.consignment(book,v.id)
 if phase==Ledger.LANDED:label=t("Hand over the crate")
 elif phase==Ledger.OPEN:label=t("Floating market")
 items.append(["quay_story",label,v.id])

static func village(v,detail:=false)->void:
 var book=v.ship.store.frontier
 var role:=Guest.role(book,v.id)
 var phase:int=book.moorings.phase(v.id)
 var options:=[]
 var speech:=t(REQUEST[role])
 var note:=t("The boat’s in with our supplies.")
 var mood:="worried"
 match phase:
  Ledger.QUIET:
   if detail:
    speech=t(DETAIL[role]);mood="curious"
    note=t("We can open the floating market once the crate’s unloaded and handed over.")
   options.append(["quay_join",t("I can help unload"),v.id])
   if not detail:options.append(["quay_detail",t("What will it change?"),v.id])
  Ledger.EXPECTED:
   mood="warm";speech=t(DETAIL[role]);note=t("The village boat is ready. No fuel needed.")
   options.append(["quay_sail",t("Take the boat together"),v.id])
   options.append(["quay_decline",t("Leave this job"),v.id])
  Ledger.LANDED:
   mood="pleased";speech=t("Look at that. The crate barely rocked the whole way.")
   note=t("We sign for the crate, then we can open the market.")
   options.append(["quay_open",t("Hand over the crate"),v.id])
  Ledger.OPEN:
   mood="pleased";speech=t(RESULT[role]);note=t("Our stall’s open at the floating market.")
   options.append(["quay_sail",t("Visit the floating market"),v.id])
 options.append(["close",book.t("Back")])
 v.open_menu(options,"town",false)
 v.conversation.person(v,v.id,speech,note,mood)

static func trade(v)->String:
 var book=v.ship.store.frontier
 var pair:=Ledger.exchange(book,v.entry,v.id)
 return book.t(book.Hold.GOODS[pair[0]][0])+" ×1   →   "+book.t(book.Hold.GOODS[pair[1]][0])+" ×1"

static func at_rail(v,here:String)->void:
 var book=v.ship.store.frontier
 var phase:int=book.moorings.phase(v.id)
 var options:=[]
 var note:=Ledger.consignment(book,v.id)
 var speech:=t("I’ll show you the number. That’s where the pointer goes.")
 var mood:="warm"
 match here:
  "partner":
   match phase:
    Ledger.EXPECTED:
     options.append(["quay_follow",t("Show me the winch"),v.id])
     note=t("Line up the pointer, then engage the lever.")
    Ledger.LANDED:
     mood="pleased";speech=t("Crate’s down. Shall we take it back to the village together?")
     options.append(["quay_follow",t("Show me the boat"),v.id])
    Ledger.OPEN:
     mood="pleased"
     var role:=Guest.role(book,v.id)
     note=t("Trade at the floating market")
     var left:int=book.waiting(v.ship,v.id)
     speech=preload("../quay_crew/rail.gd").line(Guest.ROLES[role],left>0,t(RESULT[role]))
     if left>0:options.append(["quay_wait",book.t("Next shipment in %d s")%left,v.id])
     else:options.append(["quay_trade",trade(v),v.id])
  "winch":
   options.append(["quay_work",t("Operate the winch"),v.id])
   options.append(["quay_help",t("Let my partner lead"),v.id])
  "boat":
   options.append(["quay_back",t("Return to the village"),v.id])
  _:return
 options.append(["close",book.t("Back")])
 v.open_menu(options,here,false)
 if here=="partner" or here=="winch":
  v.waterfront.portrait(v)
  v.conversation.person(v,v.id,speech,note,mood)
  v.conversation.animate(v.waterfront.pier.partner)

static func hint(v,row:Array)->String:
 var book=v.ship.store.frontier
 match row[0]:
  "quay_story":return t("A job for two") if book.moorings.phase(v.id)!=Ledger.OPEN else trade(v)
  "quay_decline":return t("The boat can wait. Ask again in the village.")
  "quay_open":return t("Trade at the floating market")
  "quay_trade","quay_wait":return v.platform.cargo_hint(v.ship,Ledger.exchange(book,v.entry,v.id))
  "quay_work":return t("Line up the pointer, then engage the lever.")
  "quay_help":return t("Your partner can lift, swing and lower the crate.")
  "quay_follow":return v.action_for("winch" if book.moorings.phase(v.id)==Ledger.EXPECTED else "boat")
  "quay_join":return t("We can open the floating market once the crate’s unloaded and handed over.")
  _:return t("The village boat is ready. No fuel needed.")
