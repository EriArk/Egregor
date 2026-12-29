# SPDX-License-Identifier: GPL-3.0-or-later
extends "vehicle_hud.gd"
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## Use the vehicle glass, scale and glyphs without the cabin or flight HUD.
const Hardware=preload("instrument_hardware.gd")
const Instrument=preload("repair_instrument.gd")
const YardParts=preload("res://scripts/yard_catalog.gd")
var e
func _process(_dt:float) -> void:
 e=home.eva
 visible=e.active and not home.paused
 if visible:queue_redraw()

func locker() -> void:
 var frame:=StyleBoxFlat.new();frame.bg_color=Color("0c2131f4")
 frame.set_corner_radius_all(24);frame.border_color=LINE;frame.set_border_width_all(2)
 draw_style_box(frame,Rect2(42,128,394,358))
 Icons.draw(self,"wardrobe",Vector2(90,179),32,JADE)
 label(Vector2(122,186),"AIRLOCK    /    EVA",20,JADE)
 label(Vector2(76,257),e.Suit.STYLES[e.style],46)
 label(Vector2(317,251),"0%d   /   02"%(e.style+1),19,ICE)
 for i in 2:
  draw_line(Vector2(76+i*165,284),Vector2(229+i*165,284),JADE if i==e.style else LINE,4,true)
 for i in 3:
  var y:=327.+i*43
  Icons.draw(self,["user","ship","work"][i],Vector2(89,y-6),24,JADE)
  label(Vector2(117,y),["Pressure helmet","Twin flight pack","Repair tool"][i],20)
 label(Vector2(76,458),e.message if e.message_time>0 else "Quick change   ·   For this spacewalk",17,ALERT if e.message_time>0 else ICE)

func on_socket()->bool:
 return e.phase in [e.Phase.WORK,e.Phase.SPACE] and e.task.has("id") and not e.task.has("contract")

func draw_tool(at:Vector2):
 var id:String=e.task.id
 var inside:bool=e.phase==e.Phase.WORK
 var target:int=int(home.flight.avionics.plant.FIELD_LIMIT) if inside else 100
 var title:String="Tool calibration" if e.calibrating else e.task.title
 var value:String="No wear" if e.calibrating else "%d%%   →   %d%%"%[floori(e.health(id)),target]
 var tone:=JADE if e.progress>0. else SUN
 Hardware.bezel(self,Rect2(at,Vector2(462,80)),16,Hardware.COPPER)
 Instrument.component(self,id,at+Vector2(44,40),24.,tone)
 label(at+Vector2(80,36),title,20,INK)
 label(at+Vector2(295,36),value,20,tone,HORIZONTAL_ALIGNMENT_RIGHT,145)
 Hardware.meter(self,Rect2(at+Vector2(81,50),Vector2(290,10)),e.progress,20,JADE)
 label(at+Vector2(375,61),"%d%%"%floori(e.progress*100),17,JADE,HORIZONTAL_ALIGNMENT_RIGHT,65)
 var lens:Camera3D=get_viewport().get_camera_3d()
 if inside and lens and not lens.is_position_behind(e.task.at):
  var p:Vector2=lens.unproject_position(e.task.at)/minf(size.x/1152.,size.y/648.)
  for i in 4:
   var a:=PI*.5*i+.3
   draw_arc(p,25,a,a+.96,16,GLASS,6,true)
   draw_arc(p,25,a,a+.96,16,tone,2,true)
  if e.progress>0.:draw_arc(p,31,-PI*.5,-PI*.5+TAU*e.progress,64,JADE,3,true)

func info_height(unit:float) -> float:
 var fixed:bool=home.prompts.bubble.visible and not home.prompts.tail.visible
 return maxf(146.,126./unit+48.) if fixed else maxf(105.,60./unit+48.)

func beacon(site:Dictionary,used:Array[Vector2]) -> void:
 var pos:Vector3=site.at
 var distance:float=pos.distance_to(e.at)
 if site==e.task or distance<.3 or used.size()>=7:return
 if site.has("sku") and distance>10. and e.camera.is_position_behind(pos):return
 if not site.has("gate") and not e.task.is_empty() and distance>6. and not site.has("sku"):return
 if site.has("sku") and e.field.exit_point.is_finite() and e.field.room=="":return
 var tint:=SUN if site.get("gate",false) else ICE if site.has("sku") else (SUN if site.has("id") else JADE)
 var direction:Vector3=e.camera.to_local(pos)
 var vec:=Vector2(direction.x,-direction.y)
 if vec.length()<.001:vec=Vector2.DOWN
 var xy:Vector2=e.camera.unproject_position(pos) if direction.z<-.05 else size*.5+vec.normalized()*size.x
 var p:=xy.clamp(Vector2(66,108),size-Vector2(66,128))
 # Do not draw the ship marker through a resource or over a working tool.
 if not site.has("gate") and absf(p.x-size.x*.425)<size.x*.15 and absf(p.y-size.y*.52)<size.y*.28:
  if site.has("sku") or e.task.has("sku") or e.task.has("id") or not e.approach.is_empty():return
 # Keep background contacts clear of the progress rail and active cue.
 # A doorway remains visible even when it needs to move above the rail.
 var unit:=minf(size.x/1152.,size.y/648.)
 var below:float=size.y-(info_height(unit)+(35 if on_socket() else 0))*unit
 if not e.task.is_empty() or not e.approach.is_empty() or e.message_time>0:
  if absf(p.x-size.x*.5)<231.*unit+56. and p.y+48.>below:
   if not site.has("gate"):return
   p.y=maxf(108.,below-48.)
 if xy!=p:
  var arrow:=(xy-p).normalized()
  draw_line(p+arrow*21,p+arrow*29,tint,3,true)
 for prior in used:
  if prior.distance_to(p)<60:return
 used.append(p)
 draw_circle(p,18,GLASS);rim(p,18,tint,1.6)
 var symbol:="ore" if site.has("sku") else ("work" if site.has("id") else "ship")
 if site.has("objective"):symbol=site.objective;tint=SUN
 elif site.has("gate"):symbol="exit"
 elif site.has("sku"):
  tint=YardParts.COLORS[site.sku]
  if site.sku in YardParts.SALVAGE or site.sku=="spares":symbol="cargo"
 Icons.draw(self,symbol,p,21,tint)
 var title:=str(site.get("direction",""))+"%d m"%ceili(distance)
 if site.has("sku") and distance>site.radius and Traits.value(Traits.current(home),"logistics","size_error",1.)<1.:
  title="%.1f m"%(distance-site.radius)
 var half:=56 if site.has("direction") else 30
 draw_rect(Rect2(p+Vector2(-half,22),Vector2(half*2,21)),GLASS)
 label(p+Vector2(-half,38),title,15,tint,HORIZONTAL_ALIGNMENT_CENTER,half*2)

# Show the NEXT traversable door, never a line through the wreck to the ship.
func return_beacon() -> Dictionary:
 var field=e.field
 if not field.room.is_empty():
  if field.detail.guide==field.exit_point and not field.detail.step.is_empty():return {}
  return {"at":field.exit_point,"gate":true,"direction":field.exit_label+"  "}
 if field.detail.contact>=0 and home.flight.avionics.world.orbital.ready():
  return {"at":e.HATCH,"gate":true,"objective":"ship","direction":"Ship  "}
 if field.exit_point.is_finite() and field.detail.guide!=field.exit_point:
  return {"at":field.exit_point,"gate":true,"direction":"Entry  "}
 return {}

func _draw() -> void:
 if not e or not e.active:return
 var unit:=minf(size.x/1152.,size.y/648.)
 var dim:=size/unit
 if e.phase==e.Phase.LOCKER:
  draw_set_transform(Vector2(0,(size.y-unit*648.)*.5),0,Vector2.ONE*unit)
  locker();return
 if e.phase==e.Phase.SPACE:
  var used:Array[Vector2]=[]
  var route=e.field.detail
  if route.guide.is_finite() and not e.task.has("contract"):
   beacon({"at":route.guide,"objective":route.step.symbol,"gate":true},used)
  var way:=return_beacon()
  if not way.is_empty():beacon(way,used)
  for site in e.targets:
   if site.has("contract"):continue
   if not e.field.room.is_empty() and not site.has("sku"):continue
   beacon(site,used)
  rim(size*.5,5,JADE,1.5)
 draw_set_transform(Vector2.ZERO,0,Vector2.ONE*unit)
 if e.phase!=e.Phase.WORK:
  rail(24,21,315,ICE)
  Icons.draw(self,"ship",Vector2(62,44),24,JADE)
  label(Vector2(86,51),"EVA    %d m/s     ·     %d / %d m"%[roundi(e.speed.length()),roundi(e.at.distance_to(e.HATCH)),int(e.LIMIT)],18)
  rail(dim.x-260,21,232,JADE)
  label(Vector2(dim.x-238,51),"Hull   %d%%    /    %s"%[roundi(home.flight.avionics.hull),e.Suit.STYLES[e.style]],19,JADE)
 if e.phase==e.Phase.SPACE and not e.field.zone.is_empty():
  var zone=e.field.zone
  var title:String=zone.name+"   /   "+(e.field.room if e.field.room!="" else ("Entry" if zone.kind=="wreck" else zone.plan.seams))
  rail(dim.x*.5-214,21,428,SUN)
  label(Vector2(dim.x*.5-202,51),title,18,SUN,HORIZONTAL_ALIGNMENT_CENTER,404)
  if e.field.detail.hint!="":
   var hint_at:=Vector2(dim.x*.5-209,73)
   draw_rect(Rect2(hint_at,Vector2(418,31)),GLASS)
   label(hint_at+Vector2(4,21),e.field.detail.hint,17,JADE,HORIZONTAL_ALIGNMENT_CENTER,410)
  if e.field.next_ready>0:
   var wait:int=e.field.next_ready
   var at:=Vector2(dim.x-246,99)
   draw_rect(Rect2(at-Vector2(8,21),Vector2(201,29)),GLASS)
   label(at,"Next cache   %d:%02d"%[floori(wait/60.),wait%60],17,ICE)
 var caption:=""
 var color:=JADE
 if e.phase==e.Phase.REEL:caption="Returning to airlock"
 elif e.message_time>0 and e.progress<=0.:caption=e.message
 elif e.task.has("contract"):
  color=SUN
  caption=e.task.title+("   ·   %d%%"%roundi(e.progress*100) if e.task.family=="power" else "")
 elif on_socket():
  draw_tool(Vector2(dim.x*.5-231,dim.y-info_height(unit)-35))
 elif e.task.has("sku"):caption=home.store.drift.destination(home,e.task)
 elif not e.approach.is_empty() and e.task.is_empty():
  var target:Dictionary=e.approach
  var title:String=home.store.drift.GOODS[target.sku][0] if target.has("sku") else target.title
  var remaining:float=e.at.distance_to(target.at)-target.radius-e.REACH
  caption=title+"   ·   Move %.1f m closer"%maxf(.1,remaining)
  color=ICE
 if caption!="":
  var p:=Vector2(dim.x*.5-231,dim.y-info_height(unit))
  rail(p.x,p.y,462,color)
  label(p+Vector2(12,30),caption,20,color,HORIZONTAL_ALIGNMENT_CENTER,438)
  if e.progress>0.:draw_line(p+Vector2(14,44),p+Vector2(14+434*e.progress,44),JADE,6,true)
