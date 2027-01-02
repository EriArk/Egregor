# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Passengers exist only while their recorded party is aboard.
const Resident:=preload("res://scripts/port_resident.gd")
const Aboard:=preload("conversations/aboard.gd")
const STOPS:=["aquarium","water","meal"]
const CELL:=0.28

var home
var world
var guests:Dictionary={}
var grid:=AStarGrid2D.new()
var rebuild_grid:=true
var traveller:=""
var stop:=""
var returning:=false
var path:=PackedVector3Array()
var wait:=0.0
var clock:=0.0
var next_trip:=28.0
var trip:=0
var exchange:=0
var reply_at:=-1.0
var seat_from:=Vector3.ZERO
var seat_to:=Vector3.ZERO
var turn_from:=0.0
var talking_to:=""
var kitchenware:Node3D
var cup:Node3D
var spoon:Node3D
var pot:Node3D
var stream:MeshInstance3D

func setup(ship) -> void:
 home=ship
 kitchenware=Node3D.new();add_child(kitchenware);kitchenware.transform=ShipInterior.galley_frame
 cup=Node3D.new();kitchenware.add_child(cup);cup.position=Vector3(-0.52,0.96,0.10)
 home.art.cylinder(cup,Vector3.UP*0.068,0.058,0.135,home.Art.PAPER)
 home.art.cylinder(cup,Vector3.UP*0.136,0.050,0.005,home.Art.SEA_GLASS)
 stream=home.art.cylinder(cup,Vector3(0,0.168,-0.03),0.009,0.061,home.Art.SEA_GLASS)
 pot=Node3D.new();kitchenware.add_child(pot);pot.position=Vector3(0.28,0.957,0.04)
 home.art.cylinder(pot,Vector3.UP*0.085,0.149,0.166,home.Art.ENAMEL)
 home.art.cylinder(pot,Vector3.UP*0.172,0.138,0.014,Color("b67c43"))
 home.art.box(pot,Vector3(-0.19,0.105,0),Vector3(0.15,0.045,0.056),home.Art.WALNUT)
 spoon=Node3D.new();pot.add_child(spoon);spoon.position.y=0.17
 home.art.beam(spoon,Vector3(-0.042,-0.023,0.035),Vector3(-0.145,0.16,0.035),0.011,home.Art.WALNUT)
 cup.hide();pot.hide()

func clear_trip() -> void:
 traveller="";path.clear();returning=false;wait=0;cup.hide();pot.hide()

func sync(current,rescue:Dictionary={},observers:Array=[]) -> void:
 var roster:Array=current.travellers()
 roster.append_array(observers)
 if current!=world:
  end_chat()
  world=current;clear_trip();clock=0;trip=0;exchange=0;reply_at=-1;next_trip=28
  for guest in guests.values():guest.node.free()
  guests.clear()
 if not rescue.is_empty():
  roster.append(current.Service.member("evac-%d"%int(rescue.id),str(rescue.name)+" crew",0))
 var present:Dictionary={}
 var deck=home.studio.mission_deck
 for i in roster.size():
  var entry:Dictionary=roster[i];var id:String=entry.id
  present[id]=true
  var seat:Node3D=deck.rescue_seat if id.begins_with("evac-") else deck.seats[deck.BOARDING_ORDER[i]]
  if not guests.has(id):
   var node:=Aboard.Rider.new();add_child(node)
   Resident.dress(node,entry.model,entry.get("uniform",Color.TRANSPARENT),Resident.PASSENGER_HEIGHT,id,entry.get("wardrobe",""),true)
   var animator:AnimationPlayer=node.find_child("AnimationPlayer",true,false)
   var bubble:=Label3D.new();node.add_child(bubble);bubble.position.y=Resident.PASSENGER_HEIGHT+0.16
   bubble.billboard=BaseMaterial3D.BILLBOARD_ENABLED;bubble.pixel_size=0.0021;bubble.font_size=33;bubble.outline_size=7;bubble.hide()
   guests[id]={"id":id,"node":node,"anim":animator,"bubble":bubble,"label":entry.label,"seat":null,"state":"","speech":0.0}
  var guest:Dictionary=guests[id]
  if guest.seat!=seat:
   if talking_to==id:end_chat()
   if traveller==id:clear_trip()
   guest.seat=seat;seat_guest(guest)
 for id in guests.keys():
  if not present.has(id):
   if talking_to==id:end_chat()
   if traveller==id:clear_trip()
   guests[id].node.free();guests.erase(id)

func seat_guest(g:Dictionary) -> void:
 var node:Node3D=g.node;var seat:Node3D=g.seat
 node.global_transform=seat.global_transform
 var player:AnimationPlayer=g.anim;player.play("SitDown");player.seek(player.get_animation("SitDown").length,true);player.pause()
 var rig:Skeleton3D=node.find_children("*","Skeleton3D",true,false)[0]
 var hips:=rig.find_bone("Hips")
 if hips>=0:
  # In the shared rig trousers end 79–80 mm below the hip, the folded
  # apron extends slightly further. Allow a little compression into the seat.
  var visual:Resident.Citizen=node.get_node("Chubrik")
  var cushion:float=(.079 if visual.look.coat=="garden" else .074)*visual.scale.y
  node.global_position+=seat.to_global(Vector3(0,home.studio.mission_deck.SEAT_TOP+cushion,0.10))-rig.to_global(rig.get_bone_global_pose(hips).origin)
 # The passenger and rescue chairs have different depths.
 # Seat the hips on the cushion and let both ankles clear the upholstered edge.
 var front:float=home.studio.mission_deck.CUSHION_DEPTH*0.5+0.045
 var advance:=0.0
 for bone in ["Foot.L","Foot.R"]:
  var foot_index:=rig.find_bone(bone)
  if foot_index>=0:
   var ankle:=seat.to_local(rig.to_global(rig.get_bone_global_pose(foot_index).origin))
   advance=maxf(advance,front-ankle.z)
 node.global_position+=seat.global_basis.z*advance
 g.state="seated"

func point(v:Vector3) -> Vector2i:return Vector2i(roundi(v.x/CELL),roundi(v.z/CELL))
func foot(p:Vector2i) -> Vector3:return Vector3(p.x*CELL,0,p.y*CELL)

func map_floor() -> void:
 grid.region=Rect2i(-18,-15,39,32);grid.cell_size=Vector2.ONE*CELL
 grid.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES;grid.update()
 var query:=PhysicsShapeQueryParameters3D.new();var shape:=CapsuleShape3D.new()
 shape.radius=0.21;shape.height=1.35;query.shape=shape;query.collision_mask=3
 var space:=get_world_3d().direct_space_state
 for x in range(grid.region.position.x,grid.region.end.x):
  for z in range(grid.region.position.y,grid.region.end.y):
   var p:=Vector2i(x,z);var pos:=foot(p)
   var blocked:bool=not home.Art.inside_hull(Vector2(pos.x,pos.z),0.35) or Vector2(pos.x,pos.z).distance_to(home.Art.LIFT)<1.05
   if not blocked:
    query.transform=Transform3D(Basis.IDENTITY,pos+Vector3.UP*0.74)
    blocked=not space.intersect_shape(query,1).is_empty()
   grid.set_point_solid(p,blocked)
 rebuild_grid=false

func closest_cell(pos:Vector3) -> Vector2i:
 var base:=point(pos);var best:=Vector2i(-100,-100);var dist:=0.8
 for x in range(-3,4):
  for y in range(-3,4):
   var p:=base+Vector2i(x,y)
   if not grid.region.has_point(p) or grid.is_point_solid(p):continue
   var d:=foot(p).distance_to(pos)
   if d<dist:dist=d;best=p
 return best

func aisle(g:Dictionary) -> Vector3:
 var saloon:Node3D=g.seat.get_parent().get_parent()
 var z:=saloon.to_local(g.seat.global_position).z
 return saloon.to_global(Vector3(-1.18,0,signf(z)*0.75))

func destination() -> Vector3:
 if stop=="aquarium":return home.studio.aquarium.to_global(Vector3(-0.80,0,0.98))
 return ShipInterior.galley_frame*Vector3(-0.48 if stop=="water" else 0.38,0,0.85)

func walk(g:Dictionary,start:Vector3,end:Vector3) -> bool:
 if rebuild_grid:map_floor()
 var a:=closest_cell(start);var b:=closest_cell(end)
 if not grid.region.has_point(a) or not grid.region.has_point(b):return false
 var route:=grid.get_id_path(a,b)
 if route.is_empty():return false
 path.clear()
 for p in route:path.append(foot(p))
 g.node.position=start
 g.anim.play("Walk",0.16)
 g.state="walking"
 return true

func begin_trip() -> void:
 var ids:=guests.keys().filter(func(id):return not str(id).begins_with("evac-") and not str(id).begins_with("watch-"))
 if ids.is_empty():next_trip=clock+28;return
 var id:String=ids[trip%ids.size()]
 stop=STOPS[(floori(float(trip)/ids.size())+trip%ids.size())%STOPS.size()];trip+=1
 if stop=="meal" and (world.eaten.has(id) or preload("shore_income/kitchen/hold.gd").waiting(world,id)):stop="water"
 var g:Dictionary=guests[id]
 var start:Vector3=g.node.position
 if not walk(g,aisle(g),destination()):next_trip=clock+14;return
 traveller=id;returning=false
 seat_from=start;seat_to=aisle(g);wait=0
 g.node.position=seat_from;g.state="rising";g.anim.play("StandUp",0.08)

func speak(g:Dictionary,line:String) -> void:
 g.bubble.text=line;g.bubble.show();g.speech=4.0
 Resident.speak(g.node,g.speech)

# Passenger jobs come from the manifest. Multiplayer stations are for real pilots.
func role(id:String) -> Array:
 if id.begins_with("watch-") and home.flight.deeds.watch.job!="":
  var duty=home.flight.deeds.watch
  return [duty.Orders.title(duty.job),duty.Orders.t(duty.order().task)]
 var a=home.flight.avionics
 if id.begins_with("lark/"):
  return [Aboard.t("Survivor"),Aboard.t("They’re expecting us at the clinic on %s. Think you can get us there?")%a.CATALOG[world.Rescue.INFIRMARY].name]
 if id.begins_with("evac-"):
  return [Aboard.t("Survivor"),Aboard.t("When we reach the port, could you open Contacts? That’s how you hand me over to them.")]
 if id.begins_with("drift-rescue/") and world.orbital.ready():
  return [Aboard.t("Survivor"),Aboard.t("If you can dock at %s, we’ll be home. Can you do that for us?")%a.CATALOG[world.orbital.job.port].name]
 if id.begins_with("orchard-field-"):
  if world.expedition.get("phase")=="back":
   return [Aboard.t("Researcher"),Aboard.t("Could you take us back to %s? The sample case comes with us.")%a.CATALOG[world.Trip.LAB].name]
  return [Aboard.t("Researcher"),Aboard.t("We’re headed for the camp on %s. We’ve got some readings to take there.")%a.CATALOG[world.Trip.ISLAND].name]
 if id==world.Ticket.PARTY+"/0":
  return [Aboard.t("Passenger"),Aboard.t("These saplings are for Nila. I’m taking them to her on %s myself.")%a.CATALOG[world.Ticket.ATOLL].name]
 var party:Dictionary=world.guest_parties.get(id.get_slice("/",0),{})
 var ticket:Dictionary=party.get("ticket",{})
 if ticket.has("dest"):
  var place:String=a.CATALOG[int(ticket.dest)].name
  if ticket.get("shift",false):return [Aboard.t("Worker"),Aboard.t("We start our shift at %s. How long till we get there?")%place]
  return [Aboard.t("Passenger"),Aboard.t("You’ll get the fare for all of us when we reach %s.")%place]
 return [Aboard.t("Passenger"),Aboard.t("Want another pilot at the controls with you? Send an invite through Crew.")]

func caption(id:String) -> String:
 if not guests.has(id):return Aboard.t("Talk")
 return role(id)[0]+"  ·  "+Aboard.member(guests[id].label)

func _aboard(id:String,profile:String) -> bool:
 return is_instance_valid(home) and home.passengers==self and home.profile==profile and not home.outside \
  and not home.crew.bridge.guest and home.flight.avionics.world==world and guests.has(id) \
  and is_instance_valid(guests[id].node) and guests[id].node.is_visible_in_tree()

func _finish_chat(_choice:String) -> void:
 var id:=talking_to
 talking_to=""
 if id==traveller and guests.has(id) and is_instance_valid(guests[id].anim):
  var g:Dictionary=guests[id]
  if g.state=="walking":g.anim.play("Walk",0.16)
  elif g.state in ["rising","sitting"]:g.anim.play()

func end_chat() -> void:
 if not talking_to.is_empty() and is_instance_valid(home):home.speech.interrupt()

func chat(g:Dictionary) -> void:
 var id:String=g.id
 if not talking_to.is_empty() or not _aboard(id,home.profile) or not is_same(g,guests[id]):return
 var context:={"state":g.state,"job":g.label.get_slice(" · ",0)}
 if g.state=="aquarium":context.fish=not home.studio.fish.is_empty()
 elif g.state=="seated" and not id.begins_with("lark/") and id!=world.Ticket.PARTY+"/0":
  context.autopilot=home.flight.autopilot and home.flight.autopilot.active()
 var purpose:=role(id)
 var party:Dictionary=world.guest_parties.get(id.get_slice("/",0),{})
 if party.get("ticket",{}).get("shift",false):context.event="shift"
 var options:={"note":purpose[1],"alive":_aboard.bind(id,home.profile),"done":_finish_chat}
 if not Aboard.begin(home,id,Aboard.member(g.label),"passenger",g.node,context,options):return
 talking_to=id
 g.speech=0.;g.bubble.hide();g.node.rest()
 if g.state=="walking":g.anim.play("Idle",0.18)
 elif g.state in ["rising","sitting"]:g.anim.pause()

func nearby(position_on_deck:Vector3) -> String:
 var best:="";var distance:=1.55
 for id:String in guests:
  var g:Dictionary=guests[id]
  var at:Vector3=g.node.position;at.y=0
  var d:=at.distance_to(position_on_deck)
  if d<distance:distance=d;best=id
 return best

func tick(dt:float,flight_time:bool) -> void:
 if guests.is_empty():return
 for g:Dictionary in guests.values():
  if g.speech>0:
   g.speech=maxf(0,g.speech-dt)
   if g.speech==0:g.bubble.hide()
 if flight_time:clock+=dt
 if traveller=="":
  if not flight_time or not talking_to.is_empty():return
  var pair:=guests.values()
  if reply_at>=0 and clock>=reply_at:
   if pair.size()>1:speak(pair[1],["From here you can see the whole cloud bank.","Thanks. I packed a lunch, too."][(exchange-1)%2])
   reply_at=-1
  elif clock>=next_trip and reply_at<0:begin_trip()
  elif pair.size()>1 and reply_at<0 and clock>=14+exchange*42:
   speak(pair[0],["Look at the light outside.","I’m going to get some water in a bit."][exchange%2])
   exchange+=1;reply_at=clock+3.5
  return
 var g:Dictionary=guests[traveller]
 if talking_to==traveller:return
 if g.state in ["rising","sitting"]:
  wait=minf(1.0,wait+dt/1.25)
  g.node.position=seat_from.lerp(seat_to,smoothstep(0,1,wait))
  if g.state=="sitting":g.node.rotation.y=lerp_angle(turn_from,g.seat.global_rotation.y,wait)
  if wait>=1:
   if g.state=="rising":g.anim.play("Walk",0.12);g.state="walking"
   else:seat_guest(g);clear_trip();next_trip=clock+14
  return
 if g.state=="walking":
  if path.is_empty():
   if returning:
    seat_from=g.node.position;turn_from=g.node.rotation.y
    seat_guest(g);seat_to=g.node.position
    g.node.position=seat_from;g.node.rotation.y=turn_from
    g.anim.play("SitDown");g.anim.seek(0,true);g.state="sitting";wait=0;return
   g.state=stop;g.anim.play("Idle",0.15);wait=8
   var focus:Vector3=home.studio.aquarium.position if stop=="aquarium" else ShipInterior.GALLEY_ORIGIN
   var facing:Vector3=focus-g.node.position;g.node.rotation.y=atan2(facing.x,facing.z)
   if stop in ["water","meal"]:
    cup.visible=stop=="water";pot.visible=stop=="meal";stream.visible=cup.visible
    g.anim.play("PickUp",0.2)
   return
  if rebuild_grid:
   # Decoration can close an aisle during a visit. Wait for a clear return path.
   if not walk(g,g.node.position,aisle(g) if returning else destination()):
    g.state="blocked";g.anim.play("Idle");return
  var next:Vector3=path[0];var delta:Vector3=next-g.node.position
  if delta.length()>0.01:g.node.rotation.y=lerp_angle(g.node.rotation.y,atan2(delta.x,delta.z),minf(1,dt*8))
  g.node.position=g.node.position.move_toward(next,dt*0.96)
  if g.node.position.is_equal_approx(next):path.remove_at(0)
  return
 if g.state=="blocked":
  if rebuild_grid:walk(g,g.node.position,aisle(g) if returning else destination())
  return
 wait-=dt
 if g.state=="water":stream.visible=wait>3
 elif g.state=="meal":spoon.rotation.y=sin(wait*2.8)*1.6
 if wait>0:return
 if stop=="meal" and not world.eaten.has(traveller):
  world.eaten[traveller]=true
  if not home.store.save(home.rows):world.eaten.erase(traveller);home.notify(home.store.error)
 cup.hide();pot.hide()
 returning=true
 if not walk(g,g.node.position,aisle(g)):wait=5
