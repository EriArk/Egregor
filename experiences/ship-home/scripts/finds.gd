# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A receipt is queued only after the owning system has persisted the change.
## Mark a find as explained only when the card actually reaches the HUD.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Catalogue=preload("field_catalogue.gd")
const Shore=preload("shore_text.gd")
const SampleUse=preload("shore_income/sample_use.gd")
const Hold=preload("drift_hold.gd")
const Bloom=preload("crown_bloom.gd")
const Words=preload("game_language.gd")
const RESERVE_NOTES=[
 "On Crown Isle, nectar kicks in at 20% health or less.",
 "On Crown Isle, pollen restores mana on its own at 20% or less.",
 "On Crown Isle, resin patches your shield at 20% or less."]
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
  add(sku,"bag","Reedhare hide & steak","Cargo  /  Field harvest","The hide goes into guild shoes. Take the steak to the galley.")
 else:
  add("sample/"+sku,"ore" if sku in ship.mine.ORES else "paint",sku.capitalize(),"","")

func describe_sample():
 var sku:String=current.id.trim_prefix("sample/")
 var ore:bool=sku in ship.mine.ORES
 var pending:bool=not ship.store.field_cargo(sku).get(sku,{}).get("days",[]).is_empty()
 var carried:bool=not pending and ship.store.locker.carried(ship,"ore" if ore else "botanical",sku)>0
 var gps=ship.beacons
 current.title=ship.training.trip.good(sku)
 if carried:current.where=gps.text("Inventory  /  Materials")
 elif ship.flight.avionics.world.devices.online():current.where=gps.text("Cargo  /  Samples")
 else:current.where=gps.text("Saved aboard")
 var product:=Shore.product(ship,Catalogue.product(sku))
 var use:String=SampleUse.purpose(ship,ore,product) if pending else gps.text("Make %s at the refinery for your fabricator." if ore else "Make %s dye at the refinery for the fitting room.")%product
 if not carried and not ship.flight.avionics.world.devices.online():
  use=gps.text("Fit a compression module downstairs to open Cargo.")+" "+use
 current.why=use

func catch_location() -> String:
 # A queued card groups a species. The aquarium also lists fish in transit.
 var species:String=current.id.trim_prefix("fish/")
 var group:Array=ship.fish_stock().filter(func(f):return f.species==species)
 if not group.is_empty() and group.all(func(f):return f.place in ["bag","inventory"]):
  return Shore.t(ship,"Inventory","notebook")+" / "+Shore.t(ship,"Fishing","notebook")
 return Shore.t(ship,"Ship stations","activities-paper")+" / "+Shore.t(ship,"Aquarium","activities-paper")

func cargo(sku:String,count:int):
 var item:Array=Hold.GOODS[sku]
 add("salvage/"+sku,"cargo",item[0],"Cargo  /  Space salvage",item[3],count)

func reserve(index:int,count:int):
 add("reserve/"+str(index),"life",Bloom.NAMES[index],"Cargo  /  Field harvest",RESERVE_NOTES[index],count)

func _process(dt:float):
 if current.is_empty() and waiting.is_empty():return
 if ship.profile!=ship.training.pilot:reset([]);return
 if ship.companion.panel.visible or ship.paused or ship.transit_locked or ship.computer.visible or ship.quick.visible or ship.dock.visible or ship.galley.visible or ship.mine.active or ship.garden.active or ship.fishing.phase!=ship.fishing.Phase.AWAY or ship.fabricator.visible or ship.fitting.active or ship.walker.seated or ship.comms.visible or (ship.flight.market and ship.flight.market.modal):
  hide();return
 if remaining<=0:
  if waiting.is_empty():current={};hide();return
  current=waiting.pop_front()
  if current.id.begins_with("sample/"):describe_sample()
  elif current.id=="reedhare" or current.id.begins_with("reserve/") or current.id.begins_with("salvage/"):
   current.title=Words.t(current.title,"field-tools" if current.id=="reedhare" else "goods")
   current.where=Words.t(current.where,"field-tools")
   current.why=Words.t(current.why,"devices" if current.id.begins_with("salvage/") else "field-tools")
  elif current.id=="game":
   current.title=Words.t(current.title,"goods")
   current.where=Words.t(current.where,"shore")
   current.why=Words.t(current.why,"field-meals")
  elif current.id.begins_with("fish/") or current.id=="fillet":
   if current.id=="fillet":current.title=Shore.t(ship,current.title,"goods")
   current.where=Shore.t(ship,current.where) if current.id=="fillet" else catch_location()
   current.why=Shore.t(ship,current.why)
  current.fresh=not known.has(current.id)
  if current.fresh:
   known[current.id]=true;ship.training._save()
  remaining=5.6 if current.fresh else 2.35
  var font:Font=ship.training.trip.font()
  var detail_height:=font.get_multiline_string_size(current.why,HORIZONTAL_ALIGNMENT_LEFT,337,15).y if current.fresh else 0.
  size=Vector2(371,68+detail_height)
  queue_redraw()
 var area:=get_viewport_rect().size
 scale=Vector2.ONE*minf(1.,area.x/1136.)
 position=Vector2(area.x-(size.x+22)*scale.x,area.y-(size.y+123)*scale.y)
 show();modulate.a=minf(1.,remaining*4);remaining-=dt

func _draw():
 if current.is_empty():return
 var font:Font=ship.training.trip.font()
 var tone:=Deck.GOLD if current.fresh else Deck.AQUA
 draw_style_box(Deck.frame(Color("081a26f7"),Color(tone,.64),0,0,15),Rect2(Vector2.ZERO,size))
 draw_circle(Vector2(34,34),22,Color(tone,.12))
 Deck.Icons.draw(self,current.icon,Vector2(34,34),25,tone)
 draw_string(font,Vector2(66,25),(ship.beacons.text("NEW")+"   /   " if current.fresh else "")+current.where,HORIZONTAL_ALIGNMENT_LEFT,295,15,tone)
 draw_string(font,Vector2(66,51),"+%d    %s"%[current.count,current.title],HORIZONTAL_ALIGNMENT_LEFT,295,19,Deck.INK)
 if current.fresh:
  draw_multiline_string(font,Vector2(17,77),current.why,HORIZONTAL_ALIGNMENT_LEFT,337,15,-1,Deck.MUTED)
