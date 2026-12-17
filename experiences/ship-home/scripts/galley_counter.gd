# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The cooking camera looks at the actual countertop in this world.
## The player cooks in the same millimetre coordinates as the recipe's plate.
const Food=preload("galley_food.gd")
const BOARD:=Vector3(.06,.966,.347)
const RING:=Vector3(.15,.96,0)
const DISTANCE:=635.
const TILT:=-1.07
const LIQUID={"broth":"c77c28","batter":"f6dca4","egg":"f4be38","milk":"fff8de","stock":"db7631","dashi":"bd9248","soy":"71442f"}
const CUT={"cucumber":"9bc85f","onion":"e8dcee","tomato":"f75536","scallion":"6aba53","steak":"bd6752","tofu":"fff5dc","tamago":"ffca42","lettuce":"9ece40","garlic":"fff3cd"}
var g
var food:=Food.new()
var eye:=Camera3D.new()
var previous:Camera3D
var station:=false
var bench:Node3D
var tool:Node3D
var active:Node3D
var stream:MeshInstance3D
var liquid:MeshInstance3D
var stove:MeshInstance3D
var surface:=0.
var count:=-1
var pieces:Node3D
var strike:=-1.
var servings:Array[Node3D]=[]
var before_walker:=true
var before_gear:=true
var local_key:=""
var hot:=false

func start(kitchen):
 g=kitchen
 var ship=g.ship
 station=ship.outside and ship.flight.station_rooms.has(0) and ship.flight.station_rooms[0].concourse!=null
 if station:
  var room=ship.flight.station_rooms[0]
  room.add_child(self)
  transform=Transform3D(Basis(Vector3.UP,PI),room.concourse.STOVE+Vector3(.19,.045,0))
 else:
  ship.cabin.add_child(self);transform=ShipInterior.galley_frame
  ship.galley_knife.hide()
  before_gear=ship.passengers.kitchenware.visible
  ship.passengers.kitchenware.hide()
 before_walker=ship.walker.visible;ship.walker.hide()
 previous=get_viewport().get_camera_3d()
 add_child(eye);ship.Exterior.configure_camera(eye,not station)
 var optics:=CameraAttributesPractical.new()
 optics.exposure_multiplier=.78 if station else .64
 eye.attributes=optics
 eye.near=.012;eye.fov=rad_to_deg(2.*atan(270./DISTANCE))
 eye.make_current()
 get_viewport().disable_3d=false
 var lamp:=OmniLight3D.new();add_child(lamp)
 lamp.position=Vector3(-.18,.51,.2) if station else Vector3(-.14,1.437,.422)
 lamp.light_color=Color("ffebcf");lamp.light_energy=.21;lamp.omni_range=1.03
 lamp.omni_attenuation=.65;lamp.shadow_enabled=false
 get_viewport().size_changed.connect(frame)

func finish():
 if not station:
  g.ship.galley_knife.show()
  g.ship.passengers.kitchenware.visible=before_gear
 g.ship.walker.visible=before_walker
 if eye.current and is_instance_valid(previous):previous.make_current()
 hide();queue_free()

func frame():
 if not is_instance_valid(bench):return
 var size:=get_viewport().get_visible_rect().size
 var height:=maxf(540.,size.y*960./maxf(size.x,1.))
 eye.fov=rad_to_deg(2.*atan(height*.5/DISTANCE))
 eye.basis=Basis(Vector3.RIGHT,TILT)
 eye.position=bench.position+Vector3.UP*surface*.001+eye.basis*Vector3(167,-4,DISTANCE)*.001

# Project screen offsets onto the surface, so the cursor lands directly
# under the pointer even near the far side of a tilted bowl.
func on_plate(offset:Vector2)->Vector3:
 var z:=offset.y/(-sin(TILT)+offset.y*cos(TILT)/DISTANCE)
 var x:=offset.x+(167.-offset.x)*z*cos(TILT)/DISTANCE
 return Vector3(x,surface,z)

func stage():
 if bench:bench.free()
 tool=null;active=null;stove=null;count=-1;strike=-1.;surface=0.
 servings.clear()
 local_key=g.special[0] if g.local else ""
 var op:Dictionary=g.action
 var kind:String=op.get("vessel","bowl")
 hot=g.step in [g.Step.FRY,g.Step.BOIL] or (g.step in [g.Step.POUR,g.Step.STIR] and kind in ["pot","pan"])
 var at:=RING if hot else BOARD
 if station:at=Vector3(.59,.189,0) if hot else Vector3(0,.032,0)
 bench=food.group(self,at);bench.scale=Vector3.ONE*.001
 if station and not hot:
  food.box(bench,Vector3.DOWN*16,Vector3(480,32,362),Color("b58d67"))
 if hot:
  stove=food.band(bench,Vector3.UP*3,141,3,Food.COPPER)
 if g.step in [g.Step.RESULT,g.Step.PLATE]:plating()
 elif g.step==g.Step.CUT:cutting(op.ing)
 elif g.step==g.Step.FRY:frying(op.item)
 elif g.step==g.Step.SALT:seasoning(op.spice)
 else:mixing(kind,op)
 frame();update_food()

func plating():
 var id:String=g.recipe.id
 var soup:=id in ["ramen","miso","tomato_soup"]
 var deep:=soup or id=="salad"
 var base:=food.vessel(bench,"bowl" if deep else "plate")
 surface=base-14. if deep else 8.
 if soup:
  var colour:=Color({"ramen":"ae5424","miso":"c38e52","tomato_soup":"cf3720"}[id])
  food.disk(bench,Vector3.UP*(surface-4),113,8,colour)
  for i in 10:
   food.disk(bench,Vector3(96*cos(i*2.4),surface,94*sin(i*2.4)),2+i%4,1,Food.GOLD)
 if id=="salad":surface=48.
 for item in g.recipe.items:
  var garnish:=food.garnish(bench,item[0],local_key)
  servings.append(garnish)
  var at:=Vector2(item[1],item[2])
  if g.step==g.Step.RESULT and servings.size()<=g.placed.size():
   at=serving_point(servings.size()-1)
  garnish.position=on_plate(at)

func serving_point(i:int)->Vector2:
 # Keep a poorly placed topping inside the bowl. Score the original input.
 var item:Array=g.recipe.items[i]
 var target:=Vector2(item[1],item[2])
 return target+(g.placed[i]-target).limit_length(24.)

func arrange():
 if g.step==g.Step.RESULT:return
 for i in servings.size():
  var piece:=servings[i]
  piece.visible=i<=g.placed.size()
  if i<g.placed.size():piece.position=on_plate(serving_point(i))
  elif i==g.placed.size():
   var y:float=maxf(surface+8.,23.)+2.*sin(g.stage_time*3.)
   y=lerpf(y,94.,smoothstep(64.,124.,g.cursor.length()))
   piece.position=on_plate(g.cursor)
   piece.position.y=y

func cutting(ing:String):
 surface=25.
 tool=food.group(bench)
 # Narrow bevel at the edge, brass bolster, pinned walnut handle.
 food.box(tool,Vector3(0,22,0),Vector3(4,41,165),Food.STEEL)
 food.box(tool,Vector3(0,3,0),Vector3(3,6,165),Food.GLAZE)
 food.box(tool,Vector3(0,33,82),Vector3(20,24,17),Food.GOLD)
 food.disk(tool,Vector3(0,34,135),12,101,Color("643428")).rotation.x=PI*.5
 for z in [104,157]:food.disk(tool,Vector3(0,46,z),3,2,Food.GOLD)
 tool.rotation.z=-.66
 pieces=food.group(bench)
 active=food.group(pieces)
 var color:=Color(CUT[ing])
 if ing=="steak" and local_key=="fillet":color=Color("f29761")
 if ing in ["steak","tamago","tofu"]:
  food.box(active,Vector3(0,19,0),Vector3(259,38,74),color)
  for i in 10:
   food.box(active,Vector3(i*25-110,39,0),Vector3(4,2,66),Food.RICE if local_key=="fillet" else color.darkened(.26)).rotation.y=.22
 elif ing in ["tomato","onion","garlic","lettuce"]:
  var n:=3 if ing in ["tomato","onion"] else 6
  for i in n:
   var p:=Vector3((i-(n-1)*.5)*260/n,30,0)
   if ing=="lettuce":food.herb(active,p-Vector3.UP*14)
   else:
    food.oval(active,p,Vector3(262./n,60,76),color)
    if ing=="tomato":food.herb(active,p+Vector3.UP*28,5)
    else:food.band(active,p+Vector3.UP*28,9,2,Food.RICE)
 else:
  slice_stalks(ing=="cucumber")

func slice_stalks(cucumber:bool):
 active.free();active=food.group(pieces)
 var ends:Array[float]=g.marks.duplicate()
 ends.sort();ends.append(1.)
 var prev:=0.
 var r:=32 if cucumber else 11
 for mark in ends:
  var width:=maxf(1.,(mark-prev)*260.-2.)
  var x:float=(mark+prev-1.)*130
  for j in (1 if cucumber else 3):
   var p:=Vector3(x,r,0 if cucumber else (j-1)*23)
   food.disk(active,p,r,width,Color("398338") if cucumber else Color("83b95a")).rotation.z=PI*.5
   for s in [-1,1]:
    food.disk(active,p+Vector3.RIGHT*(s*width*.5),r*.89,.6,Color("c6e887")).rotation.z=PI*.5
   if cucumber:
    for i in range(-2,3):
     var angle:=i*.53
     food.box(active,p+Vector3(0,r*cos(angle),r*sin(angle)),Vector3(width,2,2),Color("86b747"))
  prev=mark

func frying(item:String):
 food.vessel(bench,"pan")
 surface=27.
 active=food.group(bench)
 match item:
  "steak":liquid=food.protein(active,local_key=="fillet",false)
  "tamago":
   liquid=food.disk(active,Vector3.ZERO,99,13,Food.YOLK)
   food.oval(active,Vector3(12,9,-17),Vector3(78,7,58),Food.MILK)
  "pancake":
   liquid=food.disk(active,Vector3.ZERO,87,16,Food.RICE)
   food.band(active,Vector3.UP*7,78,4,Food.GOLD)
  _:
   for i in 16:
    var p:=Vector3(73*cos(i*2.23),0,73*sin(i*3.4))
    liquid=food.oval(active,p,Vector3(28,12,19),Food.RICE)
    liquid.rotation.y=i*.91
 # Browning only changes this pan, never the cached material for other meals.
 liquid.material_override=liquid.material_override.duplicate()
 for child in active.get_children():
  if item in ["onion","garlic"]:child.material_override=liquid.material_override

func seasoning(spice:String):
 surface=33.
 if g.recipe.id=="steak":food.protein(bench,local_key=="fillet",false)
 else:
  food.vessel(bench,"bowl");surface=64.
  if g.recipe.id=="salad":food.garnish(bench,"lettuce","").position.y=46
  else:food.disk(bench,Vector3.UP*56,107,10,Food.YOLK)
 tool=food.group(bench)
 food.disk(tool,Vector3.UP*55,31,78,Color("a9572f") if spice=="pepper" else Food.GLAZE)
 food.disk(tool,Vector3.UP*10,32,21,Food.GOLD)
 for i in 3:food.disk(tool,Vector3(0,48+i*8,0),32,3,Food.INK)
 pieces=food.group(bench)

func mixing(kind:String,op:Dictionary):
 if g.step==g.Step.BOIL:kind="pot"
 var rim:=food.vessel(bench,kind)
 surface=rim-16.
 var colour:=Color(LIQUID.get(op.get("liquid",""),"dfa757"))
 if g.step==g.Step.BOIL:colour=Color("d84b28") if op.item=="soup" else Color("78c5cd")
 liquid=food.disk(bench,Vector3.UP*(surface-6),109 if kind!="pan" else 111,11,colour)
 tool=food.group(bench)
 if g.step==g.Step.BOIL:
  active=food.group(bench)
  if op.item=="egg":food.oval(active,Vector3.ZERO,Vector3(42,54,42),Food.MILK)
  if op.item=="noodles":food.garnish(active,"noodles","")
 elif g.step==g.Step.CRACK:
  food.oval(tool,Vector3.ZERO,Vector3(72,51,53),Food.MILK)
  active=food.group(bench)
  food.oval(active,Vector3.UP*surface,Vector3(36,28,26),Food.YOLK)
  pieces=food.group(bench)
 elif g.step==g.Step.POUR:
  food.disk(tool,Vector3.UP*38,45,76,Food.GLAZE)
  food.band(tool,Vector3.UP*75,45,3,Food.COPPER)
  food.disk(tool,Vector3.UP*76,41,2,colour)
  food.band(tool,Vector3(-45,40,0),27,6,Food.GOLD).rotation.x=PI*.5
  stream=food.disk(bench,Vector3.ZERO,6,1,colour)
 else:
  if g.recipe.id=="salad":
   liquid.hide();food.garnish(bench,"lettuce","").position.y=46
  elif g.recipe.id=="fried_rice":food.garnish(bench,"rice_mound","").position.y=22
  for s in ([-1,1] if op.tool in ["chopsticks","tongs"] else [0]):
   food.disk(tool,Vector3(s*10,81,0),5 if s else 9,180,Color("8f4926"))
  if op.tool=="whisk":
   for i in 4:
    var loop:=food.band(tool,Vector3.UP*17,25,2,Food.STEEL)
    loop.rotation=Vector3(PI*.5,i*.79,0);loop.scale.z=1.65
  elif op.tool=="spatula":food.box(tool,Vector3.UP*15,Vector3(45,64,8),Food.COPPER)
  elif op.tool=="ladle":food.oval(tool,Vector3.UP*8,Vector3(57,18,62),Food.STEEL)

func update_food():
 var t:float=g.stage_time
 var level:float=g.level
 if stove:
  var power:=int(g.heat) if g.step==g.Step.FRY else 1
  stove.material_override=g.ship.art.material([Color("4797ad"),Color("da863d"),Color("ff4226")][power],true)
 match g.step:
  g.Step.CUT:
   tool.position=Vector3(g.cursor.x,76.-75.*maxf(0.,1.-(t-strike)*5.),0)
   if g.marks.size()>count+1:
    count=g.marks.size()-1;strike=t
    if g.action.ing in ["cucumber","scallion"]:slice_stalks(g.action.ing=="cucumber")
    else:
     var x:float=(g.marks[count]-.5)*260
     var h:=39 if g.action.ing in ["steak","tamago","tofu"] else 61
     food.box(pieces,Vector3(x,h,0),Vector3(2,2,59),Food.MILK)
  g.Step.FRY:
   var f:float=g.tech.flip/g.tech.FLIP
   var brown:float=g.tech.previous if f>.5 else level
   active.position.y=19.+sin(PI*f)*85.
   active.rotation.z=TAU*(1.-f)
   var c:=Color("be5652") if g.action.item=="steak" else Food.RICE
   var end:=Color("733120") if g.action.item=="steak" and local_key!="fillet" else Color("e28c35")
   var paint:StandardMaterial3D=liquid.material_override
   paint.albedo_color=c.lerp(end,minf(brown*1.35,1.)).lerp(Color("45251e"),smoothstep(.86,1.2,brown))
   paint.emission=paint.albedo_color
  g.Step.CRACK:
   tool.position=Vector3(19,148.+g.crack_meter()*41.,-16)
   tool.visible=not g.opened;active.visible=g.opened;liquid.visible=g.parts.size()>0
   var eggs:int=maxi(0,g.parts.size()-(1 if g.opened else 0))
   while count<eggs-1:
    count+=1;food.egg(pieces,Vector3(-59.+count*54,surface,31))
  g.Step.SALT:
   tool.position=Vector3(57+61*cos(t*3.),surface+84,-48)
   tool.rotation.z=-.58+.19*sin(12*t)
   while count<floori(level*75):
    count+=1
    var c:=Food.INK if g.action.spice=="pepper" else Food.MILK
    food.oval(pieces,Vector3(63*sin(count*2.34),surface+3,34*cos(count*6.1)),Vector3.ONE*4,c)
  g.Step.STIR:
   tool.position=Vector3(59*cos(g.last_angle),surface,59*sin(g.last_angle))
   tool.rotation=Vector3(.7,g.last_angle*.15,-.54)
  g.Step.POUR:
   liquid.position.y=lerpf(12.,surface-5,level)
   liquid.visible=level>.002
   tool.rotation.z=-1.18*g.tilt
   tool.position=Vector3(-114,surface+98,-34)
   stream.visible=g.tilt>.15
   var lip:=tool.position+tool.basis*Vector3(43,76,0)
   stream.scale.y=maxf(1.,lip.y-liquid.position.y)
   stream.position=lip-Vector3.UP*stream.scale.y*.5
  g.Step.BOIL:
   active.position.y=surface+(-6.+sin(t*5.)*3 if g.opened else 71.)
   active.rotation.y=t*.48
  g.Step.PLATE:arrange()
