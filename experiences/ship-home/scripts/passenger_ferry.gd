# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Line=preload("res://scripts/public_line.gd")
const Journey=preload("ferry_journey.gd")
const Aboard=preload("conversations/aboard.gd")
const Conductor=preload("linden_people/conductor.gd")
const Service=preload("res://scripts/passenger_service.gd")
const Resident=preload("res://scripts/port_resident.gd")
const Deck=preload("res://scripts/mission_deck.gd")
const Art=preload("res://scripts/interior.gd")
const Capital=preload("res://scripts/meridian_plan.gd")
const Willow=preload("res://scripts/lantern/willow.gd")
const Reed=preload("res://scripts/pier03/ferry/reed.gd")
const Sight=preload("meridian_watch/sightline.gd")
const Excursion=preload("meridian_watch/excursion.gd")
var _tour_index:=-1
var _window_pair:=Vector2i.ZERO
var meridian_lenses
var reed:Reed
var sector:=0
var stops:Array[Node3D]=[]
const LAYER:=256
const GATE:=preload("egregore_regions.gd").PIER_OFFSET
var AISLE:Vector3:
 get:return Reed.AISLE if reed else Vector3(-1.03,0.07,-0.85)
var field_case:Node3D
var home
var line_id:=0
var deck:=Deck.new()
var seat:Marker3D
var board:=Label3D.new()
var last_second:=-1
var roster_leg:=-1
var crew_id:=""
var guests:Array[Node3D]=[]
var speaker:Node3D
var carried_view:Camera3D
var view_offset:Vector3
var operator_seat:=Node3D.new()
var gangway:Node3D
var walk_surfaces:Array[StaticBody3D]=[]
var EXIT:Vector3:
 get:return Reed.EXIT if reed else Vector3(-1.46,0.0,1.85)

func gate(site:int) -> Vector3:
 var f=home.flight
 if site==1:return Reed.Plan.gate(f)
 if line_id==Line.ALDER:
  if site==Line.Channel.HOME:return f.BERTHS[Line.Channel.BERTH]+f.ISLAND_CENTER+Line.Channel.PIER
  return f.BERTHS[f.Regions.CONTACTS[site].site]+Vector3.UP*f.GROUND_Y-GATE
 if line_id==Line.LINK:
  var pad:Vector3=f.BERTHS[f.Regions.CONTACTS[site].site]
  if site==19:return pad+f.ISLAND_CENTER+Capital.PIER+Vector3.FORWARD*7.55
  return pad+Vector3.UP*f.GROUND_Y+Vector3(GATE.x,0,-GATE.z)
 if line_id==Line.IRIS:
  return f.BERTHS[f.Regions.CONTACTS[site].site]+f.ISLAND_CENTER+(Capital.PIER if site==19 else Capital.QUAY)
 var offset:=GATE
 if line_id==1:offset.x=-offset.x
 return f.BERTHS[f.Regions.CONTACTS[site].site]+Vector3.UP*f.GROUND_Y+offset

func gate_world(site:int) -> Vector3:return home.flight.to_global(gate(site))

func sign_fonts(node:Node) -> void:
 var locale:=Journey.L.current()
 if locale not in ["ja","zh_Hans"]:return
 for child in node.get_children():
  if child is Label3D:child.font=Journey.L.font_for(locale)

func build_pier(site:int) -> void:
 var f=home.flight;var art=home.art
 var pier:=Node3D.new()
 stops.append(pier);f.sector_nodes[f.Regions.CONTACTS[site].sector].add_child(pier);pier.position=gate(site)
 if site==0 and line_id==0:
  Willow.terminal(self,pier)
  return
 # The Orchard quay owns the boards, station sign and ticket counter.
 if site==1:
  pier.name="ReedBoardingPoint"
  return
 var side:=-1 if line_id==1 else 1
 var hue:=Art.TRIM if line_id==0 else Color("704a3a")
 # The shipyard's gangway ends on a permanent quay even between sailings.
 if site!=Line.Channel.HOME:
  var slab=art.box(pier,Vector3(0,-0.15,0),Vector3(3.5,0.30,2.6),hue)
  f.walk_surface(slab)
 var desk=art.box(pier,Vector3(side*0.68,0.51,0.82),Vector3(0.41,1.02,0.55),Art.WALNUT)
 f.walk_surface(desk)
 art.box(pier,Vector3(side*0.68,1.06,0.82),Vector3(0.55,0.09,0.66),Art.BRASS)
 var sign:String=Journey.t("PIER %s")%Line.PIERS[line_id]+"  /  "+Line.NAMES[line_id].to_upper()
 var height:=2.45 if line_id in [Line.LINK,Line.ALDER] else 1.68
 for angle in [0.0,PI]:
  art.label(pier,sign,Vector3(0,height,1.12+0.045*cos(angle)),angle,30,Art.PAPER)
 art.box(pier,Vector3(0,height,1.12),Vector3(2.18,0.34,0.075),hue)
 for x in [-1.04,1.04]:
  art.box(pier,Vector3(x,(height-.12)*.5,1.12),Vector3(0.055,height-.12,0.055),Art.BRASS)
 if line_id in [Line.LINK,Line.ALDER]:
  var lane:=1. if line_id==Line.ALDER else -1.
  var walkway=art.box(pier,Vector3(lane*.85,-.17,3.75),Vector3(1.7,.3,5.4),Art.TRIM)
  f.walk_surface(walkway)
  for x in [lane*1.62,lane*.08]:
   art.box(pier,Vector3(x,-.009,3.75),Vector3(.06,.02,5.4),Art.BRASS)
  art.box(pier,Vector3(0,height-.19,1.12),Vector3(2.18,.033,.081),Color("65e1d9"),false,true)
  for x in [-1.52,1.52]:
   art.cylinder(pier,Vector3(x,.51,.85),.07,1.02,Art.TRIM)
   art.cylinder(pier,Vector3(x,1.05,.85),.09,.14,Art.LAMP)
 elif site==15:
  var next:=1-line_id
  var direction:Vector3=Vector3.LEFT if line_id==0 else Vector3.RIGHT
  for mark:float in [1.3,2.2,3.1]:
   var center:=direction*mark+Vector3.UP*0.026
   for z in [-0.12,0.12]:art.beam(pier,center+Vector3.BACK*z,center+direction*0.15,0.020,Art.BRASS)
  art.label(pier,("←  " if line_id==0 else "")+Journey.t("PIER %s")%Line.PIERS[next]+("  →" if line_id==1 else ""),Vector3(0,1.37,1.17),0,22,Art.PAPER)
 sign_fonts(pier)
 art.batch_static(pier)

func build(owner_ship,which:=0) -> void:
 home=owner_ship;line_id=which
 if line_id==Line.ALDER:rotation.y=PI
 sector=home.flight.Regions.CONTACTS[Line.ROUTES[which][0]].sector
 for site:int in Line.ROUTES[line_id]:build_pier(site)
 if line_id==1:
  reed=Reed.new()
  reed.build(self)
  meridian_lenses=preload("meridian_watch/lenses.gd").new(Sight.first,Sight.last,Sight.RADIUS)
  get_parent().add_child(meridian_lenses)
 elif line_id==0:Willow.launch(self)
 else:build_launch(home.art)
 if not reed:
  for body:StaticBody3D in find_children("*","StaticBody3D",true,false):
   if body.collision_layer&LAYER:walk_surfaces.append(body)
 Resident.dress(operator_seat,"OldClassy_Male",Color("4d7974"),Resident.STAFF_HEIGHT,"ferry/%d/helm"%line_id,"attendant",true)
 if line_id==0:Willow.driver(self)
 if line_id in [Line.IRIS,Line.LINK]:Conductor.mount(self)
 tick(false)

func build_launch(art) -> void:
 deck.build_saloon(self,art,false);deck.saloon.position=Vector3(0.5,0,0.04);deck.saloon.rotation.y=0
 var anchors:=deck.seats[0].find_children("*","Marker3D",true,false)
 seat=anchors[0]
 art.box(self,Vector3(0,-0.18,0),Vector3(4.08,0.36,6.45),Art.TRIM,true)
 art.box(self,Vector3(0,2.29,0),Vector3(4.12,0.22,6.46),Art.ENAMEL,true)
 for side in [-1,1]:
  var x:float=side*1.95
  art.box(self,Vector3(x,0.29,0),Vector3(0.15,0.58,6.35),Art.WALNUT,true)
  art.box(self,Vector3(x,2.00,0),Vector3(0.15,0.40,6.35),Art.TRIM,true)
  for z in [-2.99,-1.54,1.54,2.99]:art.box(self,Vector3(x,1.18,z),Vector3(0.15,1.39,0.13),Art.BRASS)
  # Clear sealed panes retain the view and keep the passenger in the saloon.
  var glass:MeshInstance3D=art.box(self,Vector3(x,1.18,0),Vector3(0.08,1.29,6.35),Art.SEA_GLASS,true)
  var mat:=StandardMaterial3D.new();mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;mat.albedo_color=Color(0.30,0.56,0.58,0.13);glass.material_override=mat
  art.box(self,Vector3(side*2.0,-0.25,1.82),Vector3(0.70,0.68,2.26),Art.ENAMEL)
  art.box(self,Vector3(side*2.0,-0.25,3.0),Vector3(0.44,0.39,0.10),Art.LAMP,false,true)
 for z in [-3.11,3.11]:
  art.box(self,Vector3(0,1.12,z),Vector3(3.85,2.25,0.15),Art.ENAMEL,true)
 fit_carbody(art)
 # Keep both the lip and the collision shape clear of the operator's shoulders.
 var helm_z:=-2.69 if line_id in [Line.IRIS,Line.LINK] else -2.47
 art.box(self,Vector3(0.48,0.41,helm_z),Vector3(2.15,0.82,0.52),Art.TRIM,true)
 art.box(self,Vector3(0.48,0.85,helm_z+.02),Vector3(2.21,0.10,0.61),Art.BRASS)
 art.box(self,Vector3(0,1.64,-2.99),Vector3(3.23,0.70,0.07),Art.TRIM)
 art.label(self,Line.NAMES[line_id].to_upper()+"   /   "+(Journey.t("INTERREGIONAL") if line_id in [Line.LINK,Line.ALDER] else Line.network(Line.ROUTES[line_id][0]).to_upper()),Vector3(0,1.83,-2.93),0,23,Art.PAPER)
 board.position=Vector3(0,1.52,-2.92);board.font_size=23;board.pixel_size=0.0038;board.modulate=Color("ffcf84");board.outline_size=0;add_child(board)
 sign_fonts(self)
 art.box(self,Vector3(-0.54,2.12,0.53),Vector3(0.24,0.06,2.55),Art.LAMP,false,true)
 for body:StaticBody3D in find_children("*","StaticBody3D",true,false):body.collision_layer=LAYER
 art.batch_static(self)
 gangway=Node3D.new()
 add_child(gangway);gangway.position=Vector3(-1.99,0.0,1.83)
 art.box(gangway,Vector3(-0.65,-0.04,0),Vector3(1.34,0.10,1.0),Art.BRASS)
 add_child(operator_seat);operator_seat.position=Vector3(0.4,0,-2.00);operator_seat.rotation.y=PI

# Streamlined end caps and reversible drive pods; the launch can berth either end first.
func fairing(art,at:Vector3,radii:Vector3,tint:Color,outward:=Vector3.ZERO) -> void:
 var part:=MeshInstance3D.new();var shell:=SphereMesh.new()
 shell.radius=1;shell.height=2;shell.radial_segments=32;shell.rings=12
 var axes:=Basis.IDENTITY
 if outward!=Vector3.ZERO:
  shell.is_hemisphere=true;shell.height=1
  axes=Basis(Vector3.RIGHT,PI) if outward==Vector3.DOWN else Basis(Quaternion(Vector3.UP,outward))
 part.mesh=shell;part.basis=Basis.from_scale(radii)*axes;part.position=at;part.material_override=art.material(tint);add_child(part)

func fit_carbody(art:ShipInterior) -> void:
 var ivory:=Color("dfd5af");var green:=Color("28645d") if line_id==0 else Color("934e39");var amber:=Color("d3914a")
 fairing(art,Vector3(0,-0.16,0),Vector3(2.20,0.53,4.88),green,Vector3.DOWN)
 fairing(art,Vector3(0,2.37,0),Vector3(2.08,0.36,4.47),ivory,Vector3.UP)
 for end in [-1,1]:
  fairing(art,Vector3(0,0.49,end*3.17),Vector3(2.05,0.88,1.73),ivory,Vector3.BACK*end)
  fairing(art,Vector3(0,1.14,end*3.17),Vector3(1.63,0.81,1.32),Color("416977"),Vector3.BACK*end)
  for x in [-1.18,1.18]:
   art.box(self,Vector3(x,0.55,end*4.28),Vector3(0.31,0.084,0.13),Art.LAMP,false,true)
 for side in [-1,1]:
  var x:float=2.02*side
  art.box(self,Vector3(x,0.28,0),Vector3(0.09,0.55,6.3),green)
  art.box(self,Vector3(x+0.051*side,0.47,0),Vector3(0.023,0.065,6.27),amber)
  art.box(self,Vector3(x,2.06,0),Vector3(0.10,0.29,6.39),ivory)
  art.label(self,Line.NAMES[line_id].to_upper()+"    •    "+Line.PIERS[line_id],Vector3(x+0.063*side,2.05,0),side*PI/2,34,green)
  var nacelle:=Vector3(x+0.28*side,-0.19,0.37)
  fairing(art,nacelle,Vector3(0.43,0.44,2.14),ivory)
  for end in [-1,1]:
   var nozzle:=art.cylinder(self,nacelle+Vector3(0,0,end*1.91),0.27,0.32,Art.TRIM,0.23)
   nozzle.rotation.x=PI/2
   var ring:=art.cylinder(self,nacelle+Vector3(0,0,end*2.08),0.19,0.03,Art.LAMP)
   ring.rotation.x=PI/2
 # Sliding pressure hatch on the port side and its route plaque.
 art.box(self,Vector3(-1.99,1.04,1.83),Vector3(0.12,1.97,0.94),ivory)
 for z in [1.61,2.05]:
  art.box(self,Vector3(-2.065,1.31,z),Vector3(0.033,0.51,0.32),Art.NIGHT)
  art.box(self,Vector3(-1.914,1.31,z),Vector3(0.024,0.51,0.32),Art.NIGHT)
 art.label(self,"GANGWAY",Vector3(-1.90,0.76,1.83),PI/2,19,green)

func cabin_origin(clock:float) -> Vector3:
 var run:=Line.service(floori(clock),line_id,home.flight.avionics.world.corridor)
 if reed:return reed.origin(run,clock)
 var offset:=basis*Vector3(3.5,0,0)
 var t:=clampf((clock-run.leave)/(run.arrive-run.leave),0,1)
 if line_id in [Line.LINK,Line.ALDER]:
  var rise:=smoothstep(.0,.12,t)*smoothstep(.0,.12,1.-t)
  var altitude:=rise*(130.+610.*sin(t*PI))
  var detour:=480.*sin(t*PI) if line_id==Line.LINK and home.flight.avionics.world.corridor=="research" else 0.
  return gate(run.origin).lerp(gate(run.dest),smoothstep(.12,.88,t))+offset+Vector3(detour,altitude,0)
 if line_id==Line.IRIS:
  # Clear both towns vertically before taking the long leg over the ridge.
  var rise:=smoothstep(.0,.098,t)*smoothstep(.0,.098,1.-t)
  return gate(run.origin).lerp(gate(run.dest),smoothstep(.098,.902,t))+offset+Vector3.UP*rise*(82.+52.*sin(t*PI))
 return Willow.course(gate(run.origin),gate(run.dest),run.origin==0,t,offset)

func tick(carry:bool,region:=-1) -> void:
 var world=home.flight.avionics.world
 var clock:float=world.now+world.fraction
 var riding:=Line.travelling(world.passage) and Line.route(world.passage)==line_id
 if speaker and not riding:home.speech.interrupt()
 if region<0:region=home.passenger_sector() if home.outside else home.flight.avionics.sector
 if line_id in [Line.LINK,Line.ALDER]:
  var nearby:=Line.service(world.now,line_id,world.corridor)
  var shore:int=nearby.origin if clock*2<nearby.leave+nearby.arrive else nearby.dest
  visible=riding or world.R.CONTACTS[shore].sector==region
  if not visible:return
 elif not riding and region!=sector:return
 if riding:
  # Remain alongside until the saved disembarkation has succeeded.
  clock=minf(clock,Line.arrival(world.passage))
 if reed:
  if riding!=reed.aboard:
   reed.aboard=riding
   last_second=-1
  reed.pose(self,Line.service(floori(clock),line_id,world.corridor),clock,carry and riding)
  meridian_lenses.signal_at(position)
 else:
  var before:=global_position
  position=cabin_origin(clock)
  if carry and riding and global_position!=before:
   # As on Reed, publish the new deck, benches and rail together before
   # move_and_slide samples a floor that would otherwise be one tick behind.
   for body in walk_surfaces:body.force_update_transform()
   home.walker.global_position+=global_position-before
 # The shared portrait is a top-level camera. Carry it with the same
 # moving deck as the captain, leaving framing and release to Speech.
 if is_instance_valid(carried_view) and carried_view.current and is_instance_valid(speaker):
  carried_view.global_position=speaker.global_position+view_offset
 if world.now==last_second:return
 last_second=world.now
 var run:=Line.service(world.now,line_id,world.corridor)
 if riding:run=Line.voyage(world.passage)
 var dest:String=world.R.CONTACTS[run.dest].name
 if not reed:gangway.visible=Line.service(world.now,line_id,world.corridor).docked or (riding and world.now>=run.arrive)
 if line_id==0 and gangway.visible:Willow.bridge(self,position.distance_squared_to(gate(0))<100.)
 board.text=Journey.t("Arrived  ·  %s" if riding and world.now>=run.arrive else "Next  ·  %s")%dest
 if reed and riding and world.now<run.arrive:
  # Use the existing destination board briefly. Do not interrupt a
  # conversation, cover the view, or overwrite a landing instruction.
  var rings:=preload("meridian_watch/timetable.gd").ticket(home.computer,world,10000)
  if not rings.is_empty():board.text=rings
 if not visible_in_tree_for_crew():
  if reed and roster_leg!=run.number:
   _clear_guests()
   field_case.hide()
  return
 var team:Dictionary=world.commuters
 var working:bool=line_id==0 and team.get("leg",-1)==run.number
 var group:Dictionary=Service.departure(team.origin,team.slot*Service.SHIFT) if working else {}
 var field:bool=riding and line_id==1 and world.Trip.on_reed(world.expedition) and world.Trip.aboard(world.expedition)
 var title:String=world.port_service(team.dest).title+" crew" if working else ""
 var speech:String="Our shift starts at "+str(world.R.CONTACTS[team.dest].name)+"." if working else ""
 var regular:int=run.riders
 if line_id==1:field_case.visible=field
 if field:
  group={"id":world.Trip.team_id(world.expedition),"seats":world.Trip.PEOPLE}
  title=world.Trip.TITLE;speech="Our field case goes back to the biostation with us."
 var roster:Array=world.transit.riders(line_id,run,world.corridor)
 var sella:bool=roster.size()<regular and world.Ticket.held(world.record.memories,line_id,run)
 # The player can stay on Reed until the end of the boarding window.
 # Sella changes on her own timetable, including while a save is retried.
 if reed and sella and world.now>=run.arrive:
  sella=false
  regular-=1
 var next_id:String=group.get("id","")
 if sella:next_id+="|"+world.Ticket.PARTY
 for row:Dictionary in roster:next_id+="|"+world.transit.person_id(row)
 var first_anonymous:=roster.size()+int(sella)
 var touring:bool=reed!=null and first_anonymous<regular and Excursion.aboard(world,run)
 var same:bool=roster_leg==run.number and crew_id==next_id
 if same and touring==(_tour_index>=0):return
 # The manifest can already be on screen when the doors close. Replace
 # just one anonymous rider, keeping every other actor and portrait alive.
 var replace_index:=-1
 var visitor:=regular-1 if touring else -1
 if same:
  if touring and guests[visitor]==speaker:
   # Leave the speaker in place. If this was the only anonymous seat,
   # finish that conversation before changing its occupant.
   if visitor==first_anonymous:return
   visitor-=1
  replace_index=visitor if touring else _tour_index
  if speaker==guests[replace_index]:home.speech.interrupt()
  guests[replace_index].hide()
  guests[replace_index].queue_free()
  _restore_window()
 else:
  roster_leg=run.number;crew_id=next_id
  _clear_guests()
 _tour_index=visitor
 if touring and _window_pair==Vector2i.ZERO:
  # Beside Seat 01, or the starboard aft window if the captain sat here.
  var window:=Reed.ORDER.find(8)
  if home.leisure==reed.anchors[window]:window=Reed.ORDER.find(6)
  _window_pair=Vector2i(visitor+1,window)
  _swap_window()
 var used_models:=[]
 for i in regular+int(group.get("seats",0)):
  var person:=Service.member("%s-%d"%[Line.NAMES[line_id],run.number],"Passenger",i)
  var worker:bool=i>=regular
  if worker:person=Service.member(group.id,title,i-regular)
  elif i<roster.size():person=world.transit.member(roster[i])
  elif sella and i==roster.size():person=world.Ticket.passenger()
  elif i==_tour_index:person=Excursion.passenger()
  elif not roster.is_empty() and person.model in used_models:
   for choice in world.transit.CAST:
    if choice not in used_models:person.model=choice;break
  used_models.append(person.model)
  if replace_index>=0 and i!=replace_index:continue
  var actor:=Aboard.Rider.new()
  if reed:reed.hull.add_child(actor)
  else:add_child(actor)
  actor.set_meta("traveller",person.id)
  Resident.dress(actor,person.model,person.uniform,Resident.PASSENGER_HEIGHT,person.id,person.get("role",""),true)
  var chair:=deck.seats[i+1]
  home.passengers.seat_guest({"node":actor,"anim":actor.find_child("AnimationPlayer",true,false),"seat":chair})
  actor.set_meta("name",person.label if worker else ["Surveyor","Dock engineer","Field botanist"][i])
  actor.set_meta("speech",speech if worker else ["I’m riding along to see how the samples get from one end of this line to the other.","If a docking collar sticks, I’m the one they call. I’d rather catch it before it does.","We filter the light in the lab. Our cultures do better with a bit of shade."][i])
  if line_id==Line.LINK:
   var plan:String=world.corridor
   actor.set_meta("name",{"local":"Commuter","mail":"Post runner","research":"Field researcher"}[plan])
   actor.set_meta("speech",{"local":"Know what I’m doing on my next day off? Going to the orchard. At last I can!","mail":"The mail comes first, but it won’t mind if you take the window seat. We save that for passengers.","research":"Wondering why we swing so far out? We’re giving the nesting grounds a wide berth."}[plan])
  elif line_id==Line.ALDER:
   actor.set_meta("name",["Dock engineer","Lab technician","Yard fitter"][i])
   actor.set_meta("speech",["We unload by the green crane. The stairs above it lead to reception.","These samples are for the cable testers at Keel Exchange.","I'm matching the rail on an old launch. Each fixing was made by hand."][i])
  if i<roster.size():
   actor.set_meta("name",world.transit.role(world,roster[i].dest))
   actor.set_meta("speech",world.transit.conversation(world,roster[i]))
  elif sella and i==roster.size():
   actor.set_meta("name",world.Ticket.t(home,"Sella"))
   actor.set_meta("speech",world.Ticket.t(home,"Nila is waiting by the canal. I keep counting the leaves at every transfer."))
  elif i==_tour_index:
   actor.set_meta("name",person.label)
   actor.set_meta("speech",Excursion.speech())
  if replace_index>=0:guests[i]=actor
  else:guests.append(actor)

# Reed.station skips the occupied prefix. Move the matching rest marker
# with the chair, so the old cushion is free and the window cannot be shared.
func _swap_window() -> void:
 for places:Array in [deck.seats,reed.anchors]:
  var previous=places[_window_pair.x]
  places[_window_pair.x]=places[_window_pair.y]
  places[_window_pair.y]=previous

func _restore_window() -> void:
 if _window_pair==Vector2i.ZERO:return
 # The captain may still be sitting in the vacated chair on arrival.
 if home.leisure==reed.anchors[_window_pair.y]:return
 _swap_window()
 _window_pair=Vector2i.ZERO

func _clear_guests() -> void:
 if speaker:home.speech.interrupt()
 for g in guests:g.hide();g.queue_free()
 guests.clear()
 _tour_index=-1
 _restore_window()

func _finish_chat(_choice:String) -> void:
 var lamp:=get_node_or_null("TrialCounterfoil/ReadingLamp") as OmniLight3D
 if lamp:lamp.hide()
 speaker=null;carried_view=null

func _aboard(guest:Node3D,leg:int) -> bool:
 var ticket:Dictionary=home.flight.avionics.world.passage
 return Line.travelling(ticket) and ticket.leg==leg and roster_leg==leg and home.ferry==self \
  and is_instance_valid(guest) and guest in guests and guest.is_visible_in_tree() and not guest.is_queued_for_deletion()

# Use the same route and employment record as TransitExchange, even for
# the trip home after an unpaid shift. The captain's ticket may end sooner.
func _commute(world,run:Dictionary,row:Dictionary,context:Dictionary,options:Dictionary) -> String:
 var origin:String=world.R.CONTACTS[row.home].name
 var place:String=world.R.CONTACTS[row.dest].name
 var goal:int=world.transit.goal(row)
 var path:=Line.path_between(run.dest,goal,world.corridor)
 if path.size()>1:
  var onward:=PackedStringArray()
  for i in range(path.size()-1):onward.append(Line.NAMES[Line.route_at(path,i)])
  onward.append(world.R.CONTACTS[goal].name)
  var at:String=world.R.CONTACTS[run.dest].name
  options.note="%s → %s   ·   %s"%[Line.NAMES[line_id],at," → ".join(onward)]
  if row.until>=0:
   context.event="transfer"
   return Aboard.t("My shift’s at %s. I’m getting off at %s to catch %s.")%[place,at,onward[0]]
 if row.until<0:
  context.event="homeward"
  if row.paid:return Aboard.t("That’s my shift at %s done. Now I get to go home to %s.")%[place,origin]
  return Aboard.t("Nothing for me this shift. Back home to %s I go.")%origin
 context.event="shift"
 options.note+="   ·   "+Aboard.t(world.transit.job(world,row.dest))
 return Aboard.t("I’m from %s. I hear they’re short of hands at %s, so here I am.")%[origin,place]

func chat(guest:Node3D) -> void:
 if home.speech.visible or not _aboard(guest,roster_leg):return
 var world=home.flight.avionics.world
 var run:=Line.voyage(world.passage)
 var id:String=guest.get_meta("traveller")
 var label:String=guest.get_meta("name")
 var context:={"job":label.get_slice(" · ",0)}
 var dest:String=world.R.CONTACTS[run.dest].name
 var options:={"note":"%s   ·   %s → %s"%[Line.NAMES[line_id],world.R.CONTACTS[run.origin].name,dest],
  "alive":_aboard.bind(guest,roster_leg),"done":_finish_chat}
 var opening:String
 if id==Excursion.TISA:
  if not reed or not Excursion.aboard(world,run):return
  options.species=Excursion.Company.kind(id)
  options.mood="warm"
  var camera:Camera3D=home.walker.counter_camera
  if home.speech.begin(id,Excursion.Company.title(id),[Excursion.speech()],guest,options):
   carry_portrait(guest,camera)
  return
 if id.begins_with("commute-"):
  var rider:Dictionary={}
  for row:Dictionary in world.transit.riders(line_id,run,world.corridor):
   if world.transit.person_id(row)+"/0"==id:rider=row;break
  if rider.is_empty():return
  context.journey=true
  opening=_commute(world,run,rider,context,options)
 elif id==world.Ticket.PARTY+"/0":
  label=world.Ticket.NAME
  opening=Aboard.t("Nila’s waiting by the canal on %s. Two changes of ferry, and here I am counting leaves every time!")%world.R.CONTACTS[world.Ticket.ATOLL].name
 elif id.begins_with("orchard-field-"):
  context.journey=true
  var back:bool=world.expedition.get("phase")=="back"
  opening=Aboard.t("This case? It’s full of samples. It’s coming back to %s with us." if back else "We’re headed for the camp on %s. We’ve got some readings to take there.")%dest
 elif id.begins_with("line-"):
  context.event="shift"
  opening=Aboard.t("We start our shift at %s. How long till we get there?")%dest
 else:
  if line_id==Line.LINK and world.corridor=="mail" and label=="Post runner":context.mail_run=true
  opening=Aboard.t(guest.get_meta("speech"))
 var previous:Camera3D=home.walker.counter_camera
 if not Aboard.begin(home,id,Aboard.member(label),"ferry",guest,context,options,opening):return
 carry_portrait(guest,previous)

func carry_portrait(guest:Node3D,previous:Camera3D) -> void:
 speaker=guest
 var portrait:Camera3D=home.walker.counter_camera
 if portrait and portrait!=previous and portrait.top_level:
  carried_view=portrait
  view_offset=portrait.global_position-guest.global_position

func visible_in_tree_for_crew() -> bool:
 return (Line.travelling(home.flight.avionics.world.passage) and Line.route(home.flight.avionics.world.passage)==line_id) or (home.outside and global_position.distance_squared_to(home.walker.global_position)<900)

func nearby_person() -> Node3D:
 var nearest:Node3D
 var distance:=1.30
 for guest in guests:
  var gap:float=home.walker.global_position.distance_to(guest.global_position)
  if gap<distance:distance=gap;nearest=guest
 return nearest

func carry_aboard() -> void:
 home.walker.velocity=Vector3.ZERO;home.walker.collision_mask=LAYER;home.walker.arm.collision_mask=LAYER
 if reed:reed.board(self)
 else:
  home.walker.global_position=to_global(AISLE)
  home.walker.yaw=0
 home.walker.reset_physics_interpolation()
