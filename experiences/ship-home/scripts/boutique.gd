# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## The fitting stand uses only local meshes. The selected server row is still
## the sole source of ownership, price and the checkout id.
const Garment=preload("fitting_garment.gd")
const Plate=preload("fabricator_plate.gd")
const SLOTS:=["all","set","top","bottom","boots","hat"]
const NAMES:=["All","Sets","Tops","Bottoms","Boots","Hats"]
const SWATCHES:=[Color("81d7bd"),Color("c6abff"),Color("ffc884"),Color("8abaff"),Color("b9de79"),Color("99e4ff")]
var filters:Array[Button]=[]
var turns:Array[Button]=[]
var group:="all"
var visible_rows:Array[int]=[]
var view:SubViewport
var mannequin:Node3D
var mirror:TextureRect
var garment:Node3D
var concealed:Array[MeshInstance3D]=[]
var source:int
var angle:=-.28
var slot:=-1
var style:=-1

func setup(computer):
 capacity=6
 super.setup(computer)
 for i in SLOTS.size():
  filters.append(hit(Rect2(474+128*i,93,119,47),NAMES[i],filter_by.bind(SLOTS[i])))
 for i in 2:
  turns.append(hit(Rect2(66+i*306,475,55,50),"Turn left" if i==0 else "Turn right",rotate_model.bind(1 if i==0 else -1)))
 mirror=TextureRect.new();add_child(mirror)
 mirror.mouse_filter=MOUSE_FILTER_IGNORE
 mirror.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 mirror.position=Vector2(82,126);mirror.size=Vector2(330,389)
 visibility_changed.connect(dispose)

func dispose():
 if is_visible_in_tree():return
 mirror.texture=null
 if is_instance_valid(view):view.queue_free()
 view=null;mannequin=null;garment=null;concealed.clear()
 source=0;angle=-.28;group="all"

func ensure_model()->bool:
 var walker=pc.ship.walker
 if not is_instance_valid(walker.skeleton):return false
 if is_instance_valid(view) and source==walker.visual.get_instance_id():return true
 if is_instance_valid(view):view.queue_free()
 source=walker.visual.get_instance_id()
 view=SubViewport.new();view.own_world_3d=true;view.size=Vector2i(462,545)
 view.transparent_bg=true;view.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(view);mirror.texture=view.get_texture()
 mannequin=walker.fitting_copy()
 mannequin.scale=Vector3.ONE
 view.add_child(mannequin)
 var camera:=Camera3D.new()
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=1.25;camera.position=Vector3(0,.54,2.5)
 view.add_child(camera)
 for item in [[Vector3(-27,33,0),1.23,Color("fff4df")],[Vector3(15,-55,0),.69,Color("d5ecff")],[Vector3(-25,165,0),1.4,Color("b0efff")]]:
  var light:=DirectionalLight3D.new()
  view.add_child(light);light.rotation_degrees=item[0];light.light_energy=item[1];light.light_color=item[2]
 return true

func rotate_model(step:int):
 if not is_instance_valid(mannequin) or not mirror.visible:return
 angle+=step*PI/4
 mannequin.rotation.y=angle
 view.render_target_update_mode=SubViewport.UPDATE_ONCE

func dress():
 mirror.visible=style>=0 and slot>0 and ensure_model()
 for b in turns:b.visible=mirror.visible
 if not mirror.visible:return
 if is_instance_valid(garment):garment.release();garment.free()
 for part in concealed:
  if is_instance_valid(part):part.show()
 concealed.clear()
 var key:String=Garment.STYLES[style]
 var look:Dictionary=Garment.full_set(key) if slot==1 else {Garment.SLOTS[slot-2]:key}
 var worn:Array=pc.ship.walker.worn_items
 for part in mannequin.find_children("*","MeshInstance3D",true,false):
  if not part.visible:continue
  for entry in look:
   var i:int=Garment.SLOTS.find(entry)
   var index:int=[0,1,3,5][i]
   var name_on_body:String=str(worn[index]) if index<worn.size() else ""
   if str(part.name) in [name_on_body,["shirt","shorts","shoes","hat"][i]]:
    concealed.append(part);part.hide();break
 garment=Garment.new();mannequin.add_child(garment)
 garment.build(look,mannequin.find_children("*","Skeleton3D",true,false)[0])
 rotate_model(0)

func part_of(row:Dictionary)->String:
 return str(row.get("offer",{}).get("sku","")).get_slice(".",1)

func filter_by(value:String):
 if value==group:return
 var target:int=pc.items.find_custom(func(row):return value=="all" or part_of(row)==value)
 if target>=0:
  group=value;pc.select(target)

func navigate(step:int):
 var n:int=visible_rows.find(pc.index)
 if n>=0:pc.select(visible_rows[clampi(n+step,0,visible_rows.size()-1)])

func wheel(e:InputEvent):
 if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
  navigate(1 if e.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
  get_viewport().set_input_as_handled()

func choose(i:int):
 if first+i<visible_rows.size():pc.select(visible_rows[first+i])

func turn(dir:int):
 var n:=first+dir*capacity
 if n>=0 and n<visible_rows.size():pc.select(visible_rows[n])

func present():
 var row:Dictionary=pc.items[pc.index]
 if group!=part_of(row):group="all"
 visible_rows.clear()
 var slots:={}
 for i in pc.items.size():
  var part:=part_of(pc.items[i]);slots[part]=true
  if group=="all" or part==group:visible_rows.append(i)
 for i in filters.size():filters[i].disabled=i>0 and not slots.has(SLOTS[i])
 var n:int=visible_rows.find(pc.index)
 first=n-n%capacity
 for i in capacity:
  var b:=buttons[i]
  b.visible=i+first<visible_rows.size()
  if not b.visible:continue
  b.position=Vector2(474+257*(i%3),156+183*floori(i/3.))
  b.size=Vector2(248,174)
  var offer:Dictionary=pc.items[visible_rows[i+first]]
  b.accessibility_name=offer.name+"  "+offer.measure
 for i in 2:
  var b:=arrows[i];b.visible=visible_rows.size()>capacity
  b.position=Vector2(475+i*166,537);b.size=Vector2(50,46)
  b.disabled=first==0 if i==0 else first+capacity>=visible_rows.size()
 slot=SLOTS.find(part_of(row))
 style=Garment.STYLES.find(str(row.get("offer",{}).get("sku","")).get_slice(".",0))
 dress()
 pc.detail.hide()
 queue_redraw()

func art(row:Dictionary,r:Rect2):
 var sku:=str(row.get("offer",{}).get("sku",""))
 var line:=Garment.STYLES.find(sku.get_slice(".",0))
 var column:=SLOTS.find(part_of(row))-1
 if line<0 or column<0:
  S.Icons.draw(self,"ticket" if row.id=="receipt" else "wardrobe",r.get_center(),58,S.GOLD)
  return
 var cell:=Plate.ATLAS.get_width()/5
 draw_texture_rect_region(Plate.ATLAS,r,Rect2(column*cell,line*cell,cell,cell))

func _draw():
 if not visible or pc.items.is_empty():return
 chrome()
 var row:Dictionary=pc.items[pc.index]
 var ink:Color=SWATCHES[style] if style>=0 else S.GOLD
 var stand:=Rect2(42,93,410,498)
 box(stand,WELL.lerp(ink,.08),Color(ink,.55),20)
 dots(stand.grow(-17),ink,21)
 draw_set_transform(Vector2(247,481),0,Vector2(1,.21))
 draw_circle(Vector2.ZERO,134,Color(ink,.16));draw_circle(Vector2.ZERO,133,ink,false,3,true)
 draw_set_transform(Vector2.ZERO)
 text(Vector2(65,127),"FITTING ROOM" if mirror.visible else "SHOP",202,16,ink)
 text(Vector2(223,127),Garment.STYLES[style].capitalize() if style>=0 else "",202,18,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 if not mirror.visible:
  art(row,Rect2(100,168,292,292))
 for i in 2:
  if turns[i].visible:
   var r:=turns[i].get_rect()
   box(r,FACE,S.LINE)
   S.Icons.draw(self,"back" if i==0 else "next",r.get_center(),28,ink)
 center(Vector2(247,558),row.name,373,24,S.INK)
 for i in filters.size():
  var r:=filters[i].get_rect()
  var active:bool=group==SLOTS[i]
  box(r,ink if active else FACE,ink if active else S.LINE)
  center(r.get_center()+Vector2(0,6),NAMES[i],113,18,WELL if active else S.LINE if filters[i].disabled else S.INK)
 for i in capacity:
  if not buttons[i].visible:continue
  var entry:Dictionary=pc.items[visible_rows[first+i]]
  var r:=buttons[i].get_rect()
  var current:bool=visible_rows[first+i]==pc.index
  var tone:Color=ink if current else ICE
  box(r,FACE.lerp(ink,.14 if current else 0.),tone if current else S.LINE,15,3 if current else 1)
  art(entry,Rect2(r.position+Vector2(73,5),Vector2.ONE*102))
  center(r.position+Vector2(124,129),entry.name,231,20,S.INK)
  center(r.position+Vector2(124,156),entry.measure,226,18,S.AQUA if entry.get("offer",{}).get("owned",false) else S.GOLD)
 if arrows[0].visible:center(Vector2(583,567),"%d / %d"%[1+first/capacity,ceili(visible_rows.size()/float(capacity))],110,19,S.MUTED)
 var notes:String=row.body.get_slice("\n",0) if row.has("offer") else row.body
 prose(Rect2(715,535,510,64),notes,18,S.MUTED)
