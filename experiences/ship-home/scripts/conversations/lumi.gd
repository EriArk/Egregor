# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The names on the three quays also seed the actors. Only translate display
## strings. Visits belong to the captain's speech session, parcels to Trade.
const L=preload("../game_language.gd")
const Trade=preload("../lumi_exchange.gd")

static func t(source:String)->String:
 return L.t(source,"lumi-talk")

static func identity(site:int)->String:
 return "lumi/"+Trade.NAMES[site]

static func name_tag(site:int)->String:
 return t(Trade.NAMES[site])

static func port_name(site:int)->String:
 return t(Trade.PORTS[site])

static func good(sku:String)->String:
 return L.t(Trade.Hold.GOODS[sku][0],"goods")

static func address(to:int)->String:
 return name_tag(to)+" · "+port_name(to)

static func stories(site:int,visits:int,returning:bool,flock:bool)->Array:
 match site:
  0:
   if visits==0 and not returning:
    return [t("Did you catch that? One long flash and two quick ones. That was me answering your light."),
     t("The lights are enough to guide our boats. I wave anyway. What if someone’s waving back?")]
   if visits%2==0:
    return [t("I’d know that light anywhere! The current’s brought you back to us."),
     t("See where our map runs out? That’s the edge of yours. Put them together and the edges meet right here.")]
   return [t("Sometimes I leave my compass in my pocket and follow the bridge lamps."),
    t("Jade takes you to the gardens, rose to the looms. My feet turn before I’ve even thought about it.")]
  1:
   if visits==0:
    return [t("Keep an eye on the hoops. The little ones always stop for a visit with the flowers before they fly through."),
     t("Your scanner will pick up the flock on the islands. Me, I can’t settle till I’ve spotted the tiniest one.")]
   if visits%2==1:
    return [t("See those three little lights by the hoops? Which one do you think is the baby?") if flock else
     t("It goes so quiet between flocks. You can make out every petal again."),
     t("I always start counting on my fingers. Then I need that hand to wave goodbye.")]
   return [t("See how low I hold my lamp? Almost brushing the flowers."),
    t("Down here it lights the way for the little ones, and they can still see each other.")]
  _:
   if visits==0:
    return [t("You could wait all day for a breeze. A light sail opens the moment it hears the beacon, wind or no wind."),
     t("My favourite part’s just before it opens. How do you fit that much light into one little fold?")]
   if visits%2==1:
    return [t("Those threads between the spires? One little pluck tells me how tight they are."),
     t("But pluck two together and I can feel the bundle in my hands humming along.")]
   return [t("Miri can read those bridge lights like a chart. I like to watch the light run down a thread."),
    t("As soon as it turns rose, you can pick out a slack thread from here.")]

# The last page asks the question. The cost stays visible while reading and
# the first response is always safe, even with instant text and held Confirm.
static func offer(ship,site:int,visits:int,flock:bool)->Dictionary:
 var world=ship.flight.avionics.world
 var to:=int(world.lumi_market.get("to",0))
 var pages:=stories(site,visits,world.lumi_market.has("parcel"),flock)
 var note:=""
 var action:=""
 var label:=""
 var choices:Array=[]
 if site==0 and to:
  pages.append(t("That spool’s already with you. Keep the bridge lights in sight and you’ll reach the far side."))
  note=t("Spool → %s")%address(to)
 elif Trade.waiting(world,site):
  pages.append(t("Another bundle’s coming on the next boat. Want to watch the lights with me while we wait?"))
  # A number frozen at the start of the story can outlive the next boat.
  # Keep the countdown on the quay card where it can follow the world clock.
  note=port_name(site)
 elif not world.devices.online():
  pages.append(t("Your hold is offline. Fit the compression module on the lower deck, then come back."))
 elif site==0:
  var destination:=1+Trade.batch(world.now,0)%2
  pages.append(t("Could you take a spool across for me? They’ll give you a piece of quartz when you hand it over."))
  note=t("Spool → %s")%address(destination)+"   ·   +1 "+good("quartz")
  action="take";label=t("Take the spool")
 elif to==site:
  pages.append(t("Oh, is that my spool from Miri? I’ve got your piece of quartz right here."))
  note=t("Spool → %s")%name_tag(site)+"   ·   +1 "+good("quartz")
  action="deliver";label=t("Hand over the spool")
 else:
  var cost:String=Trade.COST[site]
  var count:=int(ship.store.drift.stock.get(cost,0))
  note="1 "+good(cost)+" ("+t("In hold: %d")%count+")  →  1 "+good(Trade.GOODS[site])
  if count<1:
   pages.append(t("Any volatile ice in your hold? Bring me one block and we can trade.") if site==1 else
    t("I could use some magnetite. Bring me one piece from your hold and I’ll trade you for it."))
  else:
   pages.append(t("How about my carbon weave for one block of your volatile ice?") if site==1 else
    t("I’ve got a signal relay here. Swap me a piece of magnetite for it?"))
   action="trade";label=t("Confirm trade")
 if not action.is_empty():
  choices=[{"id":"later","title":t("Not now")},{"id":action,"title":label}]
 return {"pages":pages,"note":note,"choices":choices,"action":action}

static func wait_note(world,site:int)->String:
 # The same whole seconds as the boat's live countdown.
 return t("Next delivery in %d s")%Trade.wait_text(world,site).to_int()

static func receipt(world,site:int,action:String)->String:
 if action=="take":return t("Spool → %s")%address(int(world.lumi_market.to))
 var delivery:=action=="deliver"
 var title:=t("Spool delivered") if delivery else t("Trade complete")
 return title+"   ·   +1 "+good("quartz" if delivery else Trade.GOODS[site])

static func refusal(world,site:int,result:String)->String:
 if result==world.devices.HINT:return t("Fit the compression module on the lower deck.")
 if result=="Cargo stack full":return t("Cargo stack full. Make room and try again.")
 if result.begins_with("Bring 1 "):return t("Needed in hold · 1 %s")%good(Trade.COST[site])
 if Trade.waiting(world,site):return wait_note(world,site)
 return t("Could not save. Nothing changed. Try again.")
