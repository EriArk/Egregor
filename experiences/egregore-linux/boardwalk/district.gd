# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/square.gd"
## The flight world owns the coast, landing, camera, lighting and player.
## Only the architecture and activities belong to the public square.
const People=preload("merchants.gd")
const Counter=preload("counter.gd")
const Greeting=preload("greeting.gd")
const Punch=preload("res://scripts/bazaar_stamp/encounter.gd")
var proof:Dictionary={}
var rook_tool:Node3D
var tea_tool:Node3D
var window_case:Node3D
const PLAZA:=Vector3(30,0,-48)
const REACH:=2.12
var counters:Dictionary={}
var people:Node3D
var desk
var ship
var on_foot:=false
var selected:Dictionary={}
var speaking:Dictionary={}
var riding_wheel:=false
var seat_anchor:=Node3D.new()
var before_seat:Vector3
var modal:bool:
 get:return desk!=null and desk.modal

var avenues:Dictionary={}
var canopies:Array[ShaderMaterial]=[]

# Use the island tree renderer in the public harbour. Keep the plaza's
# transform, space reserved for the trunk and the cherry blossom emitters.
func tree(at:Vector3,size:=2.6,leaf_dye:="639873") -> void:
 at.y=landscape.surface_height(at)+.05*size*2.4
 if leaf_dye in ["e2aaa0","d3a2a2"]:life.scatter_petals(at)
 var root:=Node3D.new()
 add_child(root)
 root.position=at
 root.scale=Vector3(1.07,.96,1.07)*size*2.4
 root.rotation.y=fposmod(at.x*.72+at.z*.36,TAU)
 collider(root,Vector3(0,.7,0),Vector3(.3,1.4,.3))
 if not avenues.has(leaf_dye):avenues[leaf_dye]=[]
 avenues[leaf_dye].append(root.transform)

func plant_avenues() -> void:
 var trees:=[]
 for i in 3:trees.append(preload("res://scripts/orchard_tree.gd").new().grow(i))
 for dye:String in avenues:
  var paint:ShaderMaterial=trees[0].surface_get_material(0).duplicate()
  paint.set_shader_parameter("canopy",Color(dye))
  canopies.append(paint)
  var models:=[]
  for source:Mesh in trees:
   var mesh:Mesh=source.duplicate()
   mesh.surface_set_material(0,paint)
   models.append(mesh)
  preload("res://scripts/scenery_lod.gd").grove(self,models,avenues[dye],[59.,125.,460.],40.)
 avenues.clear()

func _ready() -> void:
 # The Crates prop batcher runs once, at local origin, before sector placement.
 lantern_halo.size=Vector2(1.44,1.52)
 var glow:=ShaderMaterial.new()
 glow.shader=preload("res://market/plaza/shaders/lantern_halo.gdshader")
 lantern_halo.material=glow
 lantern_mesh.radius=.22;lantern_mesh.height=.60;lantern_mesh.radial_segments=12;lantern_mesh.rings=6
 paving=ShaderMaterial.new();paving.shader=preload("res://market/plaza/shaders/festival_paving.gdshader")
 add_child(dressing);dressing.setup(self)
 add_child(landscape)
 park_market();dressing.park()
 # Approach the town along the west wall of the rental office. The
 # former centre line at x=38 ran straight through that building.
 const WEST := TOWN.x-13.
 path(Vector3((WEST+10.)*.5,0,0),Vector3(WEST-10.,0,6))
 path(Vector3(WEST-2.5,0,-13.),Vector3(5.,0,20.))
 signpost(Vector3(WEST-5.7,0,-3.5),0,"CURIOS    ·    TEA   ↑")
 path(Vector3(-25,0,0),Vector3(30,0,6));path(Vector3(-39,0,-11),Vector3(6,0,25))
 town_square()
 # Connect pad A to the north/south festival avenue, with a fork for the pier.
 path(Vector3(-11,0,43),Vector3(28,0,5))
 path(Vector3(0,0,40),Vector3(6,0,40))
 path(GARDEN,Vector3(20,0,20))
 for side in [-1,1]:
  seat(GARDEN+Vector3(side*6,0,0),side*PI/2,true)
  for z in [-7,7]:flowerbed(GARDEN+Vector3(side*6,0,z),Vector2(5,2.5))
  for z in [-12,0,12]:tree(GARDEN+Vector3(side*13,0,z),3.,"d3a2a2" if z==0 else "669779")
  for z in [31,38,48,55]:
   tree(Vector3(side*(12 if z==31 else 8),0,z),2.9,"dba499" if z==38 else "73a57b")
   lantern(Vector3(side*3.2,1.9,z),"f6c285")
   block(Vector3(side*3.2,.86,z),Vector3(.09,1.72,.09),"725448")
  for x in [-17,-11]:
   dressing.standard(Vector3(x,0,43+side*2.45),PI/2,"b35342" if side==1 else "418988")
 signpost(Vector3(-18,0,45),-PI/2,"BAZAAR   ›")
 signpost(Vector3(-3.5,0,40),0,"MARKET   ↑")
 signpost(Vector3(3.5,0,43),-PI/2,"‹   MARKET    ·    PIER   ›")
 signpost(Vector3(-3.5,0,46),PI,"PORT   ›")
 signpost(Vector3(7.8,0,3.2),0,"SHOPS   ›")
 signpost(Vector3(-7.8,0,16.5),PI,"PORT   ↑")
 path(Vector3(-4,0,28.4),Vector3(5,0,3))
 for z in [-11.,11.,29.,43.]:
  lamp(Vector3(0,3.4,z),9.5)
 for x in [-5.,5.]:
  for z in [-10.,10.]:lamp(Vector3(x,2.3,z),5.1)
 add_child(festival);festival.build(self)
 exchange()
 # The wheel's pier meets the same boardwalk, with no duplicate inland hall.
 add_child(port);port.position=Vector3(0,.10,67);port.build(false,8)
 port.arrived.connect(stand_up)
 var boarding:Vector3=port.position+port.BOARD
 destinations.append({"title":"Ride sky wheel","position":boarding,"ride":true,"attention":boarding+Vector3.UP})
 for side in [-1,1]:
  for z in [64,70]:dressing.table(Vector3(side*10.4,.105,z))
  seat(Vector3(side*4.75,.105,94),-side*PI/2,true)
 block(Vector3(0,-.19,57),Vector3(6,.39,5),"b47a54")
 destinations=destinations.filter(func(row):return row.has("service") or row.has("seat") or row.has("festival") or row.has("ride") or row.has("exchange"))
 plant_avenues()
 batch_static_props()
 for body:StaticBody3D in find_children("*","StaticBody3D",true,false):
  body.collision_layer=8;body.collision_mask=0
 seat_anchor.set_meta("rest","bench");seat_anchor.set_meta("approach",Vector3.BACK)
 add_child(seat_anchor)
 life.set_sound(false)

func lamp(at:Vector3,reach:float) -> void:
 var light:=OmniLight3D.new()
 light.position=at;light.light_color=Color("ffe0aa");light.light_energy=1.12
 light.omni_range=reach;light.omni_attenuation=.64
 light.distance_fade_enabled=true;light.distance_fade_begin=16.;light.distance_fade_length=12.
 light.add_to_group("street_lamp")
 add_child(light)

func signpost(at:Vector3,yaw:float,title:String) -> void:
 block(at+Vector3.UP*.96,Vector3(.12,1.92,.12),"795645")
 var board:=block(at+Vector3.UP*1.77,Vector3(4.3 if "PIER" in title else 2.72,.59,.14),"25585a",false)
 board.rotation.y=yaw
 text3d(title,Vector3(0,0,.078),.007,board)
 var reverse:="PORT   ›" if "BAZAAR" in title else "‹   PORT" if "MARKET" in title else "MARKET" if "PORT" in title else "BAZAAR"
 text3d(reverse,Vector3(0,0,-.078),.007,board,PI)

# Replace Crates’ directions (which refer to interiors and a second island
# controller) with the signs at the real junctions.
func spot(_title:String,_detail:String,_at:Vector3) -> void:
 pass

func shop(title:String,at:Vector3,yaw:float,index:int) -> void:
 house(at,4,3,2,yaw,["468377","ad6152","586887","b38658"][index])
 dressing.storefront(at+Vector3.UP*Punch.Front.DECK,yaw,index)
 var front:=Vector3.BACK.rotated(Vector3.UP,yaw)
 var stand:=at+front*3.67
 var board:=block(at+front*2.74+Vector3.UP*(2.64+Punch.Front.DECK),Vector3(4.45,.63,.16),"28585b",false)
 board.rotation.y=yaw;text3d(title,Vector3(0,0,.1),.008,board)
 var clerk:String=["Moss","Wisp","Rook","Vale"][index]
 lamp(at+front*4.2+Vector3.UP*2.18,5.6)
 var seller:=stand-front*Punch.Front.WORKSPACE+Vector3.UP*Punch.Front.DECK
 var row:={"title":title,"position":stand+front*1.15,"seller":seller,"yaw":yaw,"attention":seller+Vector3.UP*1.14,"service":["tea","tailor","curios","office"][index]}
 counters[clerk]=row;destinations.append(row)
 Punch.Front.build(self,stand,yaw,row.service)
 if index==1:
  fitting_booth=preload("res://market/plaza/scripts/fitting_booth.gd").new()
  fitting_booth.position=at+Vector3(-3.25,0,3.38)
  add_child(fitting_booth)
  destinations.append({"title":"Try on outfits","position":fitting_booth.position+Vector3.BACK*1.35,"service":"tailor"})

func exchange() -> void:
 var at:=Vector3(-7.7,0,28.4)
 model("stall-green",at,Vector3(1.8,1.8,2.8))
 block(at+Vector3.UP*.40,Vector3(1.55,.80,2.64),"43635e")
 block(at+Vector3.UP*.84,Vector3(1.71,.09,2.75),"c48753")
 for y in [.12,.65]:block(at+Vector3(.78,y,0),Vector3(.04,.04,2.59),"ffc770",false)
 for side in [-1,1]:lantern(at+Vector3(.93,2.17,side*1.05),"ffd281")
 lamp(at+Vector3(1.41,1.96,0),4.8)
 block(at+Vector3(.49,1.16,0),Vector3(.17,.55,.84),"1c373c",false)
 text3d("cr   →   ✦",at+Vector3(.59,1.16,0),.004,self,PI/2)
 for i in 3:
  dressing.piece("round",at+Vector3(.47,.918+.027*i,.64),Vector3(.22,.052,.22),"edbd52")
 var board:=block(at+Vector3(.94,1.8,0),Vector3(.08,.41,2.72),"26555a",false)
 text3d("✦   EXCHANGE",Vector3(.06,0,0),.006,board,PI/2)
 dressing.jar(at+Vector3(.55,.89,-.8),"f4bf62")
 destinations.append({"title":"Exchange credits for Sparks","position":at+Vector3.RIGHT*1.88,"attention":at+Vector3(.86,2.28,0),"exchange":true})

func mount(flight,harbor) -> void:
 ship=flight.get_parent()
 top_level=true;harbor.add_child(self);top_level=false
 position=PLAZA
 var apron:Vector3=flight.BERTHS[flight.building_berth]+Vector3.UP*flight.GROUND_Y
 # Visitors arriving by ferry still need the services desk to call their ship.
 flight.island_depots[flight.building_berth]=apron+harbor.DESKS.quay_shuttle
 var center:Vector3=apron+position
 for bounds:AABB in port.hulls:flight.solid(center+port.position+bounds.get_center(),bounds.size)
 for bounds:AABB in [AABB(Vector3(-18,0,-24),Vector3(36,6,49)),AABB(Vector3(33,0,-38),Vector3(32,6,37)),AABB(Vector3(14,0,14),Vector3(18,4,15)),AABB(Vector3(-11,0,23),Vector3(5,4,8))]:
  flight.solid(center+bounds.get_center(),bounds.size)
 process_mode=Node.PROCESS_MODE_DISABLED

func refresh_punch() -> void:
 if not on_foot or not counters.has("Rook") or not counters.has("Moss"):return
 if not is_instance_valid(rook_tool):rook_tool=Punch.counter(self,"Rook",true)
 var gift:Dictionary=ship.flight.avionics.world.record.punch
 var commissioned:bool=gift.get("tea",{}).has("served")
 if commissioned and not is_instance_valid(tea_tool):tea_tool=Punch.counter(self,"Moss",false)
 if is_instance_valid(tea_tool):tea_tool.visible=commissioned
 Punch.display_case(self,gift)

func visit(present:bool) -> void:
 if present==on_foot:return
 on_foot=present
 if present:
  process_mode=Node.PROCESS_MODE_INHERIT
  if not people:
   for row:Dictionary in counters.values():
    var display:=Node3D.new()
    add_child(display)
    display.rotation.y=row.yaw
    display.position=row.position-Vector3.BACK.rotated(Vector3.UP,row.yaw)*1.15+Vector3.UP*Punch.Front.TOP
    preload("res://scripts/bazaar_stamp/counter_goods.gd").set_out(display,row.service)
   people=People.new();add_child(people);people.setup(self,ship.walker)
  desk=Counter.new()
  desk.square=self;add_child(desk)
  refresh_punch()
 else:
  if not speaking.is_empty():ship.speech.interrupt()
  stand_up()
  desk.hide_menu();desk.queue_free();desk=null
  update_counters([])
  selected={}
  process_mode=Node.PROCESS_MODE_DISABLED
 life.set_sound(present)

func update_counters(places:Array) -> void:
 update_showcases(places)
 people.apply_stall_sellers(places)
 if not speaking.is_empty() and not _still_here(speaking):ship.speech.interrupt()

func _available(actor:Dictionary) -> bool:
 return not actor.is_empty() and actor.active and not actor.get("covered_by_seller",false) \
  and is_instance_valid(actor.node) and not actor.node.is_queued_for_deletion() and actor.node.is_visible_in_tree()

func _keeper(spot:Dictionary) -> Dictionary:
 if not spot.has("service") and spot.get("festival","")!="arena":return {}
 var actor:Dictionary=people.speaker_at(spot)
 return actor if _available(actor) else {}

func nearby(at:Vector3) -> bool:
 selected={}
 if not on_foot or modal or ship.speech.visible:return false
 var foot:=to_local(at)
 var best:=REACH
 for spot in destinations:
  # Vendor greeting rows coincide with the service. Resolve the actual
  # attendant after choosing the closest counter, including hired sellers.
  if spot.has("greeting"):continue
  var distance:float=foot.distance_to(spot.position)
  if distance>=best or (spot.has("seat") and distance>1.25):continue
  best=distance;selected=spot
 if not selected.is_empty():
  var seller:=_keeper(selected)
  if not seller.is_empty() and Greeting.at_edge(foot,selected.position,seller.node.position):
   selected={"greeting":true,"actor":seller,"position":selected.position,"counter":selected,
    "attention":seller.node.position+Vector3.UP*1.12}
  return true
 for actor in people.residents:
  if actor.route.is_empty() or not _available(actor):continue
  var distance:=foot.distance_to(actor.node.position)
  if distance>=best:continue
  best=distance
  selected={"greeting":true,"actor":actor,"position":actor.node.position}
 return not selected.is_empty()

func focus_point() -> Vector3:
 return to_global(selected.get("attention",selected.position+Vector3.UP))

func caption() -> String:
 if selected.has("greeting"):
  var prompt:String=Greeting.t("Talk to %s")%Greeting.name_tag(selected.actor)
  if selected.has("counter"):prompt+="   ·   "+Greeting.t("Centre → %s")%Greeting.service(selected.counter)
  return prompt
 var title:String
 if selected.get("service","")=="stall":
  var slot:int=selected.slot
  var label:String=counter_names[slot].text if display_rows.has(slot) else Greeting.t("Stall %02d")%slot
  title=Greeting.t("Browse · %s")%label
 elif selected.has("service"):title=Greeting.service(selected)
 else:title=Greeting.t(selected.title)
 if not _keeper(selected).is_empty():title+="   ·   "+Greeting.t("Talk at either end")
 return title

func _still_here(row:Dictionary) -> bool:
 if not on_foot or modal or not _available(row.actor):return false
 if not row.has("counter"):return true
 var counter:Dictionary=row.counter
 return _keeper(counter).get("node")==row.actor.node and to_local(ship.walker.global_position).distance_to(counter.position)<REACH

func talk(row:Dictionary) -> void:
 if not speaking.is_empty() or not _still_here(row):return
 var actor:Dictionary=row.actor
 var person:=Greeting.profile(actor,People)
 var visit:int=ship.speech.visits(person.id)
 var pages:=Greeting.pages(actor.speaker,visit)
 var ticket:=Punch.offer(self,row)
 var replies:=[]
 if row.has("counter"):
  replies=[{"id":"bye","title":Greeting.t("See you!")},{"id":"service","title":Greeting.service(row.counter)}]
  if not ticket.is_empty():replies.append(Punch.opening(ticket))
 tell(row,pages,replies,ticket)

func tell(row:Dictionary,pages:Array,replies:Array,ticket:Dictionary) -> void:
 if not speaking.is_empty() or not _still_here(row):return
 var actor:Dictionary=row.actor
 var person:=Greeting.profile(actor,People)
 var visit:int=ship.speech.visits(person.id)
 # The plaza rigs are 1.4–1.66 m tall before hats. Keep the shared lens
 # below the awning and the face above the counter and the dialogue card.
 var options:={"species":person.species,"mood":Greeting.mood(actor.speaker,visit),
  "height":1.42 if person.species=="Yeti" else 1.33,"alive":_still_here.bind(row),"done":_farewell}
 if row.has("counter"):
  options.shop_front=global_basis*Vector3.BACK.rotated(Vector3.UP,row.counter.yaw)
  # The visitor stands up to REACH metres from the approach; the seller
  # stands up to another two metres behind it. Recheck both on return.
  options.range=REACH+2.1
  options.choices=replies
 if ship.speech.begin(person.id,person.name,pages,actor.node,options):
  ship.kit.cancel_use()
  speaking=row
  proof=ticket
  if person.species=="Citizen":ship.speech.page.animate(self)

# The vendor's root is a plain Node3D. Forward the shared voice's animation
# cues to the Citizen underneath it, leaving the animal rigs on native clips.
func syllable(_strength:float,seconds:float) -> void:
 if not speaking.is_empty() and is_instance_valid(speaking.actor.visual):
  speaking.actor.visual.speak(seconds+.10)

func rest(_seconds:=0.) -> void:
 if not speaking.is_empty() and is_instance_valid(speaking.actor.visual):
  speaking.actor.visual.talking=0.

func _farewell(answer:String) -> void:
 var row:=speaking
 var ticket:=proof
 speaking={}
 proof={}
 if answer.begins_with("punch-"):
  Punch.answer(self,row,ticket,answer)
 elif answer=="service" and row.has("counter") and _still_here(row):
  desk.open(row.counter)

func interact() -> void:
 var w=ship.walker
 if not nearby(w.global_position):return
 if selected.has("seat") or selected.has("ride"):
  riding_wheel=selected.has("ride")
  before_seat=w.global_position
  if riding_wheel:
   port.board();seat_anchor.global_position=port.seat();seat_anchor.rotation.y=PI
  else:
   seat_anchor.position=selected.seat;seat_anchor.rotation.y=selected.yaw
  ship.leisure=seat_anchor;w.rest_at(seat_anchor)
 else:desk.open(selected)

func _physics_process(dt:float) -> void:
 if not speaking.is_empty() and _still_here(speaking):
  var actor:Dictionary=speaking.actor
  # Use the existing idle branch for this local walker only. Never hold up
  # the rest of the square or overwrite a route driven by a shared session.
  if not actor.route.is_empty() and not people.follow_routes and people.shared_guests.is_empty():
   actor.wait=maxf(actor.wait,dt+.01)
   var toward:Vector3=ship.walker.global_position-actor.node.global_position
   if toward.x*toward.x+toward.z*toward.z>.01:
    actor.node.rotation.y=lerp_angle(actor.node.rotation.y,atan2(toward.x,toward.z),minf(1.,dt*6.))
 if riding_wheel and port.riding>=0:
  var shift:Vector3=port.seat()-seat_anchor.global_position
  seat_anchor.global_position+=shift
  ship.walker.global_position+=shift

func stand_up() -> void:
 if ship.leisure!=seat_anchor:return
 if riding_wheel:
  port.leave();riding_wheel=false
  ship.walker.global_position=before_seat
 ship.leisure=null;ship.walker.finish_rest()
