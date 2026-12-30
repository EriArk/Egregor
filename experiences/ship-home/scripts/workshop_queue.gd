# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## Each slot represents one product. Its timer is the next unit to finish.
const Plate=preload("fabricator_plate.gd")
const COLUMNS:=4
const CAPACITY:=COLUMNS*2
var machine
var heading:=Label.new()
var keys:Array[String]=[]
var selected:=""
var ready_jobs:=false
var refinery:=false
var start:=0
var slots:Array[Button]=[]
var pictures:Array[Control]=[]
var previous:Button
var following:Button

func _ready() -> void:
 heading.position=Vector2(0,0);heading.size=Vector2(720,50)
 heading.mouse_filter=MOUSE_FILTER_IGNORE;heading.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 heading.add_theme_font_size_override("font_size",26);heading.add_theme_color_override("font_color",S.INK)
 add_child(heading)
 for i in CAPACITY:
  var slot:=hit(Rect2(),"",select_slot.bind(i))
  var picture:=Plate.new()
  picture.mouse_filter=MOUSE_FILTER_IGNORE;slot.add_child(picture)
  slots.append(slot);pictures.append(picture)
 previous=hit(Rect2(1006,1,50,45),"Previous page",turn.bind(-1))
 following=hit(Rect2(1142,1,50,45),"Next page",turn.bind(1))
 layout()

func select_slot(i:int):
 if start+i<keys.size():choose(keys[start+i])

func turn(step:int):
 var pages:=ceili(float(keys.size())/CAPACITY)
 if pages>1:choose(keys[posmod(start/CAPACITY+step,pages)*CAPACITY])

func product(key:String) -> String:
 var pair:=key.split(".",true,1)
 if pair.size()<2:return "Workshop order"
 if pair[0] in machine.Garment.STYLES:
  var slot:=["top","bottom","boots","hat"].find(pair[1])
  if slot>=0:return machine.item_text(machine.Garment.NAMES[pair[0]][slot])
 if pair[0]=="pigment":
  var colors:Dictionary=machine.workshop.inventory.get("colors",{})
  return machine.cartridge_title(colors.get(pair[1],{}).get("name",pair[1].capitalize()),true)
 return machine.cartridge_title(pair[1].capitalize())

func orders(ready:bool) -> Dictionary:
 var inventory:Dictionary=machine.workshop.inventory
 if inventory.has("queue"):return inventory.queue["ready" if ready else "running"]
 return inventory.get("prints",{})

static func is_refinery(key:String) -> bool:
 return key.begins_with("pigment.") or (key.begins_with("material.") and key!="material.Empty")

func update_jobs(ready:bool,processor:bool) -> void:
 var jobs:=orders(ready)
 var matches:Array[String]=[]
 for key:String in jobs:
  if processor!=is_refinery(key):continue
  if machine.workshop.inventory.has("queue") or ready==(machine.seconds_left(jobs[key])==0):matches.append(key)
 # Refresh at the next server deadline even when watching the Ready tab.
 if machine.workshop.inventory.has("queue") and not machine.workshop.busy:
  for job:Dictionary in orders(false).values():
   if machine.seconds_left(job)==0:
    machine.workshop.refresh_workshop()
    break
 matches.sort()
 var redraw:=ready_jobs!=ready or refinery!=processor or keys!=matches
 if ready_jobs!=ready or refinery!=processor:selected=""
 ready_jobs=ready;refinery=processor
 keys=matches
 choose(selected if selected in keys else (keys[0] if not keys.is_empty() else ""),redraw)

func choose(key:String,redraw:=false) -> void:
 selected=key
 machine.print_button.visible=ready_jobs and not key.is_empty()
 machine.print_button.disabled=machine.workshop.busy or not machine.workshop.inventory.has("prints")
 machine.print_button.text="Collect item"
 machine.collect_all_button.visible=ready_jobs and not key.is_empty() and boundary()!=""
 machine.collect_all_button.disabled=machine.workshop.busy
 heading.text=product(key) if not key.is_empty() else ("Ready to collect" if ready_jobs else "In progress")
 var offset:=maxi(0,keys.find(key))/CAPACITY*CAPACITY
 if offset!=start or redraw:
  start=offset
  layout()
 queue_redraw()

func layout():
 previous.visible=keys.size()>CAPACITY;following.visible=previous.visible
 var tall:=keys.size()<=COLUMNS
 var side:=204 if tall else 96
 var origin:=(size.x-302*keys.size()+16)*.5 if tall else 0.
 for i in CAPACITY:
  var b:=slots[i]
  b.visible=i+start<keys.size()
  if not b.visible:continue
  var key:=keys[i+start]
  b.accessibility_name=product(key)
  b.position=Vector2(origin+(i%COLUMNS)*302,69+(i/COLUMNS)*208)
  b.size=Vector2(286,399 if tall else 193)
  var icon:=pictures[i]
  icon.position=Vector2((286-side)*.5,46 if tall else 4)
  icon.size=Vector2.ONE*side
  var fields:=key.split(".",true,1)
  if fields.size()<2:icon.pigment(S.LINE)
  elif fields[0] in machine.Garment.STYLES:
   icon.present(machine.Garment.STYLES.find(fields[0]),1+["top","bottom","boots","hat"].find(fields[1]),false)
  elif fields[0]=="pigment":
   var idx:int=machine.Garden.COLORS.find(fields[1])
   icon.pigment(machine.Garden.SWATCHES[idx] if idx>=0 else S.LINE)
  elif fields[1] in machine.MATERIALS:icon.present(machine.MATERIALS.find(fields[1]),0,true)
  else:icon.pigment(Color("b6b9aa") if key=="material.Empty" else S.LINE)

func duration(key:String)->float:
 var inventory:Dictionary=machine.workshop.inventory
 if key=="material.Empty":return float(inventory.get("case_hours",0))*3600
 if is_refinery(key):
  return float(inventory.get("extraction_hours" if key.begins_with("pigment.") else "refining_hours",0))*3600
 return float(inventory.get("print_hours",{}).get(key.get_slice(".",0),{}).get(key.get_slice(".",1),0))*3600

func navigate(direction:Vector2i):
 if keys.size()<2:return
 var index:=keys.find(selected)
 var step:=direction.x if direction.x else direction.y
 if direction.y and keys.size()>COLUMNS:
  var column:=index%COLUMNS
  var rows:=1+(keys.size()-column-1)/COLUMNS
  if rows>1:
   choose(keys[column+posmod(index/COLUMNS+direction.y,rows)*COLUMNS]);return
 choose(keys[posmod(index+step,keys.size())])

func collect() -> void:
 if not ready_jobs or selected.is_empty() or machine.workshop.busy:return
 var job:Dictionary=orders(true).get(selected,{})
 if job.is_empty() or machine.seconds_left(job)>0:return
 machine.queue_product=selected
 machine.workshop.commit("collect",{"job":job.id})


func boundary() -> String:
 return str(machine.workshop.inventory.get("queue",{}).get("through",{}).get("refinery" if refinery else "fabricator",""))

func collect_all() -> void:
 if not ready_jobs or machine.workshop.busy or boundary().is_empty():return
 machine.queue_product=selected
 machine.workshop.commit("collect",{"through":boundary(),"player_id":machine.workshop.inventory.player_id},"collect_all")

func _draw():
 if not visible or not machine:return
 var accent:=S.AQUA if ready_jobs else ICE
 var glyph:="assigned" if ready_jobs else "clock"
 var jobs:=orders(ready_jobs)
 if keys.is_empty():
  var message:="No items ready yet." if ready_jobs else "No orders in progress."
  if not machine.workshop.inventory.has("prints"):message="Connect to see your orders."
  dots(Rect2(256,100,687,258),accent)
  draw_circle(Vector2(596,195),69,FACE)
  S.Icons.draw(self,glyph,Vector2(596,195),78,accent)
  center(Vector2(596,310),message,780,26,S.INK)
  return
 if previous.visible:
  for b in [previous,following]:
   box(b.get_rect(),FACE,S.LINE)
   S.Icons.draw(self,"back" if b==previous else "next",b.get_rect().get_center(),25,accent)
  center(Vector2(1098,31),"%d / %d"%[1+start/CAPACITY,ceili(float(keys.size())/CAPACITY)],83,18,S.INK)
 var count:=0
 for key in keys:count+=int(jobs.get(key,{}).get("quantity",0))
 var right:=983 if previous.visible else 1188
 text(Vector2(right-333,32),("Ready to collect" if ready_jobs else "In progress")+"   × "+str(count),333,21,accent,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in slots.size():
  if not slots[i].visible:break
  var key:=keys[start+i]
  if jobs.has(key):draw_order(slots[i].get_rect(),key,jobs[key],accent,glyph)

func draw_order(r:Rect2,key:String,job:Dictionary,accent:Color,glyph:String):
 var tall:=r.size.y>200
 var active:=key==selected
 var edge:=S.GOLD if active else S.LINE
 var c:=r.get_center()
 var x:=r.position.x
 var y:=r.end.y
 var seconds:int=machine.seconds_left(job)
 var total:=duration(key)
 box(r,S.SELECTED if active else FACE,edge,16,2 if active else 1)
 var well:=Rect2(x+10,r.position.y+10,r.size.x-20,243 if tall else 88)
 box(well,WELL,S.LINE)
 dots(well.grow(-12),accent,22)
 var corner:=r.position+Vector2(32,33)
 S.Icons.draw(self,glyph,corner,25,accent)
 text(corner+Vector2(160,6),"× "+str(int(job.quantity)),71,18,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 center(Vector2(c.x,y-(106 if tall else 66)),product(key),261,22 if tall else 19,S.INK)
 var status:String="Ready" if ready_jobs else ("Syncing…" if seconds==0 else machine.time_text(seconds))
 if not ready_jobs and int(job.quantity)>1 and seconds>0:status="Next   "+status
 center(Vector2(c.x,y-(55 if tall else 32)),status,261,25 if tall else 19,accent)
 if ready_jobs or total>=seconds and total>0:
  var ratio:=1. if ready_jobs else 1.-seconds/total
  var bar:=Rect2(x+21,y-(32 if tall else 17),244,5)
  box(bar,WELL,WELL,2)
  if ratio>0:
   bar.size.x=maxf(bar.size.x*ratio,5.)
   box(bar,accent,accent,2)
