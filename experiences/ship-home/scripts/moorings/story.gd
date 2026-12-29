# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The same speaker on land, at the rail and after the handover.
const Ledger=preload("ledger.gd")
const Guest=Ledger.Guest
const REQUEST:=[
 "The seedlings are outgrowing their pots.",
 "Our pump knocks at every stroke.",
 "There is a shoal missing from my chart.",
 "This morning we baked in three tiny pans.",
 "Three weeks of letters are on that boat.",
 "I had to hold the mirror steady by hand."
]
const DETAIL:=[
 "The trays go on the shaded side of the pier.",
 "Keep the packing on the new piston.",
 "The buoys will mark a safe passage at night.",
 "We can bake for the whole quay in one batch.",
 "One letter came all the way from the first camp.",
 "With a firm mount we can chart the faint stars."
]
const RESULT:=[
 "The first roots have reached the water.",
 "Listen. One smooth stroke after another.",
 "There is a lit path through the shoal now.",
 "Smell that? The first loaves are cooling.",
 "Every house has had a visit today.",
 "Come at dusk. I can show you a double star."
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
 var note:=t("A boat has arrived with our supplies.")
 var mood:="worried"
 match phase:
  Ledger.QUIET:
   if detail:
    speech=t(DETAIL[role]);mood="curious"
    note=t("Help unload and the floating market can open.")
   options.append(["quay_join",t("I can help unload"),v.id])
   if not detail:options.append(["quay_detail",t("What will it change?"),v.id])
  Ledger.EXPECTED:
   mood="warm";speech=t(DETAIL[role]);note=t("The village boat is ready. No fuel needed.")
   options.append(["quay_sail",t("Take the boat together"),v.id])
   options.append(["quay_decline",t("Leave this job"),v.id])
  Ledger.LANDED:
   mood="pleased";speech=t("You kept the crate steady the whole way.")
   note=t("We can open the market as soon as we sign.")
   options.append(["quay_open",t("Hand over the crate"),v.id])
  Ledger.OPEN:
   mood="pleased";speech=t(RESULT[role]);note=t("Our stall is open on the water.")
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
 var speech:=t("Set the dial to the number I show you.")
 var mood:="warm"
 match here:
  "partner":
   match phase:
    Ledger.EXPECTED:
     options.append(["quay_follow",t("Show me the winch"),v.id])
     note=t("Line up the pointer, then engage the lever.")
    Ledger.LANDED:
     mood="pleased";speech=t("Ready. We can take it back together.")
     options.append(["quay_follow",t("Show me the boat"),v.id])
    Ledger.OPEN:
     mood="pleased";speech=t(RESULT[Guest.role(book,v.id)])
     note=t("Trade at the floating market")
     var left:int=book.waiting(v.ship,v.id)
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
  "quay_decline":return t("The boat will wait if you change your mind.")
  "quay_open":return t("Trade at the floating market")
  "quay_trade","quay_wait":return v.platform.cargo_hint(v.ship,Ledger.exchange(book,v.entry,v.id))
  "quay_work":return t("Line up the pointer, then engage the lever.")
  "quay_help":return t("Your partner handles all three stages.")
  "quay_follow":return v.action_for("winch" if book.moorings.phase(v.id)==Ledger.EXPECTED else "boat")
  "quay_join":return t("Help unload and the floating market can open.")
  _:return t("The village boat is ready. No fuel needed.")
