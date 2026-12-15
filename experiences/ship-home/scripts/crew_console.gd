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
var previous_camera:Camera3D
var shoulder:Camera3D

func setup(stations):
 crew=stations;hide()
 set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
 grow_horizontal=Control.GROW_DIRECTION_BOTH;grow_vertical=Control.GROW_DIRECTION_BEGIN
 offset_top=-144;offset_bottom=-22;offset_left=-311;offset_right=311
 Deck.panel(self,20,10)
 var box=VBoxContainer.new();add_child(box)
 for row in [title,task,hint]:
  box.add_child(row);row.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
  row.clip_text=true;row.add_theme_font_size_override("font_size",21 if row==task else 16)
  row.add_theme_color_override("font_color",Deck.INK if row==task else (Deck.AQUA if row==title else Deck.MUTED))

func begin():
 cursor=0;port=0;previous_jobs=[];show()
 previous_camera=get_viewport().get_camera_3d()
 if crew.seat<3:
  shoulder=Camera3D.new()
  var base=crew.seats[crew.seat-1]
  base.add_child(shoulder);crew.ship.Exterior.configure_camera(shoulder,true)
  shoulder.position=Vector3(.52 if crew.seat==1 else -.52,1.49,.91)
  shoulder.fov=69;shoulder.look_at(base.to_global(Vector3(.06 if crew.seat==1 else -.06,1.01,-.28)))
  shoulder.make_current()
 update_labels()

func finish():
 hide();stop_view()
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
   f.transform=pose;f.show();f.camera.make_current();camera_view=true
  f.transform=f.transform.interpolate_with(pose,1.-exp(-dt*15))
 if Time.get_ticks_msec()>=crew.next_update:
  crew.next_update=Time.get_ticks_msec()+120;update_labels()

func update_labels():
 var state=crew.telemetry
 choices=[]
 var pad=crew.ship.prompts.gamepad
 hint.text="B   Stand up" if pad else "Esc   Stand up"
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
 Deck.mark(self,"ship" if wing else ("chart" if nav else "power"))
 if nav:
  var id=a.Regions.BERTH_CONTACT[port]
  choices.append([crew.COURSE,id,"Plot   ·   "+a.CATALOG[id].name])
 if power:
  for i in 3:choices.append([crew.POWER,i,"Power   +   "+a.BUSES[i]])
 if wing:
  if state.kite:
   var k=state.kite
   var gap=Vector3(k[8],k[9],k[10]).length()
   title.text="KITE     /     %d m     ·     %d m/s     ·     Cell %d%%     ·     Hull %d%%"%[gap,k[7],state.cell,state.hull*4]
   choices.append([crew.RECOVER,0,"Returning to cradle" if k[11] else "Recall fighter"])
  elif a.sector==int(state.sector):choices.append([crew.LAUNCH,0,"Launch fighter"])
  else:task.text="Travel to "+region+" for the flight feed";return
 else:title.text+="   ·   SYS %d  ENG %d  WEP %d   ·   Shield %d"%[p[0],p[1],p[2],state.shield]
 if not choices:return
 cursor=posmod(cursor,choices.size())
 task.text=("‹     "+choices[cursor][2]+"     ›") if choices.size()>1 else choices[cursor][2]
 var change=("← →   Task    " if choices.size()>1 else "")+("↑ ↓   Port    " if choices[cursor][0]==crew.COURSE else "")
 if wing and state.kite:change="L2   Thrust    R1   Brake    " if pad else "W   Thrust    Tab   Brake    "
 hint.text=change+("A   Confirm    B   Stand" if pad else "Enter   Confirm    Esc   Stand")
 if crew.notice and crew.notice!="Connecting…":task.text=crew.notice

func handle(e):
 if e.is_action_pressed("cancel_ship") or (e is InputEventKey and e.is_action_pressed("ui_cancel")):
  crew.leave();return
 if not choices:return
 var x=int(e.is_action_pressed("ui_right"))-int(e.is_action_pressed("ui_left"))
 var y=int(e.is_action_pressed("ui_down"))-int(e.is_action_pressed("ui_up"))
 if e.is_action_pressed("interact") or (e is InputEventKey and e.is_action_pressed("ui_accept")):
  crew.send(choices[cursor][0],choices[cursor][1])
 elif x or y:
  if x:cursor=posmod(cursor+x,choices.size())
  if y and choices[cursor][0]==crew.COURSE:port=posmod(port+y,crew.ship.flight.Regions.BERTH_CONTACT.size())
  crew.notice=""
 update_labels()
