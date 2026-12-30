# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Wall units face +Z. The service contact is at the local origin of each
## unit, just forward of its collision box. Leave all access lanes clear.
const L=preload("../game_language.gd")
const Fittings=preload("rescue_fittings.gd")
const INK:=Color("102433")
const FRAME:=Color("496575")
const IVORY:=Color("d4e0cd")
const BRASS:=Color("e2984c")
const FIRE:=Color("ff5134")
const GOLD:=Color("ffcc66")
const BLUE:=Color("71dfff")
const LIVE:=Color("6ff7cd")
var lamps:Array[OmniLight3D]=[]
var markers:Array[Node3D]=[]
var arcs:Array[Node3D]=[]
var lever:Node3D
var jumper:Node3D
var playback:Node3D
var pod:Node3D
var inspected:Node3D
var current:=-1
var fittings:=Fittings.new()

func branch(parent:Node3D,at:=Vector3.ZERO) -> Node3D:
 var node:=Node3D.new();parent.add_child(node);node.position=at
 return node

func install(art,at:Vector3,slot:int,title:String) -> void:
 var unit:=branch(self,at)
 var frame:=branch(unit)
 var half:=Vector2(.94,1.61) if slot==4 else Vector2(.78,.64) if slot==5 else Vector2(1.1,.72)
 var size_m:=Vector3(half.x*2.,half.y*2.,.52)
 var back:=Vector3(0,0,-.38)
 var wall:=StaticBody3D.new();wall.collision_layer=32;wall.collision_mask=0
 var bounds:=BoxShape3D.new();bounds.size=size_m
 var guard:=CollisionShape3D.new();guard.shape=bounds
 unit.add_child(wall);wall.position=back;wall.add_child(guard)
 # Recess only the artwork. The guard and the EVA target keep their original depth.
 if slot==2 or slot==4:
  art.box(frame,Vector3(0,0,-.6),Vector3(size_m.x,size_m.y,.08),FRAME)
  art.box(frame,Vector3(0,0,-.54),Vector3(size_m.x-.16,size_m.y-.16,.06),INK)
  for side:int in [-1,1]:
   art.box(frame,Vector3(side*(half.x-.06),0,-.34),Vector3(.12,size_m.y,.46),FRAME)
   art.box(frame,Vector3(0,side*(half.y-.06),-.34),Vector3(size_m.x,.12,.46),FRAME)
 else:
  art.box(frame,back,size_m,FRAME)
  art.box(frame,Vector3(0,0,-.13),Vector3(size_m.x-.16,size_m.y-.16,.06),INK)
 for side:int in [-1,1]:
  art.box(frame,Vector3(side*(half.x-.06),0,-.1),Vector3(.1,size_m.y,.13),IVORY)
  for end:int in [-1,1]:
   art.box(frame,Vector3(side*(half.x-.06),end*(half.y-.15),-.024),Vector3(.066,.14,.03),BRASS)
 var plate:=Label3D.new()
 plate.text=title;plate.font=L.font_for(L.current());plate.font_size=64
 var span:=plate.font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x
 plate.pixel_size=minf(.004,2.*half.x/maxf(1.,span))
 plate.position=Vector3(0,half.y+.23,-.08);plate.modulate=BLUE if slot==5 else IVORY
 plate.outline_size=5;plate.double_sided=false;plate.visibility_range_end=24.
 unit.add_child(plate)
 var marker:=branch(unit,Vector3(0,-half.y-.17,0))
 for side:int in [-1,1]:
  art.box(marker,Vector3(.13*side,0,0),Vector3(.32,.075,.055),BLUE if slot==5 else GOLD,false,true).rotation.z=-side*.58
 markers.append(marker)
 var lamp:=OmniLight3D.new();unit.add_child(lamp);lamps.append(lamp)
 lamp.position=Vector3(0,.23,.68);lamp.omni_range=3.7;lamp.omni_attenuation=1.35
 lamp.shadow_enabled=false;lamp.distance_fade_enabled=true;lamp.distance_fade_begin=16.
 match slot:
  0:burnt(art,frame,unit)
  1:breaker(art,frame,unit)
  2:battery(art,frame,unit)
  3:recorder(art,frame,unit)
  4:cradle(art,frame,unit)
  5:radio(art,frame)
 art.batch_static(frame)

func burnt(art,frame:Node3D,unit:Node3D) -> void:
 for i in 7:
  var x:=(i-3)*.255
  var length_m:=.49+.44*absf(sin(i*1.76))
  var centre:=Vector3(x,.47-length_m*.5,-.048)
  art.box(frame,centre,Vector3(.16,length_m,.09),Color("5b3930") if i%2 else BRASS).rotation.z=.1*cos(i)
  art.box(frame,centre-Vector3.UP*length_m*.43,Vector3(.17,.18,.13),Color("261e27")).rotation.z=.23*i
 inspected=art.box(unit,Vector3(0,-.56,-.04),Vector3(1.66,.05,.04),GOLD,false,true)
 overload(art,unit)

func overload(art,unit:Node3D) -> void:
 var arc:=branch(unit,Vector3(0,0,.12));arcs.append(arc)
 var tip:=Vector3(-.57,0,0)
 for i in 6:
  var next:=Vector3(-.57+(i+1)*.19,[.07,-.13,.22,-.09,.11,0.][i],.02*sin(i))
  art.beam(arc,tip,next,.045,FIRE,true)
  art.beam(arc,tip+Vector3.BACK*.037,next+Vector3.BACK*.037,.018,GOLD,true)
  tip=next
 art.batch_static(arc)

func breaker(art,frame:Node3D,unit:Node3D) -> void:
 lever=branch(unit)
 for side:int in [-1,1]:
  var x:=side*.48
  art.box(frame,Vector3(x,0,-.055),Vector3(.21,1.07,.08),FRAME)
  art.box(frame,Vector3(x,.48,0),Vector3(.19,.08,.035),FIRE,false,true)
  art.box(frame,Vector3(x,-.48,0),Vector3(.19,.08,.035),LIVE,false,true)
  art.box(lever,Vector3(x,0,0),Vector3(.126,.31,.15),IVORY)
 art.box(lever,Vector3(0,0,.098),Vector3(1.34,.18,.15),BRASS)
 for i in 5:art.box(lever,Vector3(.16*(i-2),0,.17),Vector3(.085,.17,.03),INK).rotation.z=-.26
 art.batch_static(lever)

func battery(art,frame:Node3D,unit:Node3D) -> void:
 jumper=branch(unit)
 fittings.battery(frame,jumper)
 overload(art,unit)

func recorder(art,frame:Node3D,unit:Node3D) -> void:
 playback=branch(unit)
 for i in 21:
  var x:=(i-10)*.085
  var height:=.09+.72*absf(cos(i*2.)*sin(i*.65))
  art.box(frame,Vector3(x,0,-.05),Vector3(.046,height,.04),BLUE,false,true)
 art.box(playback,Vector3.ZERO,Vector3(.034,1.,.04),GOLD,false,true)

func cradle(art,frame:Node3D,unit:Node3D) -> void:
 pod=branch(unit)
 for side:int in [-1,1]:
  art.box(frame,Vector3(side*.4,1.17,-.14),Vector3(.52,.036,.12),BLUE,false,true)
 fittings.cradle(frame,pod,branch(unit))

func radio(art,frame:Node3D) -> void:
 art.box(frame,Vector3(0,-.19,-.015),Vector3(.092,.41,.06),BLUE,false,true)
 art.box(frame,Vector3.ZERO,Vector3(.15,.15,.11),BLUE,false,true).rotation.z=PI*.25
 for side:int in [-1,1]:
  for r:float in [.27,.48]:
   for i in 6:
    var a:=(i-3)*.29
    art.beam(frame,Vector3(side*cos(a),sin(a),0)*r,Vector3(side*cos(a+.29),sin(a+.29),0)*r,.026,BLUE,true)

func sync(index:int,empty:bool,recorded:bool,clock:float) -> void:
 var pulse:=.5+.5*sin(clock*5.)
 inspected.visible=index>0
 pod.visible=not empty
 fittings.sync(empty,clock)
 playback.visible=recorded;playback.position.x=.83*sin(clock*2.)
 jumper.visible=index>=3
 if current!=index:
  var y:=-.32 if index>=2 else .32
  if current<0:lever.position.y=y
  else:create_tween().tween_property(lever,"position:y",y,.24).set_trans(Tween.TRANS_SINE)
  current=index
 for arc in arcs:
  arc.visible=index<2
  arc.scale.y=.58+.64*pulse
 for slot in lamps.size():
  var hot:bool=index<2 and slot in [0,2]
  var light:=lamps[slot]
  light.light_color=FIRE if hot else (LIVE if slot<index else IVORY)
  light.light_energy=.67+pulse*1.34 if hot else .56
  markers[slot].hide()

func highlight(slot:int,both:bool,clock:float) -> void:
 for i in markers.size():
  if i!=slot and not (both and i==5):continue
  var marker:=markers[i]
  marker.show();marker.scale=Vector3.ONE*(1.+.17*sin(clock*4.))
  if i==0:continue
  lamps[i].light_color=BLUE if i==5 else GOLD
  lamps[i].light_energy=1.22
