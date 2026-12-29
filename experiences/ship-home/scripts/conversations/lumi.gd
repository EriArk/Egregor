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
    return [t("One long flash, then two quick ones. That’s my answer to your light."),
     t("Our boats follow the lights. I wave too, in case someone’s looking.")]
   if visits%2==0:
    return [t("Back along the current! I know that light."),
     t("Our map ends where yours begins. Here, we can fold the two together.")]
   return [t("Sometimes I tuck my compass away and watch the bridge lamps."),
    t("Jade for the gardens, rose for the looms. Even my feet know the way.")]
  1:
   if visits==0:
    return [t("Watch the hoops. The little ones stop at the flowers before they fly through."),
     t("On the islands, use your scanner to find the flock. I look for the smallest one first.")]
   if visits%2==1:
    return [t("Three little lights by the hoops. Can you pick out the youngest?") if flock else
     t("A quiet moment between flocks. I can see every petal again."),
     t("I try to count them, but I always end up waving.")]
   return [t("I keep my lamp low over the flowers."),
    t("That way the little ones can see the path without losing sight of each other.")]
  _:
   if visits==0:
    return [t("A light sail needs no wind. It opens when it hears the beacon."),
     t("I like the instant before it opens. All that light in a single fold!")]
   if visits%2==1:
    return [t("See those threads between the spires? I check the tension with one finger."),
     t("If I pluck two at once, even my parcel hums.")]
   return [t("Miri reads the bridge lights. I watch how they run along the threads."),
    t("It’s easier to spot a loose one when it catches the rose light.")]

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
  pages.append(t("You’ve got the spool. Follow the bridge lights to the other end."))
  note=t("Spool → %s")%address(to)
 elif Trade.waiting(world,site):
  pages.append(t("The next boat will bring another bundle. Stay and watch the lights with me."))
  # A number frozen at the start of the story can outlive the next boat.
  # Keep the countdown on the quay card where it can follow the world clock.
  note=port_name(site)
 elif not world.devices.online():
  pages.append(t("Your hold is offline. Fit the compression module on the lower deck, then come back."))
 elif site==0:
  var destination:=1+Trade.batch(world.now,0)%2
  pages.append(t("Will you carry a spool across? The quartz is yours when you hand it over."))
  note=t("Spool → %s")%address(destination)+"   ·   +1 "+good("quartz")
  action="take";label=t("Take the spool")
 elif to==site:
  pages.append(t("Is that Miri’s spool for me? I have a piece of quartz for you."))
  note=t("Spool → %s")%name_tag(site)+"   ·   +1 "+good("quartz")
  action="deliver";label=t("Hand over the spool")
 else:
  var cost:String=Trade.COST[site]
  var count:=int(ship.store.drift.stock.get(cost,0))
  note="1 "+good(cost)+" ("+t("In hold: %d")%count+")  →  1 "+good(Trade.GOODS[site])
  if count<1:
   pages.append(t("Bring me a block of volatile ice from your hold and we can trade.") if site==1 else
    t("Bring me a piece of magnetite from your hold and we can trade."))
  else:
   pages.append(t("Trade a block of volatile ice for my carbon weave?") if site==1 else
    t("Trade a piece of magnetite for my signal relay?"))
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
