# SPDX-License-Identifier: GPL-3.0-or-later
extends HBoxContainer
const Style=preload("res://scripts/terminal_style.gd")
const Plate=preload("res://scripts/fabricator_plate.gd")
var machine
var scroll:=ScrollContainer.new()
var buttons:=VBoxContainer.new()
var detail:=VBoxContainer.new()
var heading:=Label.new()
var timing:=Label.new()
var batch:=Label.new()
var icon:=Plate.new()
var keys:Array[String]=[]
var selected:=""
var ready_jobs:=false
var refinery:=false

func _ready() -> void:
 add_theme_constant_override("separation",52)
 scroll.custom_minimum_size.x=460;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
 add_child(scroll);scroll.add_child(buttons);buttons.size_flags_horizontal=Control.SIZE_EXPAND_FILL
 buttons.add_theme_constant_override("separation",8)
 add_child(detail);detail.add_theme_constant_override("separation",12)
 detail.add_child(heading);detail.add_child(icon);detail.add_child(timing);detail.add_child(batch)
 icon.custom_minimum_size=Vector2(340,195)
 for label:Label in [heading,timing,batch]:
  label.add_theme_color_override("font_color",Style.INK);label.add_theme_font_size_override("font_size",32 if label==heading else 23)

func product(key:String) -> String:
 var pair:=key.split(".",true,1)
 if pair.size()<2:return "Workshop order"
 if pair[0] in machine.Garment.STYLES:
  var slot:=["top","bottom","boots","hat"].find(pair[1])
  if slot>=0:return machine.Garment.NAMES[pair[0]][slot]
 if pair[0]=="pigment":
  var colors:Dictionary=machine.workshop.inventory.get("colors",{})
  return colors.get(pair[1],{}).get("name",pair[1].capitalize())+" cartridge"
 return pair[1].capitalize()+" cartridge"

func orders(ready:bool) -> Dictionary:
 var inventory:Dictionary=machine.workshop.inventory
 if inventory.has("queue"):return inventory.queue["ready" if ready else "running"]
 return inventory.get("prints",{})

func update_jobs(ready:bool,processor:bool) -> void:
 var jobs:=orders(ready)
 var matches:Array[String]=[]
 for key:String in jobs:
  var refined:=key.begins_with("pigment.") or (key.begins_with("material.") and key!="material.Empty")
  if processor!=refined:continue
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
 if keys!=matches:
  keys=matches
  for child in buttons.get_children():buttons.remove_child(child);child.queue_free()
  for key in keys:
   var b:=Button.new();b.text=product(key);b.focus_mode=Control.FOCUS_NONE;b.custom_minimum_size.y=60
   b.add_theme_color_override("font_color",Style.INK);b.add_theme_color_override("font_hover_color",Style.INK)
   b.add_theme_font_size_override("font_size",23);b.add_theme_stylebox_override("hover",Style.box(Style.SELECTED,Style.GOLD))
   b.pressed.connect(choose.bind(key));buttons.add_child(b)
 choose(selected if selected in keys else (keys[0] if not keys.is_empty() else ""),redraw)

func choose(key:String,redraw:=false) -> void:
 var changed:=selected!=key
 selected=key
 for i in (keys.size() if redraw or changed else 0):
  var active:=keys[i]==selected
  var b:Button=buttons.get_child(i)
  b.add_theme_stylebox_override("normal",Style.box(Style.SELECTED if active else Style.SURFACE,Style.GOLD if active else Style.LINE,active))
  if active and changed:scroll.ensure_control_visible(b)
 icon.visible=not key.is_empty()
 machine.print_button.visible=ready_jobs and not key.is_empty()
 machine.print_button.disabled=machine.workshop.busy or not machine.workshop.inventory.has("prints")
 machine.print_button.text="Collect item"
 machine.collect_all_button.visible=ready_jobs and boundary()!=""
 machine.collect_all_button.disabled=machine.workshop.busy
 if machine.collect_all_button.visible and not machine.studio_button.visible:machine.note.size.x=730
 if key.is_empty():
  heading.text="Ready to collect" if ready_jobs else "In progress"
  timing.text="Connect to see your orders." if not machine.workshop.inventory.has("prints") else ("No items ready yet." if ready_jobs else "No orders in progress.")
  batch.text="";return
 var job:Dictionary=orders(ready_jobs)[key]
 heading.text=product(key);timing.text="Ready to collect" if ready_jobs else "Next item in "+machine.time_text(machine.seconds_left(job))
 batch.text="%d in this queue"%int(job.quantity) if int(job.quantity)>1 else ""
 if not changed and not redraw:return
 var fields:=key.split(".",true,1)
 if fields[0] in machine.Garment.STYLES:
  icon.present(machine.Garment.STYLES.find(fields[0]),1+["top","bottom","boots","hat"].find(fields[1]),false)
 elif fields[0]=="pigment":
  var idx:int=machine.Garden.COLORS.find(fields[1])
  icon.pigment(machine.Garden.SWATCHES[idx] if idx>=0 else Style.LINE)
 elif fields[1] in machine.MATERIALS:icon.present(machine.MATERIALS.find(fields[1]),0,true)
 else:icon.pigment(Style.LINE)

func move(direction:int) -> void:
 if not keys.is_empty():choose(keys[posmod(keys.find(selected)+direction,keys.size())])

func collect() -> void:
 if not ready_jobs or selected.is_empty() or machine.workshop.busy:return
 var job:Dictionary=orders(true).get(selected,{})
 if job.is_empty() or machine.seconds_left(job)>0:return
 machine.queue_pigment=selected.trim_prefix("pigment.") if selected.begins_with("pigment.") else ""
 machine.workshop.commit("collect",{"job":job.id})


func boundary() -> String:
 return str(machine.workshop.inventory.get("queue",{}).get("through",{}).get("refinery" if refinery else "fabricator",""))

func collect_all() -> void:
 if not ready_jobs or machine.workshop.busy or boundary().is_empty():return
 machine.queue_pigment=selected.trim_prefix("pigment.") if selected.begins_with("pigment.") else ""
 if refinery and machine.queue_pigment.is_empty():
  var pigments:=keys.filter(func(key):return key.begins_with("pigment."))
  if pigments.size()==1:machine.queue_pigment=pigments[0].trim_prefix("pigment.")
 machine.workshop.commit("collect",{"through":boundary(),"player_id":machine.workshop.inventory.player_id},"collect_all")
