# SPDX-License-Identifier: GPL-3.0-or-later
extends "../drift_space.gd"
## Use the drift batches and box walls, but cut every opening from the
## actual room graph. The upper starboard bay ends over open hull space.
const Lang=preload("../game_language.gd")
const PINE=Color("165552")
const HONEY=Color("e69335")
const BONE=Color("f3e1b9")
const SOOT=Color("141d25")
const RED=Color("ff5434")
const STRIP=Color("fff3cc")
var strips:MultiMeshInstance3D
var lights:Array[OmniLight3D]=[]
var circuit:=-1

func finish() -> void:
 var box:=BoxMesh.new()
 var pipe:=CylinderMesh.new()
 pipe.radial_segments=10;pipe.rings=0;pipe.top_radius=.5;pipe.bottom_radius=.5;pipe.height=1.
 for key:Array in batches:
  var paint:Color=key[0]
  var mat:Material
  if key[1]:mat=art.material(paint,true)
  else:
   var plate:=ShaderMaterial.new()
   plate.shader=preload("res://shaders/drift_plating.gdshader")
   plate.set_shader_parameter("grain",Eddies.texture())
   plate.set_shader_parameter("paint",paint)
   mat=plate
  instances(pipe if key[2] else box,batches[key],mat)
  if paint==STRIP:strips=get_child(-1) as MultiMeshInstance3D
 batches.clear()

func power(on:bool) -> void:
 if circuit==int(on):return
 circuit=int(on)
 strips.material_override=art.material(STRIP if on else RED,true)
 for lamp in lights:
  lamp.light_color=STRIP if on else RED
  lamp.light_energy=1.15 if on else .55

func sign_at(source:String,pos:Vector3,yaw:float,width:float,tone:Color) -> void:
 var plate:=Label3D.new()
 plate.text=Lang.t(source,"siskin-hull")
 plate.font=Lang.font_for(Lang.current())
 plate.font_size=80;plate.outline_size=0;plate.double_sided=false
 var span:=plate.font.get_string_size(plate.text,HORIZONTAL_ALIGNMENT_LEFT,-1,80).x
 plate.pixel_size=minf(width/maxf(1.,span),.019 if source=="Siskin" else .0048)
 plate.modulate=tone;plate.position=pos;plate.rotation.y=yaw
 plate.visibility_range_end=220. if source=="Siskin" else 40.
 add_child(plate)

func guard(at:Vector3,size:Vector3,angles:=Vector3.ZERO) -> void:
 if not solid:return
 var shape:=CollisionShape3D.new()
 var box:=BoxShape3D.new();box.size=size
 shape.position=at;shape.rotation=angles;shape.shape=box;solid.add_child(shape)

func cable(a:Vector3,b:Vector3,diameter:float,paint:Color) -> void:
 var axis:=Quaternion(Vector3.UP,a.direction_to(b))
 part((a+b)*.5,Vector3(diameter,a.distance_to(b)+.04,diameter),paint,false,axis.get_euler(),true)

func decks(damaged:bool) -> void:
 for cell:Vector3i in plan.rooms:
  var pos:=G.ENTRY+Vector3(cell)*G.STEP
  for d:Vector3i in G.DIRECTIONS:
   var shared:bool=plan.rooms.has(cell+d)
   if shared and d in [Vector3i.RIGHT,Vector3i.BACK,Vector3i.DOWN]:continue
   var hatch:=cell==Vector3i.ZERO and d==Vector3i.BACK
   var opened:=hatch or G.linked(plan.rooms,cell,d)
   var at:=pos+Vector3(d)*G.STEP*.5
   if d.y!=0:deck_plate(at,opened)
   elif opened:portal(at,Vector3(d))
   else:wall(at,Vector3(10,6,10)-Vector3(d).abs()*9.76,PINE)
  cabin(cell,pos)
  if cell.x!=0:equipment(pos,cell)
  if damaged and cell==Vector3i(0,0,-2):loose_wires(pos)
 for y in 2:
  var lamp:=OmniLight3D.new()
  lamp.position=G.ENTRY+Vector3(0,6.*y+1.,-10.)
  lamp.omni_range=15.;lamp.omni_attenuation=.8
  add_child(lamp);lights.append(lamp)

func deck_plate(at:Vector3,opened:bool) -> void:
 if not opened:
  wall(at,Vector3(10,.24,10),IRON)
  return
 # Clear 5.6 m square through both decks. No grating under the upper shaft.
 for side:int in [-1,1]:
  wall(at+Vector3(3.9*side,0,0),Vector3(2.2,.24,10),PINE)
  wall(at+Vector3(0,0,3.9*side),Vector3(5.6,.24,2.2),PINE)
  for axis:Vector3 in [Vector3.RIGHT,Vector3.BACK]:
   var p:=at+axis*side*2.94
   var along:=axis.cross(Vector3.UP).abs()
   part(p,axis*.22+along*5.6+Vector3.UP*.36,HONEY)
   part(p-axis*side*.13,axis*.06+along*4.6+Vector3.UP*.2,MINT,true)

func portal(at:Vector3,normal:Vector3) -> void:
 var depth:=normal.abs()
 var along:=normal.cross(Vector3.UP).abs()
 for side:int in [-1,1]:
  var rim:=at+along*side*2.91
  wall(at+along*side*3.9,along*2.2+Vector3.UP*6.+depth*.42,PINE)
  wall(at+Vector3.UP*side*2.7,along*5.6+Vector3.UP*.6+depth*.42,IRON)
  part(rim,along*.22+depth*.54+Vector3.UP*4.8,BONE)
  part(rim+along*.28*side,along*.14+depth*.52+Vector3.UP*4.1,STRIP,true)
  for high:int in [-1,1]:
   part(rim+Vector3.UP*high*2.2,along*.66+depth*.59+Vector3.UP*.42,HONEY)
   for i in 3:
    part(rim+along*.69*side+Vector3.UP*high*(1.25+.28*i),along*.46+depth*.46+Vector3.UP*.12,HONEY)

func cabin(cell:Vector3i,pos:Vector3) -> void:
 var shaft:bool=plan.rooms[cell]=="Shaft"
 var tone:=BONE if cell.y else HONEY
 for side:int in [-1,1]:
  # Conduits and sloping coves stay outside the shaft, even overhead.
  var rail:=pos+Vector3(3.89*side,2.54,0)
  part(rail,Vector3(1.31,.38,9.54),tone,false,Vector3(0,0,-side*.33))
  part(rail+Vector3(-.34*side,-.18,0),Vector3(.2,.09,7.9),STRIP,true)
  part(rail+Vector3(-.85*side,.07,0),Vector3(.28,9.6,.28),PINE,false,Vector3(PI*.5,0,0),true)
  for end:int in [-1,1]:
   var post:=pos+Vector3(4.41*side,0,4.41*end)
   part(post,Vector3(.57,5.72,.57),IRON)
   part(post+Vector3(-.32*side,0,-.32*end),Vector3(.22,4.95,.22),tone)
  if not shaft:
   part(pos+Vector3(side*1.69,-2.84,0),Vector3(.095,.055,9.5),MINT,true)
   for i in 5:
    part(pos+Vector3(.8*side,-2.84,i*1.84-3.68),Vector3(1.52,.06,1.77),PINE)
 for d:Vector3i in [Vector3i.LEFT,Vector3i.RIGHT,Vector3i.BACK,Vector3i.FORWARD]:
  var n:=Vector3(d)
  var across:=n.cross(Vector3.UP).abs()
  var yaw:=atan2(-n.x,-n.z)
  var gate:=pos+n*4.74+Vector3.UP*2.62
  if G.linked(plan.rooms,cell,d) or (cell==Vector3i.ZERO and d==Vector3i.BACK):
   var homeward:bool=cell+d==plan.route[cell] or not plan.rooms.has(cell+d)
   if homeward:
    # The two mint bars always mark the door towards the airlock.
    for side:int in [-1,1]:
     part(gate+across*side*2.16,across*.86+Vector3.UP*.12+n.abs()*.07,MINT,true)
   var dest:String=plan.rooms.get(cell+d,"Exit")
   if not homeward or dest in ["Airlock","Exit"]:
    sign_at(dest,gate-n*.035,yaw,3.3,MINT if homeward else BONE)
   continue
  # Keep the entire central face clear for the EVA fixtures, including
  # the separate tender switch at x=+2.4 in the medbay.
  for side:int in [-1,1]:
   var strip:=pos+n*4.79+Vector3.UP*side*2.39
   part(strip,across*9.25+Vector3.UP*.53+n.abs()*.19,tone)
   part(strip-Vector3.UP*side*.34,across*8.7+Vector3.UP*.09+n.abs()*.17,IRON)
  if d.z!=0:continue
  for i in 4:
   var lining:=pos+n*4.78+across*(i*2.22-3.33)
   part(lining,across*2.12+Vector3.UP*3.83+n.abs()*.24,BONE if cell.y else IRON)
   part(lining-n*.14+Vector3.UP*1.23,across*1.92+Vector3.UP*.25+n.abs()*.1,tone)
 if shaft:
  for side:int in [-1,1]:
   for j in 3:
    var rung:=pos+Vector3(3.24*side,(2.56-.45*j)*(-1 if cell.y else 1),-3.25)
    part(rung,Vector3(.17,.1,.55),MINT,true,Vector3(0,side*.78,0))
 if cell==Vector3i.UP:
  part(pos+Vector3(0,.4,4.68),Vector3(8.6,2.45,.21),SOOT)
  for i in 3:
   part(pos+Vector3((i-1)*2.76,.46,4.55),Vector3(2.62,1.96,.14),PINE)
   part(pos+Vector3((i-1)*2.76,1.28,4.45),Vector3(2.52,.07,.08),STRIP,true)

func equipment(pos:Vector3,cell:Vector3i) -> void:
 var side:=cell.x
 var rack:=pos+Vector3(side*4.07,0,.3)
 guard(rack,Vector3(1.38,4.35,6.7))
 if cell.y==1:
  # Stowed stretchers with green webbing and a first-aid cross.
  for i in 3:
   var bunk:=rack+Vector3(0,-1.65+i*1.22,0)
   part(bunk,Vector3(1.4,.36,6.45),BONE)
   for end:int in [-1,1]:
    part(bunk+Vector3(0,0,end*2.25),Vector3(1.46,.39,.37),PINE)
  var badge:=rack+Vector3(-.59,1.55,0)
  part(badge,Vector3(.18,1.35,1.35),PINE)
  part(badge+Vector3.LEFT*.1,Vector3(.08,1.,.32),MINT,true)
  part(badge+Vector3.LEFT*.1,Vector3(.08,.32,1.),MINT,true)
 elif side>0:
  for i in 4:
   var bank:=rack+Vector3(0,0,i*1.57-2.35)
   part(bank,Vector3(1.26,4.36,1.26),BONE,false,Vector3.ZERO,true)
   for end:int in [-1,1]:
    part(bank+Vector3.UP*end*1.53,Vector3(1.33,.39,1.33),PINE,false,Vector3.ZERO,true)
 else:
  part(rack,Vector3(1.23,4.36,6.7),IRON)
  for i in 7:
   var bar:=rack+Vector3(.64,0,i*.91-2.73)
   part(bar,Vector3(.19,3.67,.37),HONEY)
   for end:int in [-1,1]:
    part(bar+Vector3.UP*end*1.26,Vector3(.23,.46,.53),BONE)

func loose_wires(pos:Vector3) -> void:
 for i in 4:
  var start:=pos+Vector3(-4.41+.29*i,2.53,-3.94)
  var kink:=start+Vector3(.25,-.82-.31*i,.43)
  var tip:=kink+Vector3(-.32,-.44-.25*i,-.17)
  cable(start,kink,.13,SOOT);cable(kink,tip,.12,HONEY if i==2 else SOOT)
  part(tip,Vector3(.14,.18,.14),RED,true)
