# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/avatar_client.gd"
# The SDK host owns price validation, consent, receipt recovery and grants.
# Never predict a balance change or create a garment on the client.
signal cooperative_changed(capacity:Array)
var cooperative_request:=""
var cooperative_after:=0
func read_cooperative(force:=false):
 if not active or profile_id=="" or not cooperative_request.is_empty() or (not force and Time.get_ticks_msec()<cooperative_after):return
 cooperative_after=Time.get_ticks_msec()+240000
 _request("bazaar.clan",{"action":"status"})
 cooperative_request=str(serial)
 pending[cooperative_request].merge({"pilot":profile_id,"deadline":Time.get_ticks_msec()+18000},true)

signal tailor_changed
signal shop_receipt(id:String,problem:String)
var tailor_available:=false
var tailor_checkout:=false
var tailor_page:Dictionary={}
var tailor_request:=""
var tailor_status:=""
var receipt_pending:=false

func ask_tailor(args:Dictionary={}) -> void:
 if not tailor_request.is_empty():return
 if not active or profile_id.is_empty() or not tailor_available:
  tailor_page.clear();tailor_status="Connect your OctoFox account to shop";tailor_changed.emit();return
 var purchase:=not args.is_empty()
 if purchase and not tailor_checkout:return
 if not purchase:tailor_page={}
 _request("bazaar.checkout" if purchase else "bazaar.store",args)
 tailor_request=str(serial)
 pending[tailor_request].merge({"pilot":profile_id,"deadline":Time.get_ticks_msec()+(120000 if purchase else 20000)},true)
 tailor_status="Checking order…" if purchase else "Loading stock…"
 tailor_changed.emit()

func tailor_reply(key:String,packet:Dictionary) -> void:
 var order:Dictionary=pending[key];pending.erase(key)
 if key!=tailor_request:return
 tailor_request=""
 var value:Dictionary=packet.get("result",{})
 var problem:String=packet.get("error",{}).get("code","")
 if order.pilot!=profile_id or (inventory.has("player_id") and value.get("player_id",inventory.player_id)!=inventory.player_id):
  tailor_page={};tailor_status="Profile changed · Reopen the shop"
 elif order.method=="bazaar.store":
  tailor_page=value.duplicate() if problem.is_empty() else {}
  if receipt_pending:tailor_page.checkout_pending=true
  tailor_status="Stock could not load. Select Refresh." if problem in TEMPORARY else problem.replace("_"," ").capitalize()
 elif problem in ["review_cancelled","checkout_busy"]:
  tailor_status="Purchase cancelled" if problem=="review_cancelled" else "Another checkout is open"
 else:
  receipt_pending=problem in ["checkout_pending","connection_timeout"]
  if problem.is_empty():
   refresh_looks();refresh_workshop()
  ask_tailor()
  tailor_status="Delivered to your wardrobe" if problem.is_empty() else problem.replace("_"," ").capitalize()
  # Keep the outcome visible after the new stock arrives.
  if not tailor_request.is_empty():pending[tailor_request].outcome=tailor_status
 if order.method=="bazaar.checkout":
  shop_receipt.emit(key,problem if problem!="" else "" if value.get("confirmed")==true else "checkout_pending")
 if problem.is_empty() and order.has("outcome"):tailor_status=order.outcome
 tailor_changed.emit()

signal fish_transferred(owner:String,id:String,problem:String)
signal trophy_reply(ticket:int,advance:bool,result:Dictionary,error:String)
signal trophies_disconnected
var trophies_supported:=false

func read_trophies(args:Dictionary,ticket:int,advance:bool) -> void:
 _request("trophies.collection",args)
 pending[str(serial)].ticket=ticket;pending[str(serial)].advance=advance
 pending[str(serial)].deadline=Time.get_ticks_msec()+22000

signal photo_finished(saved:bool)
var photos_supported:=false
var photo_request:=""

func store_photo(owner:String,jpeg:PackedByteArray) -> bool:
 if not active or not photos_supported or owner.is_empty() or profile_id!=owner or not photo_request.is_empty():return false
 _request("ship.photo",{"profile":owner,"capture":Crypto.new().generate_random_bytes(16).hex_encode(),"jpeg":Marshalls.raw_to_base64(jpeg)})
 photo_request=str(serial)
 pending[photo_request].deadline=Time.get_ticks_msec()+12000
 return await photo_finished

func finish_photo(saved:bool) -> void:
 if photo_request.is_empty():return
 pending.erase(photo_request);photo_request=""
 photo_finished.emit(saved)

signal fish_stock_changed
var fish_busy:=false
var fish_player:=""
var fish_owner_check:=false
var fish_ready:=false
var fish_supported:=false
var fish_tank:Array=[]
var fish_bag:Array=[]
var fish_next:=""
var fish_epoch:=0
var fish_error:=""
var fish_move_note:=""

signal sample_finished(batch:Array,item:String,issue:String)
signal specimens_received(data:Dictionary)
var shelf_probe:Callable
var shelf_supported:=false
var inventory_profile:=""
var apply_meal:Callable
signal galley_served(player:String,operation:String)
signal production_confirmed(pilot:String,kind:String,request_id:int)
signal workshop_changed
signal boarding_verified(owner:String)
signal dispatch_reply(id:String,method:String,data:Dictionary,issue:String)
var dispatch_enabled:=false
var dispatch_player:=""
var world_capable:=false
var dispatch_capable:=false
var service_capable:=false
var radio_capable:=false
var flight_capable:=false
var voyage_capable:=false
const DISPATCH_METHODS:=["workshop.voyage","workshop.corridor","workshop.manifest","workshop.berth","workshop.freight","workshop.flight","workshop.hail","workshop.service","workshop.exchange","workshop.spend"]

func send_dispatch(method:String,args:Dictionary) -> String:
 # Keep GET manifest argument-free after owner verification. Voyage
 # supplies its own versioned POST body, including on a read.
 if method not in ["manifest","voyage"] and ("workshop."+method) in DISPATCH_METHODS:
  args=args.duplicate()
  args["epoch"]=preload("nearshore/channel.gd").EPOCH
 _request("workshop."+method,args)
 return str(serial)

var boarding_required := false
# Cover the same interval as the arrival screen. During driver compilation
# a frame may stall between queuing avatar.subscribe and flushing it.
var boarding_timeout_ms := 30000
var boarding_authorized := false
var avatar_local := false
var supported := false
signal looks_changed
signal parts_received(ticket:int,items:Array,error:String)
var parts_paged:=false
var parts_ticket:=-1
var looks_supported:=false
var looks_loading:=false
var wearing:=false
var saved_looks:Array=[]
var pending_looks:Array=[]
var look_notice:=""
var supplies_supported:=false
var timed_prints := false
var stock_received_ms := 0
var busy := false
var stock: Dictionary = {}
var inventory: Dictionary = {}
var garments: Array = []
var next_page := ""
var replace_garments := false
var notice := ""
var last_action := ""
var expired:Dictionary={}
var retry_on_open:=false

func receipt_path(player:String) -> String:
 return "user://workshop-pending-"+player.sha256_text()+".bin"

func pending_order(player:String) -> Dictionary:
 var file:=FileAccess.open(receipt_path(player),FileAccess.READ)
 if not file:return {}
 var order=file.get_var(false)
 if order is Dictionary and order.get("args",{}).get("player_id")==player:return order
 return {}

func remember_order(order:Dictionary) -> bool:
 var path:=receipt_path(str(order.args.player_id))
 var file:=FileAccess.open(path+".tmp",FileAccess.WRITE)
 if not file:return false
 file.store_var(order,false)
 file.flush()
 var ok:=file.get_error()==OK
 file.close()
 return ok and DirAccess.rename_absolute(path+".tmp",path)==OK

func send_order(order:Dictionary) -> void:
 if order.feedback=="eat" and order.get("pilot","")!=profile_id:
  busy=false;notice="Open the original pilot’s ship to finish this meal.";workshop_changed.emit();return
 busy=true;last_action=order.feedback
 _request("workshop."+order.action,order.args.duplicate(true))
 pending[str(serial)].order=order
 workshop_changed.emit()

func _request(method: String, params: Dictionary={}) -> void:
 if method=="hello":
  var key:=OS.get_environment("OCTOFOX_SHIP_LAUNCH")
  if not key.is_empty():params["ship_key"]=key
 var start:=outgoing.size()
 super._request(method,params)
 # Only retry snapshot reads with an explicit transient failure. Never queue a
 # charge, delivery, flight sample or other mutation for automatic replay.
 if method in ["workshop.get","workshop.garments","bazaar.store","workshop.manifest"] or (method=="workshop.corridor" and params.get("action")=="read"):
  pending[str(serial)].retry_read={"bytes":outgoing.slice(start),"profile":profile_id,"attempt":0,"due":0}
 if boarding_required and method in ["hello","avatar.subscribe"]:
  pending[str(serial)].deadline=Time.get_ticks_msec()+boarding_timeout_ms
 if method in ["workshop.print","workshop.collect"]:
  var kind:="collect" if method=="workshop.collect" else ("refine" if params.has("ore") or params.has("plant") else "print")
  pending[str(serial)].production={"pilot":profile_id,"player":inventory.get("player_id",""),"kind":kind}
 if method.begins_with("workshop."):pending[str(serial)].deadline=Time.get_ticks_msec()+25000

func retry_avatar(owner:String) -> bool:
 # Read only the current local model. Never restart the host connection,
 # issue a second hello or replay a workshop transaction here.
 if not active or not boarding_authorized or not avatar_local or owner.is_empty() or owner!=profile_id or awaiting_avatar():
  return false
 _request("avatar.subscribe")
 return true

func awaiting_avatar() -> bool:
 for request in pending.values():
  if request.method=="avatar.subscribe":return true
 return false

func disconnect_host() -> void:
 cooperative_request="";cooperative_after=0;cooperative_changed.emit([])
 receipt_pending=false;tailor_available=false;tailor_checkout=false;tailor_page={};tailor_request="";tailor_status="Shop offline"
 tailor_changed.emit()
 voyage_capable=false;dispatch_enabled=false;dispatch_player="";dispatch_capable=false;flight_capable=false;radio_capable=false;service_capable=false
 world_capable=false
 boarding_authorized=false
 avatar_local=false
 photos_supported=false;finish_photo(false)
 trophies_supported=false;trophies_disconnected.emit()
 fish_supported=false;reset_fish()
 fish_stock_changed.emit()
 super.disconnect_host()
 parts_ticket=-1;parts_paged=false
 looks_supported=false;looks_loading=false;wearing=false;saved_looks.clear();pending_looks.clear();look_notice=""
 looks_changed.emit()
 shelf_supported=false;inventory_profile=""
 expired.clear();supplies_supported=false;supported=false;timed_prints=false;busy=false;inventory.clear();stock.clear();garments.clear();next_page="";notice=""
 workshop_changed.emit()

func send_fish(fish:Dictionary,owner:String) -> void:
 if fish_busy:return
 fish_busy=true
 var args:={"id":fish.id,"species":fish.species,"site":int(fish.site)}
 if fish_owner_check:args.expected_player_id=fish_player
 _request("workshop.fish",args)
 pending[str(serial)].merge({"owner":owner,"fish":fish.id,"epoch":fish_epoch})
 fish_stock_changed.emit()

func reset_fish() -> void:
 fish_epoch+=1;fish_player="";fish_busy=false;fish_ready=false;fish_tank=[];fish_bag=[];fish_next="";fish_error="";fish_move_note=""

func read_fish(more:=false, attempts:=0) -> void:
 if fish_busy or not fish_supported or (more and fish_next==""):return
 fish_busy=true;fish_error=""
 _request("workshop.fishstock",{"after":fish_next} if more else {})
 pending[str(serial)].merge({"append_page":more,"epoch":fish_epoch,"attempts":attempts})
 fish_stock_changed.emit()

func display_fish(id:String,display:bool) -> void:
 if fish_busy or not fish_ready or not fish_supported:return
 fish_move_note=""
 fish_busy=true;_request("workshop.fishdisplay",{"id":id,"display":display})
 pending[str(serial)].epoch=fish_epoch
 fish_stock_changed.emit()

func refresh_looks() -> void:
 if not looks_supported or looks_loading or wearing:return
 looks_loading=true;pending_looks=[]
 _request("ship.looks",{"profile":profile_id,"offset":0})

func get_parts(row:Dictionary,field:String,ticket:int) -> void:
 parts_ticket=ticket
 request_parts({"profile":profile_id,"recipe":row.recipe,"field":field},ticket,[])

func request_parts(args:Dictionary,ticket:int,items:Array) -> void:
 if parts_paged:args["offset"]=items.size()
 _request("ship.parts",args)
 pending[str(serial)].merge({"ticket":ticket,"args":args,"items":items})

func wear_look(row:Dictionary,field:String="",item:String="") -> void:
 if not looks_supported or wearing or looks_loading or (row.get("worn",false) and field.is_empty()):return
 wearing=true;look_notice="Changing outfit…"
 var args={"profile":profile_id,"id":row.id,"recipe":row.recipe}
 if not field.is_empty():args.merge({"field":field,"item":item})
 _request("ship.wear",args)
 looks_changed.emit()

func supports_sample(sku:String) -> bool:
 if sku=="reedhare":return inventory.get("hunting",false)==true
 return inventory.has("refining_hours" if sku in preload("res://scripts/ore_outcrop.gd").ORES else "extraction_hours")

func store_sample(sku:String,day:int,owner:String) -> void:
 var mineral:=sku in preload("res://scripts/ore_outcrop.gd").ORES
 if busy or owner=="" or not supports_sample(sku):return
 busy=true;notice="";last_action="store_sample"
 var batch={"day":day,"player_id":inventory.player_id}
 batch["hunt" if sku=="reedhare" else ("ore" if mineral else "plant")]=sku
 _request("workshop.collect",batch)
 pending[str(serial)].sample=[owner,sku,day,inventory.player_id]
 workshop_changed.emit()

func request_stock() -> void:
 var item:String=shelf_probe.call() if shelf_supported and shelf_probe.is_valid() else ""
 _request("workshop.get",{"specimen":item} if item!="" else {})
 pending[str(serial)].pilot=profile_id

func refresh_workshop() -> void:
 if not supported or busy:return
 busy=true;request_stock()
 workshop_changed.emit()

func more_garments() -> void:
 if not busy and not next_page.is_empty():
  busy=true;_request("workshop.garments",{"after":next_page});workshop_changed.emit()

func units(kind:String,sku:String) -> int:
 return stock.get(kind+"/"+sku,0)

func commit(action:String, args:Dictionary, feedback:String="") -> void:
 if busy or not supported or not inventory.has("revision"):return
 var player:=str(inventory.get("player_id",""))
 if not player.is_empty():
  var previous:=pending_order(player)
  if not previous.is_empty():
   notice="Checking the previous order…";send_order(previous);return
 var bytes:=Crypto.new().generate_random_bytes(16)
 bytes[6]=(bytes[6]&15)|64;bytes[8]=(bytes[8]&63)|128
 var hex:=bytes.hex_encode()
 args["operation_id"]="%s-%s-%s-%s-%s"%[hex.substr(0,8),hex.substr(8,4),hex.substr(12,4),hex.substr(16,4),hex.substr(20)]
 args["revision"]=inventory.revision
 if feedback in ["print_set","collect_all","load_dye","apply_dye","galley_provisions","galley_serve","eat"]:
  var order={"action":action,"feedback":feedback,"args":args.duplicate(true)}
  if feedback=="eat":order.pilot=profile_id
  if not remember_order(order):
   notice="Could not save the order. Try again.";workshop_changed.emit();return
  notice="";send_order(order);return
 last_action=feedback if feedback!="" else action;busy=true;notice=""
 _request("workshop."+action,args);workshop_changed.emit()

const TEMPORARY:=["service_busy","backend_unavailable","dispatch_unavailable","connection_timeout"]
const READ_DELAY:=[350,1200]
func _retry_read(id:String,entry:Dictionary,now:int)->void:
 var retry:Dictionary=entry.retry_read
 if retry.due==0 or now<retry.due or now>=entry.deadline:return
 retry.due=0
 if not active or retry.profile!=profile_id:
  _packet({"id":id,"error":{"code":"identity_changed"}})
  return
 outgoing.append_array(retry.bytes)

func _process(delta:float) -> void:
 var now:=Time.get_ticks_msec()
 for id in pending.keys():
  var entry:Dictionary=pending[id]
  if entry.has("retry_read") and entry.retry_read.due>0 and now<entry.deadline:
   _retry_read(id,entry,now)
   continue
  if id==cooperative_request and Time.get_ticks_msec()>int(entry.deadline):
   pending.erase(id);cooperative_request="";cooperative_changed.emit([])
  elif id==tailor_request and Time.get_ticks_msec()>int(entry.deadline):
   expired[id]=true
   if expired.size()>32:expired.erase(expired.keys()[0])
   tailor_reply(id,{"error":{"code":"connection_timeout"}})
  elif entry.method in DISPATCH_METHODS and Time.get_ticks_msec()>int(entry.deadline):
   pending.erase(id);expired[id]=true
   if expired.size()>32:expired.erase(expired.keys()[0])
   dispatch_reply.emit(str(id),str(entry.method).get_slice(".",1),{},"dispatch_timeout")
  elif id==photo_request and Time.get_ticks_msec()>int(entry.deadline):
   expired[id]=true
   if expired.size()>32:expired.erase(expired.keys()[0])
   finish_photo(false)
  elif entry.method=="trophies.collection" and Time.get_ticks_msec()>int(entry.deadline):
   pending.erase(id);expired[id]=true
   if expired.size()>32:expired.erase(expired.keys()[0])
   trophy_reply.emit(entry.ticket,entry.advance,{},"timeout")
  elif str(entry.method).begins_with("workshop.") and Time.get_ticks_msec()>int(entry.deadline):
   if entry.method in ["workshop.fish","workshop.fishstock","workshop.fishdisplay"]:
    pending.erase(id);expired[id]=true
    if expired.size()>32:expired.erase(expired.keys()[0])
    if entry.epoch!=fish_epoch:continue
    fish_busy=false
    if entry.method=="workshop.fish":
     fish_transferred.emit(entry.owner,entry.fish,"Transfer not confirmed. Retry to check this catch.")
    elif entry.method=="workshop.fishdisplay":
     fish_ready=false;read_fish()
    else:
     fish_ready=false;fish_error="Inventory connection timed out";fish_stock_changed.emit()
    continue
   pending.erase(id);expired[id]=true;busy=false;inventory.clear();stock.clear();garments.clear();next_page=""
   if expired.size()>32:expired.erase(expired.keys()[0])
   if entry.has("sample"):sample_finished.emit(entry.sample,"","timeout")
   notice="Connection timed out. Reopen the station to check your inventory."
   workshop_changed.emit()
 super._process(delta)

func _packet(packet:Dictionary) -> void:
 if expired.erase(str(packet.get("id",""))):return
 var method:String=pending.get(str(packet.get("id","")),{}).get("method","")
 var read:Dictionary=pending.get(str(packet.get("id","")),{}).get("retry_read",{})
 if not read.is_empty() and read.profile==profile_id and packet.get("error",{}).get("code","") in TEMPORARY and read.attempt<READ_DELAY.size():
  read.due=Time.get_ticks_msec()+READ_DELAY[read.attempt]
  read.attempt+=1
  return
 if method=="bazaar.clan":
  var request=pending[str(packet.id)];pending.erase(str(packet.id))
  if cooperative_request!=str(packet.id):return
  cooperative_request=""
  var reply=packet.get("result",{})
  var capacity:=[]
  if request.pilot==profile_id and reply.get("player_id","")!="" and reply.player_id==inventory.get("player_id","") and reply.get("clan") is Dictionary:
   var industry=reply.clan.get("industry",{})
   if industry is Dictionary and int(industry.get("per_unit",0))>0:
    for k in ["shop","lab"]:capacity.append(clampi(int(industry.get(k,0))/int(industry.per_unit),0,2))
  cooperative_changed.emit(capacity)
  return
 if method in ["bazaar.store","bazaar.checkout"]:
  tailor_reply(str(packet.id),packet);return
 if method in DISPATCH_METHODS:
  # A duplicate financial receipt belongs to this completed request, not
  # to the base avatar protocol (which disconnects on unknown replies).
  if method in ["workshop.corridor","workshop.spend","workshop.exchange","workshop.voyage"]:
   expired[str(packet.id)]=true
   if expired.size()>32:expired.erase(expired.keys()[0])
  pending.erase(str(packet.id))
  var valid:bool=packet.has("result")!=packet.has("error") and (packet.get("result",{}) is Dictionary) and (packet.get("error",{}) is Dictionary)
  if valid and packet.has("error"):valid=packet.error.get("code") is String and not packet.error.code.is_empty()
  if valid:dispatch_reply.emit(str(packet.id),method.get_slice(".",1),packet.get("result",{}),packet.get("error",{}).get("code",""))
  else:dispatch_reply.emit(str(packet.id),method.get_slice(".",1),{},"invalid_workshop_reply")
  return
 if method=="ship.photo":
  finish_photo(packet.get("result",{}).get("saved",false)==true);return
 if method=="trophies.collection":
  var entry:Dictionary=pending[str(packet.id)];pending.erase(str(packet.id))
  trophy_reply.emit(entry.ticket,entry.advance,packet.get("result",{}),packet.get("error",{}).get("code",""))
  return
 if method in ["workshop.fishstock","workshop.fishdisplay"]:
  var entry:Dictionary=pending[str(packet.id)]
  pending.erase(str(packet.id))
  if entry.epoch!=fish_epoch:return
  fish_busy=false
  fish_error=str(packet.get("error",{}).get("code","")).replace("_"," ").capitalize()
  if method=="workshop.fishdisplay":
   # The write may have committed even when its reply was lost. Read before offering another move.
   fish_move_note={"Aquarium Full":"Tank full. Move a fish back to the livewell or inventory.","Fish Unavailable":"This fish is no longer in your inventory."}.get(fish_error,"")
   fish_ready=false;read_fish();return
  if fish_error=="Service Busy" and entry.attempts<3:
   fish_busy=true;fish_error=""
   await get_tree().create_timer(0.35*(entry.attempts+1)).timeout
   if entry.epoch==fish_epoch:
    fish_busy=false;read_fish(entry.append_page,entry.attempts+1)
   return
  if fish_error!="":
   fish_ready=false
   if fish_error in ["Sign In Required","Profile Changed","Identity Changed"]:
    fish_tank=[];fish_bag=[];fish_next=""
  else:
   var stock:Dictionary=packet.result
   fish_player=str(stock.get("player_id",""));fish_ready=true;fish_tank=stock.tank
   var seen:Dictionary={}
   for item in fish_tank:
    item.merge({"place":"tank","account":true});seen[item.id]=true
   var previous:Array=fish_bag if entry.append_page else []
   fish_bag=[]
   for item in previous+stock.items:
    if seen.has(item.id):continue
    item.merge({"place":"inventory","account":true});seen[item.id]=true;fish_bag.append(item)
   fish_next=str(stock.next) if stock.next else ""
  fish_stock_changed.emit();return
 if method=="workshop.fish":
  var entry:Dictionary=pending[str(packet.id)]
  pending.erase(str(packet.id))
  if entry.epoch!=fish_epoch:return
  fish_busy=false
  var issue:String=str(packet.get("error",{}).get("code","")).replace("_"," ").capitalize()
  if issue=="" and str(packet.get("result",{}).get("item_id",""))!=entry.fish:issue="Transfer not confirmed"
  fish_transferred.emit(entry.owner,entry.fish,issue)
  return
 if method=="hello":
  var context:Dictionary=packet.get("result",{}).get("context",{})
  var account:Dictionary=context.get("account",{})
  avatar_local=packet.get("result",{}).get("capabilities",{}).get("avatar.local")==1
  service_capable=packet.get("result",{}).get("capabilities",{}).get("ship.service")==1
  radio_capable=packet.get("result",{}).get("capabilities",{}).get("ship.radio")==1
  flight_capable=packet.get("result",{}).get("capabilities",{}).get("ship.flight")==1
  voyage_capable=packet.get("result",{}).get("capabilities",{}).get("ship.voyage")==2
  dispatch_capable=packet.get("result",{}).get("capabilities",{}).get("ship.dispatch")==1
  world_capable=packet.get("result",{}).get("capabilities",{}).get("world.visit")==1
  dispatch_player=str(account.get("player_id",""));dispatch_enabled=false
  boarding_authorized=packet.get("result",{}).get("capabilities",{}).get("ship.workshop")==1 and account.get("state")=="signed_in" and not str(account.get("player_id","")).is_empty()
  # A standalone offline grant opens only the existing pilot's local save.
  # Keep the dispatch owner empty and all online workshop flags disabled.
  if boarding_required and account.get("state")=="offline":
   var caps:Dictionary=packet.get("result",{}).get("capabilities",{})
   boarding_authorized=caps.get("ship.local")==1 and caps.get("avatar.local")==1 and dispatch_player.is_empty() and not str(context.get("profile","")).is_empty() and not caps.has("ship.workshop") and not dispatch_capable and not world_capable
  if boarding_required and not boarding_authorized:
   _fail("Sign in through OctoFox OS to board your ship")
   return
  shelf_supported=packet.get("result",{}).get("capabilities",{}).get("ship.specimen.shelf")==1
  photos_supported=packet.get("result",{}).get("capabilities",{}).get("ship.photo")==1
  trophies_supported=packet.get("result",{}).get("capabilities",{}).get("trophies.collection")==1
  tailor_available=packet.get("result",{}).get("capabilities",{}).get("bazaar.read")==1
  tailor_checkout=packet.get("result",{}).get("capabilities",{}).get("bazaar.checkout")==1
  fish_owner_check=packet.get("result",{}).get("capabilities",{}).get("ship.fishing.owner")==1
  fish_supported=packet.get("result",{}).get("capabilities",{}).get("ship.fishing")==1
  parts_paged=packet.get("result",{}).get("capabilities",{}).get("ship.parts.paged")==1
  looks_supported=packet.get("result",{}).get("capabilities",{}).get("ship.looks")==1
  supplies_supported=packet.get("result",{}).get("capabilities",{}).get("ship.supplies")==1
  timed_prints=packet.get("result",{}).get("capabilities",{}).get("ship.timed_prints")==1
  supported=packet.get("result",{}).get("capabilities",{}).get("ship.workshop")==1
 if method=="ship.parts":
  var page:Dictionary=pending[str(packet.id)]
  pending.erase(str(packet.id))
  if page.ticket!=parts_ticket:return
  var result:Dictionary=packet.get("result",{})
  var error:String=packet.get("error",{}).get("code","")
  var rows:Array=result.get("items",[])
  page.items.append_array(rows)
  if parts_paged and error.is_empty() and not rows.is_empty() and int(result.get("next",-1))==page.items.size():
   request_parts(page.args,page.ticket,page.items)
  else:parts_received.emit(page.ticket,page.items if error.is_empty() else [],error)
  return
 if method in ["ship.wear","ship.looks"]:
  pending.erase(str(packet.id))
  if packet.has("error"):
   look_notice=str(packet.error.get("code","Wardrobe unavailable")).replace("_"," ").capitalize()
   wearing=false;looks_loading=false;pending_looks.clear()
   if method=="ship.looks":saved_looks.clear()
   else:refresh_looks()
  elif method=="ship.wear":
   wearing=false;look_notice="Outfit equipped";refresh_looks()
  else:
   var page:Dictionary=packet.result
   pending_looks.append_array(page.items)
   if int(page.next)>0:
    _request("ship.looks",{"profile":profile_id,"offset":page.next});return
   saved_looks=pending_looks;pending_looks=[];looks_loading=false
  looks_changed.emit();return
 if not method.begins_with("workshop."):
  if method=="hello" and boarding_authorized and packet.result.capabilities.get("avatar.local")!=1:
   # A verified pilot can board while the host has no avatar renderer.
   profile_id=str(packet.result.context.get("profile",""))
   pending.erase(str(packet.id))
  else:
   super._packet(packet)
  if method=="hello" and boarding_authorized and not profile_id.is_empty():boarding_verified.emit(profile_id)
  return
 var order:Dictionary=pending[str(packet.id)].get("order",{})
 if not order.is_empty():
  var problem:String=packet.get("error",{}).get("code","")
  var reply:Dictionary=packet.get("result",{})
  var key:="job_id" if order.action=="print" else "item_id"
  var confirmed:bool=reply.get("player_id")==order.args.player_id and not str(reply.get(key,"")).is_empty()
  if confirmed and order.action=="paint":confirmed=reply.get("item_id")==order.args.item
  if confirmed and order.feedback=="eat":
   confirmed=reply.get("item_id")==order.args.item and apply_meal.is_valid() and apply_meal.call(order,reply)
   if not confirmed:packet={"id":packet.id,"error":{"code":"meal_pending_reopen_rations"}}
  if confirmed and order.feedback=="galley_serve":galley_served.emit(order.args.player_id,order.args.operation_id)
  if confirmed or (problem=="identity_changed" and order.feedback!="eat") or problem in ["portion_unavailable","ingredients_required","inventory_changed","recipe_changed","blueprint_required","insufficient_cartridges","review_print_duration","no_ready_orders","pigment_required","cartridge_already_loaded","load_pigment_cartridge","garment_unavailable","unknown_color_channel","operation_payload_conflict"]:
   DirAccess.remove_absolute(receipt_path(str(order.args.player_id)))
  elif not packet.has("error"):
   packet={"id":packet.id,"error":{"code":"order_not_confirmed"}}
 var pilot:String=pending[str(packet.id)].get("pilot",profile_id)
 var production:Dictionary=pending[str(packet.id)].get("production",{})
 var sample:Array=pending[str(packet.id)].get("sample",[])
 pending.erase(str(packet.id))
 var data:Dictionary=packet.get("result",{})
 if method=="workshop.buy":
  var verified:bool=not packet.has("error") and data.get("player_id")==inventory.get("player_id") and data.get("item_id","")!=""
  shop_receipt.emit(str(packet.id),"" if verified else str(packet.get("error",{}).get("code","checkout_pending")))
 if method=="workshop.get" and pilot!=profile_id:
  busy=false;refresh_workshop();return
 if not sample.is_empty():
  var item:String=data.get("item_id","")
  if item.length()!=36 or data.get("player_id")!=sample[3]:
   if not packet.has("error"):packet={"id":packet.id,"error":{"code":"sample_not_confirmed"}}
  sample_finished.emit(sample,item if not packet.has("error") else "",packet.get("error",{}).get("code",""))
 if packet.has("error"):
  notice=str(packet.error.get("code","Service unavailable")).replace("_"," ").capitalize()
  if packet.error.get("code","") in TEMPORARY:
   notice="Inventory could not load. Reopen this counter." if method in ["workshop.get","workshop.garments"] else "No receipt yet. Check inventory before trying again."
  busy=false
  if method not in ["workshop.get","workshop.garments"]:refresh_workshop()
  elif method=="workshop.get":
   inventory.clear();stock.clear();garments.clear();next_page=""
  workshop_changed.emit()
  return
 if not production.is_empty() and production.pilot==profile_id and production.player!="" and production.player==inventory.get("player_id") and data.get("player_id",production.player)==production.player:
  var receipt=data.get("item_id" if production.kind=="collect" else "job_id")
  if receipt is String and not receipt.is_empty():production_confirmed.emit(profile_id,production.kind,int(packet.id))
 if method=="workshop.get":
  dispatch_enabled=dispatch_capable and data.get("shared_dispatch",false)==true and data.get("player_id","")==dispatch_player
  inventory_profile=pilot
  if data.has("specimens"):specimens_received.emit(data)
  stock_received_ms=Time.get_ticks_msec();inventory=data;stock.clear()
  for entry in data.get("stock",[]):stock[entry.kind+"/"+entry.sku]=int(entry.units)
  if retry_on_open:
   retry_on_open=false
   order=pending_order(str(data.get("player_id","")))
   if not order.is_empty():
    notice="Checking the previous order…";send_order(order);return
  replace_garments=true
  _request("workshop.garments")
 elif method=="workshop.garments":
  if replace_garments:garments.clear();replace_garments=false
  garments.append_array(data.get("items",[]))
  next_page=str(data.next) if data.get("next") else ""
  busy=false
 else:
  notice={"galley_provisions":"Provisions added","galley_serve":"Dish added to inventory","eat":"Portion eaten · suit restored","load_dye":"Cartridge inserted","apply_dye":"Finish saved","print_set":"Set started · 4 parts printing","collect_all":"Ready items added to inventory","buy":"Order added to inventory","install":"Module installed","print_case":"Cartridge print started","refine":"Ore refining started","collect_material":"Material cartridge added to inventory","store_sample":"Field sample added to inventory","extract":"Pigment extraction started","collect_pigment":"Cartridge added to inventory","print":"Print started","collect":"Part added to inventory","paint":"Finish saved","activate":"Colour added to your palette"}.get(last_action,"Saved")
  request_stock()
 workshop_changed.emit()
