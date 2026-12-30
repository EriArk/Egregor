# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const Shore=preload("shore_text.gd")
## Read-only guidance. The normal game action owns the transaction and its receipt.
const LESSONS={
 "contract":["First contract","list","Find a freight offer at a port and book it for your ship.",3],
 "cargo":["Deliver cargo","cargo","Collect a consignment, fly to its destination and hand it over.",4],
 "fishing":["Fishing","fish","Cast from a pier, reel in a fish and keep your catch.",5],
 "mining":["Mining","ore","Find a working seam and time three cuts to recover ore.",3],
 "refine":["Process a sample","refresh","Start turning ore or a plant into a cartridge at the refinery.",3],
 "print":["Fabricate an item","work","Choose a blueprint, review the cost and start a print.",3],
 "collect":["Collect an order","bag","Pick up a finished order at the machine that made it.",3]}

var coach
var ship
var lot:=""
var request_after:=0

func setup(owner) -> void:
 coach=owner;ship=coach.ship
 ship.fishing.kept.connect(_finish.bind("fishing"))
 ship.mine.recovered.connect(_finish.bind("mining"))
 ship.computer.captain_freight.confirmed.connect(_freight)

func begin() -> void:
 request_after=ship.avatar_client.serial
 lot=""
 if coach.lesson=="cargo":lot=ship.computer.freight.manifest().get("id","")

func _finish(id:String) -> void:
 if coach.lesson!=id or coach.pilot=="" or ship.profile!=coach.pilot:return
 coach.step=LESSONS[id][3]-1
 coach._next()

func production(pilot:String,kind:String,request_id:int) -> void:
 if pilot==coach.pilot and request_id>request_after:_finish(kind)

func _freight(pilot:String,id:String,stage:int) -> void:
 if pilot!=coach.pilot or pilot!=ship.profile or id=="":return
 if stage in [1,2]:
  if coach.lesson=="contract":_finish("contract")
  elif coach.lesson=="cargo":lot=id
 elif id==lot:
  if stage==3:_finish("cargo")
  lot=""

func _hint(n:int,key:String,title:String,why:String) -> void:
 coach.step=n
 coach._hint(key,title,why)

func _arrows() -> String:return "D-pad" if coach.pad else "Arrows"
func _use() -> String:return ship.prompts.menu_key(true) if coach.pad else coach._key(0,6,"F")

func update() -> void:
 var pc=ship.computer
 var fab=ship.fabricator
 var freight:bool=coach.lesson in ["contract","cargo"]
 var craft:bool=coach.lesson in ["refine","print","collect"]
 if (pc.visible and not freight) or (fab.visible and not craft) or (ship.dock.visible and not freight) or (ship.mine.active and coach.lesson!="mining") or (ship.fishing.phase!=ship.fishing.Phase.AWAY and coach.lesson!="fishing"):
  _hint(0,coach._back(),"Return to the lesson","Close this activity to continue.");return
 if freight:_contracts()
 elif craft:_production(fab)
 else:_field()

func _inside() -> bool:
 if not ship.outside:return true
 if ship.visit_berth()!=ship.flight.berth:
  _hint(0,coach._stations(),"Recall your ship",ship.beacons.text(ship.beacons.transport_hint()))
 elif coach.voyage and ship._station()!="dock_lift":
  _hint(0,"LS" if coach.pad else coach._key(0,0,"W"),ship.beacons.text("Boarding lift"),ship.beacons.text("Return to your ship through the boarding lift."))
 else:_walk_to(ship.studio.exit_lift.global_position,"dock_lift","boarding lift",0)
 return false

func _travel(target:int) -> void:
 if coach.lesson=="cargo" and ship.computer.visible and ship.computer.page==ship.computer.BOARD and ship.computer.desk.has_shipment:
  coach._hint(coach._accept(),"Open journal",ship.beacons.text("Choose Route to plot a course to %s.")%str(ship.flight.avionics.CATALOG[target].name))
 elif ship.computer.visible or ship.dock.visible:
  coach._hint(coach._back(),"Return to the helm","Next stop · "+str(ship.flight.avionics.CATALOG[target].name))
 elif _inside():
  if ship.walker.seated:coach._passage(target)
  else:coach._visit("pilot","Cockpit","Take the helm to set a course.")

func _cargo_ready() -> void:
 var why:="Teal strips mean Cargo is ready. Try Inventory → Move to cargo with a personal item."
 if not ship.store.locker.held.is_empty():why="Your items stay on this ship. Check them under Cargo at the ship computer."
 coach._hint(coach._stations(),"Stations → Cockpit",why)

func _fit_cargo() -> void:
 var reason:String=ship.flight.avionics.world.devices.blocked(ship)
 if ship.computer.visible or ship.dock.visible:
  coach._hint(coach._back(),"Cargo offline",reason if reason!="" else "For deliveries, fit a compression module at Cargo Hold on the lower deck.");return
 if not _inside():return
 if reason!="":
  coach._hint(coach._back() if ship.quick.visible else coach._pause_key(),"Cargo offline",reason,true);return
 if ship.walker.seated:
  if ship.instruments.page!="":coach._close_panel();return
  coach._hint(coach._stand(),"Leave the pilot seat","For deliveries, take the lift to Cargo Hold. Your compression module is in Gear.");return
 if ship.quick.visible:
  coach._hint(coach._accept() if ship.quick.selected=="cargo" else _arrows(),"Select Cargo","This takes you to the hold and installs your compression module.",true);return
 var station:String=ship._station()
 if station in ["cargo-slot","cargo"]:
  coach._hint(ship.prompts.action_symbol(),"Fit compression module","Tap once at the right of the middle shelf. Watch for the teal strips.");return
 var upstairs:bool=ship.walker.position.y>ship.Art.LOWER_Y+.6
 if upstairs and station=="lift":
  coach._hint(ship.prompts.action_symbol(),"Ride down to Cargo Hold","Your compression module is in Gear. Fit it on the right of the middle shelf.");return
 var point:Vector3=ship.studio.lift.global_position if upstairs else ship.studio.service.targets["cargo-slot"]
 # Match the walker's yaw, not the camera offset behind the character.
 var delta:Vector3=point-ship.walker.global_position
 var local:=delta.rotated(Vector3.UP,-ship.walker.yaw)
 var axis:=int(local.z>0) if absf(local.z)>absf(local.x) else 2+int(local.x>0)
 var key:String="LS" if coach.pad else coach._key(0,axis,["W","S","A","D"][axis])
 var turn:String=coach.trip.text(["Ahead","Behind","Left","Right"][axis])
 var path:String=coach.trip.text("%s · %d m")%[turn,ceili(delta.length())]
 var title:="Find the deck lift" if upstairs else "Find Cargo Hold"
 var note:="For deliveries, take the lift to Cargo Hold. Your compression module is in Gear." if upstairs else "Look for the slot on the right of the middle shelf."
 coach._hint(key,coach.trip.text(title)+"  ·  "+path,note)

func _contracts() -> void:
 if not ship.flight.avionics.world.devices.online():
  coach.step=0;_fit_cargo();return
 var pc=ship.computer
 var feed=pc.captain_freight
 var manifest:Dictionary=pc.freight.manifest()
 var cargo:bool=coach.lesson=="cargo" or coach.voyage
 var stage:=int(manifest.get("stage",0))
 var port:int=pc.freight_port()
 if pc.use_shared_freight() and feed.writing:
  _hint(0,"…","Waiting for dispatch","Keep the board open until your manifest updates.");return
 if stage>0:
  lot=manifest.id
  if not cargo:
   if pc.visible or ship.dock.visible:_hint(0,coach._back(),"Contract already booked","Return to the helm, then choose Deliver cargo in Training.")
   else:_hint(0,coach._pause_key(),"Contract already booked","Choose Deliver cargo in Training to finish this shipment.")
   return
  var target:int=manifest.dest if stage==2 else manifest.source
  if target>=0 and target!=port:
   coach.step=2 if stage==2 else 1
   _travel(target);return
 if port<0:
  var a=ship.flight.avionics
  var target:int=a.target
  if target not in ship.flight.Regions.PORT_CONTACT:
   target=0
   for id in ship.flight.Regions.PORT_CONTACT:
    if a.CATALOG[id].sector==a.sector:target=id;break
  coach.step=0;_travel(target);return
 var counter:bool=stage>0 and ship.visit_berth()==ship.flight.berth and ship.beacons.path.freight_stop()!=""
 if not counter and not _inside():return
 if pc.use_shared_freight() and feed.service.get("status")=="active":
  _hint(0,coach._back(),"Vessel pickup in progress","Finish the vessel pickup to free your cargo hold.");return
 var key:="stock" if stage else "jobs"
 var place:="Freight exchange" if stage else "Mission board"
 var why:="Unload here to receive payment." if stage==2 else ("Collect the reserved cargo before launch." if stage else "Look for freight under Logistics.")
 var n:=3 if stage==2 else (1 if stage or not cargo else 0)
 if ship.dock.visible:
  var dock=ship.dock
  if stage and "freight" in dock.keys:
   _hint(n,coach._accept() if dock.keys[dock.cursor]=="freight" else _arrows(),"Unload freight" if stage==2 else "Load freight",why);return
  _hint(0,coach._accept() if dock.keys[dock.cursor]=="services" else _arrows(),"Open port services","Choose "+place+" at this port.");return
 if not pc.visible:
  coach.step=0
  if counter and ship.outside:
   var ready:bool=ship._station() in ["loading_bay","quay_freight","island_depot"]
   var symbol:String=ship.prompts.action_symbol() if ready else ("LS" if coach.pad else coach._key(0,0,"W"))
   _hint(n,symbol,ship.beacons.text("Use the freight counter" if ready else "Find the freight counter"),why)
  elif counter and coach.voyage and not ship.walker.seated:
   coach._visit("dock_lift","Disembark",ship.beacons.text("Use the freight counter on shore or port services at the helm."))
  elif not stage and coach.voyage and not ship.walker.seated and not ship.quick.visible and ship._station() in ["cargo","cargo-slot"]:_cargo_ready()
  elif not ship.walker.seated:coach._visit("pilot","Cockpit","Port services are available from the pilot seat.")
  elif ship.instruments.page!="":coach._close_panel()
  else:_hint(0,coach._stations() if coach.pad else coach._key(1,16,"M"),"Open port services","Choose "+place+" at this port.")
  return
 if pc.page==pc.SERVICES:
  _hint(n,coach._accept() if pc.portal.keys[pc.portal.cursor]==key else _arrows(),"Open "+place,why);return
 if pc.page not in [pc.BOARD,pc.WAREHOUSE,pc.SHARED_FREIGHT]:
  _hint(n,coach._back(),"Return to port services","Choose "+place+" to continue.");return
 if pc.page==pc.BOARD and pc.desk.selected not in [0,3]:
  _hint(n,ship.prompts.glyph("tab_pair"),"Choose Logistics",why);return
 if pc.page==pc.SHARED_FREIGHT and not feed.ready_manifest:
  _hint(n,"…","Check dispatch","Wait for the live freight manifest.");return
 var row:Dictionary=pc.items[pc.index] if pc.index>=0 and pc.index<pc.items.size() else {}
 if row.get("id","") in ["native-freight","freight-pallet"] and pc.use_shared_freight() and not (pc.page==pc.BOARD and row.has("shipment")):
  _hint(n,coach._accept(),"Open freight board",why);return
 var valid:=["deliver"] if stage==2 else (["load"] if stage==1 else ["reserve","load"])
 # Respect the player's choice when several routes are offered.
 var choice:Dictionary={}
 for offer in pc.items:
  if offer.has("station_pickup"):continue
  if offer.get("freight_op",offer.get("operation","")) not in valid and offer.get("id","")!="native-freight":continue
  if stage and offer.get("lot",lot)!=lot:continue
  if row!=offer:
   if choice.is_empty():choice=offer
   continue
  if pc.action.disabled:
   _hint(n,"…","Review freight requirements","Check the terms and the status shown on the board.");return
  _hint(n if cargo else 2,coach._accept(),pc.action.text,why if stage else "Check the route and fee first. This books a real load.");return
 if not choice.is_empty():
  _hint(n,_arrows() if pc.page==pc.BOARD else "↑  ↓","Choose "+str(choice.name),why);return
 if coach.voyage:
  _hint(n,coach._pause_key(),"No short haul here","Journal → Survey without cargo starts a field trip. You can also try another port.");return
 _hint(n,coach._back(),"No suitable freight here","Check another port or return after the next dispatch.")

func _field() -> void:
 var f=ship.flight
 var mine=ship.mine
 var fishing:bool=coach.lesson=="fishing"
 if fishing and ship.fishing.phase!=ship.fishing.Phase.AWAY:
  _fish(ship.fishing);return
 if not fishing and mine.active:
  _hint(2,ship.prompts.button_name(JOY_BUTTON_B) if coach.pad else _use(),"Cut the seam  ·  %d / 3"%(mine.cut+1),"Press as the cursor crosses the ring. Missed it? Wait for the next pass.");return
 var sites:Array=f.fishing_spots.keys() if fishing else mine.SITES.keys()
 var site:=-1
 var day:int=ship.garden.today()
 for berth in sites:
  if not fishing:
   var sample:Dictionary=ship.store.ore.get(mine.ORES[mine.SITES[berth]],{})
   if int(sample.get("last",-1))==day or sample.get("days",[]).any(func(d):return int(d)==day):continue
  if f.mode==f.Mode.BERTH and berth==ship.visit_berth():
   site=berth;break
  var id:int=f.Regions.BERTH_CONTACT[berth]
  if id==f.avionics.target or site<0:site=berth
  var current:int=f.Regions.BERTH_CONTACT[site]
  if current!=f.avionics.target and f.avionics.CATALOG[current].sector!=f.avionics.sector and f.avionics.CATALOG[id].sector==f.avionics.sector:site=berth
 if site<0:
  _hint(0,coach._pause_key(),"No fresh seams","Your samples are saved. Try the refinery or come back tomorrow.");return
 coach.step=0
 if f.mode!=f.Mode.BERTH or ship.visit_berth()!=site:
  _travel(f.Regions.BERTH_CONTACT[site]);return
 if ship.walker.seated:coach._stand_hint();return
 if not ship.outside:
  coach._visit("dock_lift","Disembark","Head down to the surface.");return
 if fishing:_walk_to(f.to_global(f.fishing_spots[site]),"fish","pier",1)
 elif site==f.kiln_berth and f.kiln and ship._station()!="mine":
  var plan=ship.island_trail()
  var here:Vector3=plan.frame.to_local(ship.walker.global_position)
  var upper:bool=here.y>-.45
  if upper and ship._station()=="pit_lift":
   _hint(1,ship.prompts.action_symbol(),"Ride down to the mine","Follow the lower gallery to the magnetite seam.");return
  var path:PackedVector3Array=plan.route(here,plan.stops.cage if upper else plan.stops.seam)
  var ahead:Vector3=here
  for stop in path:
   ahead=stop
   if here.distance_to(stop)>3.:break
  var turn:Vector3=ship.walker.camera.to_local(plan.frame.to_global(ahead))
  var action:="Turn around" if turn.z>0 else ("Walk ahead" if absf(turn.x)<-turn.z*.32 else ("Turn left" if turn.x<0 else "Turn right"))
  _hint(1,"LS" if coach.pad else "WASD","Find the mine lift" if upper else "Find the magnetite seam","%s  ·  %.0f m along the path."%[action,plan.walk_distance(here,path)])
 else:_walk_to(mine.global_position,"mine","ore seam",1)

func _walk_to(point:Vector3,id:String,name:String,n:int) -> void:
 if ship._station()==id:
  _hint(n,ship.prompts.action_symbol(),"Use the "+name,"Start fishing here." if id=="fish" else ("Board your ship." if id=="dock_lift" else "Start cutting the exposed vein."));return
 var local:Vector3=ship.walker.camera.to_local(point)
 var turn:="Turn around" if local.z>0 else ("Walk ahead" if absf(local.x)<-local.z*.22 else ("Turn left" if local.x<0 else "Turn right"))
 if id=="fish" and ship.desktop_input:
  var turn_text:=Shore.t(ship,turn,"pilot" if turn in ["Turn left","Turn right"] else "shore")
  _hint(n,"LS" if coach.pad else coach._key(0,0,"W"),"Find the pier",Shore.t(ship,"%s  ·  %.0f m away. Approach until the use prompt appears.")%[turn_text,ship.walker.global_position.distance_to(point)])
  return
 _hint(n,"LS" if coach.pad else "WASD","Find the "+name,"%s  ·  %.0f m away. Approach until the use prompt appears."%[turn,ship.walker.global_position.distance_to(point)])

func _fish(rod) -> void:
 var reel:String=ship.prompts.glyph("fish_reel")
 match rod.phase:
  rod.Phase.READY,rod.Phase.MISSED:_hint(1,Shore.t(ship,"Hold %s")%reel,"Wind up your cast","Hold longer to cast farther.")
  rod.Phase.WINDUP:_hint(1,Shore.t(ship,"Release %s")%reel,"Cast the line","Release at the distance you want.")
  rod.Phase.CAST,rod.Phase.WAIT:_hint(2,"…","Watch the float","Wait till the float goes under. Strike early and you’ll scare the fish off.")
  rod.Phase.BITE:_hint(2,ship.prompts.glyph("fish_hook"),"Set the hook now","Strike while the float is under water.")
  rod.Phase.FIGHT:
   if rod.fight.tension>.75:_hint(3,Shore.t(ship,"Release %s")%reel,"Ease off","Ease off before the line snaps. Let the fish tire.")
   else:
    var advice:="It’s pulling right. Use %s to angle the rod left." if rod.fight.direction>0 else "It’s pulling left. Use %s to angle the rod right."
    _hint(3,reel,"Reel in short pulls",Shore.t(ship,advice)%ship.prompts.glyph("fish_angle"))
  rod.Phase.LANDED:_hint(4,ship.prompts.glyph("activity_use"),"Keep your catch","Keep the fish or send it to the galley to finish. Release it to try again.")

func _production(fab) -> void:
 var processor:bool=coach.lesson=="refine"
 var collect:bool=coach.lesson=="collect"
 var client=ship.avatar_client
 if collect:
  var machines:Array[bool]=[]
  if not client.inventory.is_empty() and fab.workshop:
   var orders:Dictionary=fab.queue.orders(true)
   for key in orders:
    if client.inventory.has("queue") or fab.seconds_left(orders[key])==0:machines.append(fab.queue.is_refinery(key))
  if fab.visible and machines.is_empty():
   if client.busy:_hint(1,"…","Checking orders","Wait for your workshop to sync.");return
   _hint(1,coach._back(),"No orders ready","Check In progress for the timer. You can do other lessons while waiting.");return
  if not machines.is_empty():processor=fab.processor if fab.visible and fab.processor in machines else machines[0]
 var place:="Refinery" if processor else "Fabricator"
 if not fab.visible:
  coach.step=0
  if not _inside():return
  if ship.walker.seated:coach._stand_hint();return
  coach._visit("refinery" if processor else "workbench",place,"Review your orders here.");return
 if fab.processor!=processor:
  _hint(0,coach._back(),"Switch to "+place,"Return to Stations and select "+place+".");return
 if client.busy:
  _hint(1,"…","Updating inventory","Wait for the workshop to confirm the change.");return
 if client.inventory.is_empty():
  _hint(1,coach._back(),"Connect your account","The workshop needs an online inventory. Reconnect and try again.");return
 if collect:
  if fab.page!=3:_hint(1,ship.prompts.glyph("tab_pair"),"Select Ready","Finished orders stay here until you collect them.")
  else:_hint(2,_use(),"Collect a finished order","Choose a completed job to transfer the item into your inventory.")
  return
 if fab.page>=2:
  _hint(1,ship.prompts.glyph("tab_pair"),"Choose a recipe","Switch to Ore or Plants." if processor else "Switch to Craft or Cartridges.");return
 if not fab.print_quote.is_empty():
  _hint(2,_use(),"Confirm if the cost suits you","This spends the listed materials. Collect the result later under Ready.");return
 if fab.print_button.text.begins_with("Collect"):
  _hint(1,"↑  ↓","Choose another recipe","This item is ready. Collect it before starting another batch.");return
 if fab.print_button.disabled or not fab.print_button.visible:
  if processor:
   var group:="ore" if fab.refining() else "botanical"
   if client.units(group,fab.sample_sku())==0:
    _hint(1,"↑  ↓","Choose a stored sample","Check both tabs. Mine ore or gather a plant if your inventory is empty.");return
  elif fab.page==0 and fab.available_plans.is_empty():
   _hint(1,coach._back(),"Find a blueprint","Visit the ship computer for basic blueprints, then come back.");return
  _hint(1,"↑  ↓","Choose an available recipe","Check for missing ingredients or a running job.");return
 _hint(1,_use(),"Review "+fab.print_button.text,"Check the cost and time before you confirm. This uses your inventory.")
