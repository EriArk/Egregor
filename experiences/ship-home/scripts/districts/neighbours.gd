# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Pure scenery, using the same identities, gestures and rigs as the port.
## These residents stay on public decking and never claim a job or a berth.
const Block = preload("block.gd")
const Actor = preload("res://scripts/lantern/performer.gd")
const Resident = preload("res://scripts/port_resident.gd")
const ROLES := {"research":"scholar", "council":"scholar", "nursery":"botany",
 "lodge":"traveller", "homes":"kitchen", "range":"botany", "exchange":"courier"}
const SPEED := .93
const PAUSE := 3.8
var clerk := Actor.new()
var visitor := Node3D.new()
var reader: Actor
var folio: MeshInstance3D
var player: AnimationPlayer
var _path := PackedVector3Array()
var _metres := PackedFloat32Array()
var period: float
var phase: float
var _attendance:=0.
var _focus:=0.
var _turn:=0.
var _tilt:=0.

func populate(block:Block) -> void:
 var s:=block.plan
 clerk.name="Shopkeeper"
 add_child(clerk)
 clerk.transform=block.counter.translated_local(Vector3(-.152,.011,.136))
 var trim:=Color("286169") if s.style=="terrace" else Color("ac582c")
 clerk.dress(s.key+"/counter","Casual_Female","attendant",trim)
 if block.folio:
  reader=Actor.new()
  reader.name="Cartographer"
  add_child(reader)
  reader.transform=s.shelter.translated_local(Vector3(-.275,.338,.060))
  reader.dress(s.key+"/almanac","OldClassy_Male","scholar",Color("8f4346"),true)
  folio=block.folio
 visitor.name="Neighbour"
 add_child(visitor)
 Resident.dress(visitor,"Casual_Male",Color.TRANSPARENT,Resident.PASSENGER_HEIGHT,
  s.key+"/mill",ROLES.get(s.craft,"fitter"))
 player=visitor.find_child("AnimationPlayer",true,false)
 # Connect real public lane centres, including the inclined middle span.
 # Leave a free walking line past the resident on either side.
 for i in range(2,s.route.size()):
  var point:=s.route[i]+Vector3.UP*.003
  if s.layout=="gallery":point.x+=.246
  elif s.layout=="elbow" and i>=5:point.x-=.22
  else:point.z+=.24
  var distance:=0. if _path.is_empty() else _metres[-1]+_path[-1].distance_to(point)
  _path.append(point)
  _metres.append(distance)
 period=_metres[-1]/SPEED+PAUSE
 phase=fposmod(float(s.key.hash())*.0031,period*2.)
 pose(0.)

# Two to five straight spans. Interpolate their actual lengths, avoiding
# a Curve3D orientation bake at almost collinear joints (e.g. 1764/B).
func _along(distance:float) -> Vector3:
 if distance<=0.:return _path[0]
 if distance>=_metres[-1]:return _path[-1]
 var i:=maxi(1,_metres.bsearch(distance))
 var t:=(distance-_metres[i-1])/(_metres[i]-_metres[i-1])
 return _path[i-1].lerp(_path[i],t)

func duty(on:bool) -> void:
 if on==visible:return
 visible=on
 if folio:folio.visible=on
 process_mode=Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED

# A customer in front of the hatch briefly gets the clerk's attention.
# This is a gaze target only. The host still chooses all interactions.
func observe(eye:Vector3) -> void:
 var face:=clerk.to_local(eye)-Vector3.UP*.82
 _focus=(1.-smoothstep(3.4,5.4,face.length()))*smoothstep(.5,1.1,face.z)
 if _focus>0.:
  _turn=clampf(atan2(face.x,face.z),-.58,.58)
  _tilt=clampf(-atan2(face.y,face.z),-.27,.14)

func pose(clock:float,delta:=.033) -> void:
 # Sort the ledger, glancing up between entries. The counter faces +Z.
 var glance:=smoothstep(-.24,.6,sin(clock*.72+clerk.phase))
 _attendance=move_toward(_attendance,_focus,delta*2.34)
 var tilt:=lerpf(.46-.51*glance,_tilt,_attendance)
 var yaw:=lerpf(.21*sin(clock*1.11)*glance,_turn,_attendance)
 clerk.glance(clock,tilt,yaw,.16-.12*maxf(glance,_attendance))
 clerk.hand(false,clerk.transform*Vector3(-.166,.523,.36),-.18)
 clerk.hand(true,clerk.transform*Vector3(.213,.52+.063*glance,.388+.058*sin(clock*5.31)),.16)
 if reader:
  var pause:=smoothstep(.35,.97,sin(clock*.48+reader.phase))
  reader.glance(clock,.56-.69*pause,.35*pause,.112-.12*pause)
  folio.transform=reader.transform.translated_local(Vector3(0.,.226-.037*pause,.243))
  folio.rotate_object_local(Vector3.RIGHT,-.53+.36*pause)
  reader.reach_pair(folio.position+reader.basis.z*.016,.116,.17)
 var t:=fposmod(clock+phase,period*2.)
 var leg:=fmod(t,period)
 var distance:=minf(_metres[-1],leg*SPEED)
 var where:=distance if t<period else _metres[-1]-distance
 var tangent:=_along(where+.32)-_along(where-.32)
 if t>=period:tangent=-tangent
 var turn:=smoothstep(period-1.33,period-.18,leg)
 visitor.position=_along(where)
 visitor.rotation.y=atan2(tangent.x,tangent.z)+PI*turn
 var clip:=&"Walk" if leg<period-PAUSE else &"Idle"
 if player.current_animation!=clip:player.play(clip,.15)
