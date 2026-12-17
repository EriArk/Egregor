# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One closed walk per neighbour. Leaving/returning home always happens at
## the first waypoint. A change of shift cannot strand a person on a bridge.
const Plan=preload("res://scripts/atoll_plan.gd")
const Resident=preload("res://scripts/port_resident.gd")
const U:=Vector3.UP
const CAST:=["Casual_Female","OldClassy_Male","Kimono_Female"]
var surface:Callable
var title:String
var model:String
var uniform:Color
var path:Array
var phases:=PackedFloat32Array()
var period:=0.
var offset:float
var shift:Vector2
var activity:=""
var courier:=false
var basket:Node3D
var animator:AnimationPlayer
var display:Node3D
var paused_at:=-1.
var delay:=0.
var visitor:=Vector3.ZERO
var route_time:=0.
var carrying:=false

func setup(node:Node3D,id:int,nickname:String,tint:String,working:Vector2,route:Array,delivery:=false) -> void:
 node.add_child(self);visible=false
 model=CAST[id%CAST.size()];uniform=Color(tint)
 title=nickname;path=route;shift=working;courier=delivery
 var pace:=1.05+.114*(id%4)
 for i in path.size():
  var p:Vector2=path[i][0]
  var q:Vector2=path[(i+1)%path.size()][0]
  phases.append(period)
  period+=path[i][1]+p.distance_to(q)/pace
 offset=fposmod(id*21.17+3.62,period)

func load_actor(art:ShipInterior) -> void:
 display=Node3D.new();add_child(display)
 Resident.dress(display,model,uniform,Resident.PASSENGER_HEIGHT)
 animator=find_child("AnimationPlayer",true,false)
 for clip in ["Walk","Walk_Carry"]:animator.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
 if not courier:return
 basket=Node3D.new();display.add_child(basket)
 basket.position=Vector3(0,Resident.PASSENGER_HEIGHT*.52,.266)
 art.box(basket,Vector3.ZERO,Vector3(.493,.22,.304),Color("ba7144"))
 art.box(basket,U*.084,Vector3(.509,.044,.329),Color("ffe1a2"))
 for i in 3:
  art.box(basket,Vector3(.139*(i-1),.135,0),Vector3(.106,.076,.19),Color("efb158"))

func operating(hour:float) -> bool:
 if shift.x<shift.y:return hour>=shift.x and hour<shift.y
 return hour>=shift.x or hour<shift.y

func speak(at:Vector3) -> void:
 visitor=at;paused_at=route_time

func step(clock:float,climate,art:ShipInterior) -> void:
 var t:=clock+offset-delay
 var elapsed:=fposmod(t,period)
 if paused_at>=0 and t<paused_at:paused_at=-1.
 if paused_at>=0:
  if t-paused_at<3.6:
   var look:=visitor-position
   rotation.y=atan2(look.x,look.z)
   if animator.current_animation!="Idle":animator.play("Idle",.14)
   return
  delay+=3.6;t-=3.6;paused_at=-1.;elapsed=fposmod(t,period)
 route_time=t
 # An entire outing belongs to the shift in which it started.
 visible=operating(climate.hour(clock-elapsed))
 if not visible:
  if animator:animator.active=false
  return
 if not animator:load_actor(art)
 var i:=maxi(0,phases.bsearch(elapsed,false)-1)
 var entry:Array=path[i]
 var start:Vector2=entry[0]
 var finish:Vector2=path[(i+1)%path.size()][0]
 var age:float=elapsed-phases[i]
 var until:float=period if i+1==path.size() else phases[i+1]
 var walk:bool=age>=entry[1]
 var along:=clampf((age-float(entry[1]))/maxf(.001,until-phases[i]-float(entry[1])),0.,1.)
 var point:=start.lerp(finish,along)
 position=surface.call(point) if surface.is_valid() else Plan.foot(point.x,point.y)
 Resident.update_pose(display,animator)
 rotation.y=atan2(finish.x-start.x,finish.y-start.y) if walk else float(entry[2])
 activity="Walking" if walk else entry[3]
 if courier:
  # Pickup and drop-off are the two scheduled stops. The basket is a
  # visual record of this route, not a withdrawal from the cargo ledger.
  carrying=(i==1 and walk) or i in [2,3] or (i==4 and not walk)
  basket.visible=carrying
  if carrying:activity="Taking bread to the cafe"
 var clip:=("Walk_Carry" if carrying else "Walk") if walk else "Idle"
 if animator.current_animation!=clip:animator.play(clip,.136)

func greeting(shortage:bool) -> String:
 if shortage:return "The bakehouse needs lab supplies. The counter shows what's ready."
 if courier:return "I take fresh loaves over the high bridge to the cafe."
 match activity:
  "Watching boats":return "The best view of the lagoon is from the bridge over there."
  "At the bakery":return "You can collect the bakery's shipments right at the striped window."
  "On the square":return "Our clock keeps island time. Look up for the hour."
  "Meeting friends":return "The cafe keeps a seat by the canal for passing pilots."
  _:return "Follow the waterfront from the bakery to the clock and back across the canal."
