# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A receipt is queued only after the owning system has persisted the change.
## Mark a find as explained only when the card actually reaches the HUD.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Hold=preload("drift_hold.gd")
const Bloom=preload("crown_bloom.gd")
var ship
var known:Dictionary={}
var waiting:Array[Dictionary]=[]
var current:Dictionary={}
var remaining:=0.

func _ready():
 mouse_filter=MOUSE_FILTER_IGNORE
 hide()

func reset(saved:Variant):
 known.clear()
 if saved is Array:
  for id in saved:
   if id is String:known[id]=true
 waiting.clear();current={};remaining=0;hide()

func add(id:String,icon:String,title:String,where:String,why:String,count:=1):
 if count<=0 or ship.profile.is_empty():return
 if ship.profile!=ship.training.pilot:ship.training._switch_pilot()
 for entry in waiting:
  if entry.id==id:entry.count+=count;return
 waiting.append({"id":id,"icon":icon,"title":title,"where":where,"why":why,"count":count})

func sample(sku:String):
 if sku=="reedhare":
  add(sku,"bag","Reedhare hide & steak","Cargo  /  Field harvest","Use hide for clothing and cook the steak in the galley.")
 elif sku in ship.mine.ORES:
  add("sample/"+sku,"ore",sku.capitalize(),"Cargo  /  Samples","Send this sample to the refinery for a material cartridge.")
 else:
  add("sample/"+sku,"paint",sku.capitalize(),"Cargo  /  Samples","Process the flower at the refinery for a colour cartridge.")

func cargo(sku:String,count:int):
 var item:Array=Hold.GOODS[sku]
 add("salvage/"+sku,"cargo",item[0],"Cargo  /  Space salvage",item[3],count)

func reserve(index:int,count:int):
 add("reserve/"+str(index),"life",Bloom.NAMES[index],"Cargo  /  Field harvest","Automatically restores low %s on Crown Isle."%Bloom.SAP[index],count)

func _process(dt:float):
 if current.is_empty() and waiting.is_empty():return
 if ship.profile!=ship.training.pilot:reset([]);return
 if ship.paused or ship.transit_locked or ship.computer.visible or ship.quick.visible or ship.dock.visible or ship.galley.visible or ship.mine.active or ship.garden.active or ship.fishing.phase!=ship.fishing.Phase.AWAY or ship.fabricator.visible or ship.fitting.active or ship.walker.seated or ship.comms.visible or (ship.flight.market and ship.flight.market.modal):
  hide();return
 if remaining<=0:
  if waiting.is_empty():current={};hide();return
  current=waiting.pop_front()
  current.fresh=not known.has(current.id)
  if current.fresh:
   known[current.id]=true;ship.training._save()
  remaining=5.6 if current.fresh else 2.35
  var detail_height:=ThemeDB.fallback_font.get_multiline_string_size(current.why,HORIZONTAL_ALIGNMENT_LEFT,337,15).y if current.fresh else 0.
  size=Vector2(371,68+detail_height)
  queue_redraw()
 var area:=get_viewport_rect().size
 scale=Vector2.ONE*minf(1.,area.x/1136.)
 position=Vector2(area.x-(size.x+22)*scale.x,area.y-(size.y+123)*scale.y)
 show();modulate.a=minf(1.,remaining*4);remaining-=dt

func _draw():
 if current.is_empty():return
 var font:=ThemeDB.fallback_font
 var tone:=Deck.GOLD if current.fresh else Deck.AQUA
 draw_style_box(Deck.frame(Color("081a26f7"),Color(tone,.64),0,0,15),Rect2(Vector2.ZERO,size))
 draw_circle(Vector2(34,34),22,Color(tone,.12))
 Deck.Icons.draw(self,current.icon,Vector2(34,34),25,tone)
 draw_string(font,Vector2(66,25),("NEW   /   " if current.fresh else "")+current.where,HORIZONTAL_ALIGNMENT_LEFT,295,15,tone)
 draw_string(font,Vector2(66,51),"+%d    %s"%[current.count,current.title],HORIZONTAL_ALIGNMENT_LEFT,295,19,Deck.INK)
 if current.fresh:
  draw_multiline_string(font,Vector2(17,77),current.why,HORIZONTAL_ALIGNMENT_LEFT,337,15,-1,Deck.MUTED)
