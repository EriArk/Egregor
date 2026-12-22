# SPDX-License-Identifier: GPL-3.0-or-later
extends PanelContainer
## The local cabin remains private. A remote pilot sees the captain's instruments.
const Deck=preload("res://addons/avatar/deck_ui.gd")
var crew
var title:=Label.new()
var task:=Label.new()
var hint:=Label.new()
var cursor:=0
var previous_jobs:=[]
var port:=0
var choices:=[]
var camera_view:=false
var readouts:=Control.new()
var previous_camera:Camera3D
var shoulder:Camera3D
var local_body:Node3D
var idle_display:Node3D

func setup(stations):
 crew=stations;hide()
 set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
 grow_horizontal=Control.GROW_DIRECTION_BOTH;grow_vertical=Control.GROW_DIRECTION_BEGIN
 offset_top=-144;offset_bottom=-22;offset_left=-311;offset_right=311
 Deck.panel(self,20,10)
 var box=VBoxContainer.new();add_child(box)
 readouts.custom_minimum_size=Vector2(0,38);readouts.mouse_filter=Control.MOUSE_FILTER_IGNORE
 readouts.draw.connect(_draw_readouts)
 for row in [title,task,hint]:
  if row==task:box.add_child(readouts)
  box.add_child(row);row.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  row.clip_text=true;row.add_theme_font_size_override("font_size",21 if row==task else 16)
  row.add_theme_color_override("font_color",Deck.INK if row==task else (Deck.AQUA if row==title else Deck.MUTED))

func _draw_readouts():
 var s=crew.telemetry
 if not s.has("systems"):return
 var sys=s.systems
 var values=[s.shield,sys[0],sys[2],sys[3],sys[1]]
 var colors=[Deck.AQUA,Deck.GOLD,Deck.AQUA,Deck.LILAC,Deck.ROSE if sys[1]>=80 else Deck.AQUA]
 var icons=["shield","ship","boost","focus","power"]
 var units=["SHD","Hull","ENG","WEP","Heat"]
 if crew.seat==3 and s.kite:
  values[2]=s.cell;units[2]="Cell"
  values[3]=s.hull;units[3]="Kite"
 for i in 5:
  var width:=readouts.size.x/5.
  var x:=width*i
  var ink:Color=colors[i]
  if i<2 and values[i]<25:ink=Deck.ROSE
  Deck.Icons.draw(readouts,icons[i],Vector2(x+14,16),20,ink)
  readouts.draw_string(ThemeDB.fallback_font,Vector2(x+29,20),"%s %d"%[units[i],roundi(values[i])],HORIZONTAL_ALIGNMENT_LEFT,width-30,15,Deck.INK)
  readouts.draw_rect(Rect2(x+6,29,width-15,4),Deck.LINE)
  readouts.draw_rect(Rect2(x+6,29,(width-15)*clampf(values[i]*.01,0,1),4),ink)

func begin():
 cursor=0;port=0;previous_jobs=[];show()
 previous_camera=get_viewport().get_camera_3d()
 if crew.seat<3:
  shoulder=Camera3D.new()
  var base=crew.seats[crew.seat-1]
  base.add_child(shoulder);crew.ship.Exterior.configure_camera(shoulder,true)
  shoulder.position=Vector3(0,1.285,.16)
  shoulder.fov=73;shoulder.rotation.x=-.062
  # Hide only this viewport's avatar. The network pose stays seated.
  var body=crew.ship.walker
  if is_instance_valid(body) and body.visible:
   local_body=body;body.hide()
  idle_display=base.get_node("Console/Idle")
  idle_display.hide()
  shoulder.make_current()
 update_labels()

func finish():
 hide();stop_view()
 if is_instance_valid(idle_display):idle_display.show()
 idle_display=null
 if is_instance_valid(local_body):local_body.show()
 local_body=null
 if is_instance_valid(shoulder):
  if is_instance_valid(previous_camera):previous_camera.make_current()
  shoulder.queue_free();shoulder=null

func stop_view():
 if not camera_view:return
 crew.wing.hide();camera_view=false
 if is_instance_valid(previous_camera):previous_camera.make_current()

func tick(dt:float):
 var s=crew.telemetry
 if crew.seat!=3 or not s or not s.kite or int(s.sector)!=crew.ship.flight.avionics.sector:
  stop_view()
 else:
  var f=crew.wing
  var k=s.kite
  var q=Quaternion(k[3],k[4],k[5],k[6])
  if q.length_squared()<.98 or q.length_squared()>1.02:return
  var pose=Transform3D(Basis(q.normalized()),crew.ship.flight.avionics.ORIGINS[int(s.sector)]+Vector3(k[0],k[1],k[2]))
  if not camera_view:
   if not f.camera:f.build()
   f.transform=pose;camera_view=true
   if not crew.ship.bay.mirror:f.show();f.camera.make_current()
  if crew.ship.bay.mirror:
   if not crew.ship.bay.view.current:
    crew.ship.bay.align_guide()
    crew.ship.bay.view.make_current()
  else:f.transform=f.transform.interpolate_with(pose,1.-exp(-dt*15))
 if Time.get_ticks_msec()>=crew.next_update:
  crew.next_update=Time.get_ticks_msec()+120;update_labels()

func update_labels():
 var state=crew.telemetry
 readouts.visible=state.has("systems");readouts.queue_redraw()
 choices=[]
 var pad=crew.ship.prompts.gamepad
 var yes=crew.ship.prompts.menu_key(true)
 var back=crew.ship.prompts.menu_key(false)
 hint.text=back+"   Stand up" if pad else "Esc   Stand up"
 if not state or crew.roles[crew.seat]!=crew.net.visit:
  title.text="CREW LINK";task.text="Requesting station…";return
 var a=crew.ship.flight.avionics
 var owners=crew.duties(crew.roles)
 var nav=owners[1]==crew.net.visit
 var power=owners[2]==crew.net.visit
 var wing=crew.seat==3
 var region=crew.ship.flight.Regions.NAMES[int(state.sector)]
 var p=state.pips
 if [nav,power]!=previous_jobs:
  previous_jobs=[nav,power];cursor=0
 title.text=("NAV + SYS" if nav and power else crew.TITLES[crew.seat].to_upper())+"   /   "+region.left(16)

 if nav:
  var id=a.Regions.BERTH_CONTACT[port]
  choices.append([crew.COURSE,id,"Plot   ·   "+a.CATALOG[id].name])
 if power:
  for i in 3:choices.append([crew.POWER,i,"Power   +   "+a.BUSES[i]])
 var warning:=""
 if state.has("alert"):
  var v=state.alert
  if nav and v[7]:choices.append([crew.MARK,0,"Patrol marked  ·  %d s"%v[2] if v[2] else "Mark patrol for helm + Kite"])
  if power:
   choices.append([crew.INTERCEPT,0,"Intercept inbound" if v[0] else "Point defence  ·  Standby"])
   if v[3]:
    var part:String=a.plant.TITLES[int(v[3])-1]
    var action:="Bypass  ·  "+part+"  %d%%"%v[4]
    if v[6]:action=part+("  ·  Bridged %d s"%v[5] if v[5] else "  ·  Cooling %d s"%v[6])
    choices.append([crew.BYPASS,0,action])
    warning=part+"  %d%%"%v[4]
  if v[0]:
   warning="INBOUND   %d s"%v[0]
   if power:warning+="  ·  "+(crew.ship.prompts.button_name(JOY_BUTTON_Y) if pad else "F")+"  Intercept" if not v[1] else "  ·  Cooling"
  elif v[2] and v[7]:warning="MARK  %d s    ·    Patrol shield %d%%"%[v[2],a.npc_shield]
 if wing:
  if state.kite:
   var k=state.kite
   var gap=Vector3(k[8],k[9],k[10]).length()
   title.text="KITE    /    %d m    ·    %d m/s"%[gap,k[7]]
   if not state.has("systems"):title.text+="   ·   Cell %d%%   ·   Hull %d%%"%[state.cell,state.hull]
   choices.append([crew.RECOVER,0,"Returning to cradle" if k[11] else "Recall fighter"])
  elif a.sector==int(state.sector):choices.append([crew.LAUNCH,0,"Launch fighter"])
  else:task.text="Travel to "+region+" for the flight feed";return
 else:title.text+="   ·   SYS %d  ENG %d  WEP %d"%[p[0],p[1],p[2]]
 if warning:title.text=warning
 if not choices:return
 cursor=posmod(cursor,choices.size())
 task.text=("‹     "+choices[cursor][2]+"     ›") if choices.size()>1 else choices[cursor][2]
 var change=("← →   Task    " if choices.size()>1 else "")+("↑ ↓   Port    " if choices[cursor][0]==crew.COURSE else "")
 if wing and state.kite:
  var keys=crew.ship.prompts
  # The remote camera consumes raw helm inputs. The seated menu swaps A/B.
  yes=keys.button_name(JOY_BUTTON_B) if pad else "Enter"
  back=keys.button_name(JOY_BUTTON_A) if pad else "Esc"
  if crew.ship.bay.mirror:
   var bay=crew.ship.bay
   hint.text=yes+" "+bay.text("Recall")+"   "+back+" "+bay.text("Stand")
   if bay.waiting:task.text=bay.text(bay.OBSTRUCTED)
   if bay.L.current() in ["ja","zh_Hans"]:
    bay.L.apply_font(hint);bay.L.apply_font(task)
  else:hint.text=keys.glyph("kite_power")+" Thrust   "+keys.glyph("kite_brake")+" Brake   "+keys.glyph("kite_fire")+(" Lance   " if crew.wing.lance else " Pulse   ")+keys.glyph("kite_group")+" Switch   "+yes+" Recall   "+back+" Stand"
 else:hint.text=change+(yes+"   Confirm    "+back+"   Stand" if pad else "Enter   Confirm    Esc   Stand")
 if crew.notice and crew.notice!="Connecting…" and not crew.ship.bay.waiting:task.text=crew.ship.bay.text(crew.notice)

func handle(e):
 if e.is_action_pressed("cancel_ship") or (e is InputEventKey and e.is_action_pressed("ui_cancel")):
  crew.leave();return
 if not choices:return
 if crew.seat==3 and crew.telemetry.get("kite",[]) and crew.wing.switch_group(e):return
 var guard:bool=e is InputEventJoypadButton and e.button_index==JOY_BUTTON_Y and e.pressed
 guard=guard or (e is InputEventKey and e.physical_keycode==KEY_F and e.pressed and not e.echo)
 if guard and crew.telemetry.has("alert") and crew.telemetry.alert[0] and crew.duties(crew.roles)[2]==crew.net.visit:
  crew.send(crew.INTERCEPT);return
 var x=int(e.is_action_pressed("ui_right"))-int(e.is_action_pressed("ui_left"))
 var y=int(e.is_action_pressed("ui_down"))-int(e.is_action_pressed("ui_up"))
 if e.is_action_pressed("interact") or (e is InputEventKey and e.is_action_pressed("ui_accept")):
  crew.send(choices[cursor][0],choices[cursor][1])
 elif x or y:
  if x:cursor=posmod(cursor+x,choices.size())
  if y and choices[cursor][0]==crew.COURSE:port=posmod(port+y,crew.ship.flight.Regions.BERTH_CONTACT.size())
  crew.notice=""
 update_labels()
