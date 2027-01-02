# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Last child of the active scene. Translate only menu input, before individual
## controls (and Godot's own focus navigation) see the raw stream of axis events.
const PRESS:=.52
const RELEASE:=.30
const DELAY:=410
const INTERVAL:=155
const DIRECTIONS=[JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_DOWN]
var ship
var display
var device:=-1
var axes:=Vector2.ZERO
var held:=-1
var repeat_at:=0
var digital:=false
var dispatching:=false
var faces:={}
var context:=""
const Pointer=preload("menu_pointer.gd")
var pointer:=Pointer.new()
var sheet:=""
# A stick held across a sheet change must return on that same device.
# An X-axis idle sample does not mean a held Y axis is neutral.
var wait_left:Dictionary={}
var last_pad:=-1
var awake:=true
var tuning:=false

func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
 display=get_node("/root/GameDisplay")
 var overlay:=CanvasLayer.new()
 overlay.layer=160;add_child(overlay)
 pointer.nav=self;overlay.add_child(pointer)
 Input.joy_connection_changed.connect(_connection)

func _connection(id:int,connected:bool):
 if connected:return
 wait_left.erase(id)
 if device==id:_reset()
 if last_pad==id:last_pad=-1
 pointer.disconnect_pad(id)
 if talk_pad==id:_release_talk()
 for key in faces.keys():
  if key.x==id:faces.erase(key)

func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_IN:awake=true
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
  if tuning and is_instance_valid(ship):ship.computer.receiver.tuner.release_pointer()
  awake=false;tuning=false;_reset();wait_left.clear();faces.clear();pointer.reset();sheet=""
  if talk_pad>=0 or talk_key:_release_talk()

func _context()->String:
 if not awake or (ship!=null and not is_instance_valid(ship)):return ""
 if not ship:
  var title=get_parent()
  if not title or not title.visible:return ""
  if title.settings.visible:return "" if title.settings.listening>=0 else "settings"
  return "title"
 if not ship.cabin_ready or ship.suspended_for_focus or ship.transit_locked:return ""
 if ship.get(&"speech") and ship.speech.visible:return "talk"
 if ship.get(&"picture_picker") and ship.picture_picker.visible:return ""
 if ship.market_sheet and ship.market_sheet.visible:return "receipt"
 if ship.clan_visit:
  var phase:String=ship.clan_visit.space.page
  return "" if phase=="walk" else "clan/"+phase
 if ship.comms.visible:return "comms"
 if ship.paused:
  var menu=ship.menu
  if menu.page=="course":
   # Only an open academy selector borrows the sticks. The parkour
   # course and actual flying own the camera, including R3 to retry.
   if not is_instance_valid(menu.course) or not menu.course.has_method(&"menu_surface"):return ""
   return "pause/course" if menu.course.menu_surface()!="" else ""
  if menu.page=="" or (menu.page=="photo" and menu.photo.rendering):return ""
  if menu.page=="photo" and menu.hud_hidden:return "pause/viewfinder"
  if menu.page=="desktop" and is_instance_valid(menu.desktop_settings) and menu.desktop_settings.listening>=0:return ""
  return "pause/"+menu.page
 if ship.companion.panel.visible:return "companion"
 if ship.frontier.active:
  var v=ship.frontier
  if v.waterfront.operating:return "winch"
  if v.recording.watching:return ""
  if v.commission.bench:return "workshop"
  return "island" if v.panel and v.panel.menu_visible() else ""
 if ship.flight.market and ship.flight.market.modal:return "market"
 if ship.dock.visible:return "dock"
 if ship.computer.visible:return "terminal"
 if ship.fabricator.visible:return "fabricator"
 if ship.fitting.active:return "dye" if ship.dye.visible else "wardrobe"
 if ship.quick.visible:return "stations"
 if ship.crew.seat and not ship.crew.panel.camera_view:return "crew"
 if ship.walker.seated:
  if ship.instruments.page=="Local" and ship.instruments.chart.editing and ship.instruments.chart.field_controls():return "waypoint"
  return ship.instruments.page
 if ship.eva.phase==ship.eva.Phase.LOCKER:return "locker"
 if ship.fishing.phase==ship.fishing.Phase.AQUARIUM:return "aquarium"
 if ship.fishing.phase==ship.fishing.Phase.LANDED:return "catch"
 if ship.fishing.phase!=ship.fishing.Phase.AWAY:return "fishing"
 if ship.galley.visible:
  return "galley" if ship.galley.step in [ship.galley.Step.MENU,ship.galley.Step.RESULT] or ship.galley.leaving else "cooking"
 if ship.mine.active:return "mining"
 if ship.survey.visible:return "survey"
 if ship.garden.active:return "garden"
 return ""

# A slot may change within one menu. A receipt, an editor or a different
# page is another input owner, even when it reuses the same Control.
func surface(p:="")->String:
 if p=="":p=_context()
 if p.begins_with("clan/"):return ship.clan_visit.space.input_surface()
 match p:
  "pause/campus":return p+"/"+ship.day.desk.surface()
  "receipt":return ship.market_sheet.input_surface()
  "market":
   var desk=ship.flight.market.desk
   for screen in [desk.services,desk.exchange,desk.festival]:
    if screen.visible:return "market/"+screen.input_surface()
  "settings","pause/desktop":
   var board=ship.menu.desktop_settings if ship else get_parent().settings
   if is_instance_valid(board):
    var language:bool=board.picker and board.picker.panel.visible
    return "%s/%s/%s/%s/%s/%s"%[p,board.tab,board.editing,board.section,board.page,language]
  "title":
   var title=get_parent()
   if not title.get(&"editor"):return p+"/"+title.mode
   var language:bool=title.settings.title_picker and title.settings.title_picker.panel.visible
   return "%s/%s/%s/%s/%s/%s"%[p,title.mode,language,title.news.overlay.visible,title.keys.visible,title.editor.group]
  "comms":return p+"/"+ship.comms.input_surface()
  "talk":return p+"/"+str(ship.speech.stamp)
  "fabricator":
   var printer=ship.fabricator
   return "%s/%d/%s/%s"%[p,printer.page,printer.processor,not printer.print_quote.is_empty()]
  "pause/training":return p+"/"+str(ship.menu.training_tab)
  "pause/course":return p+"/"+ship.menu.course.menu_surface()
  "pause/journal":
   var journal=ship.menu.journal
   return "%s/%s/%s/%s"%[p,journal.tab,journal.mode,journal.letter.visible]
  "pause/inventory":
   var bag=ship.menu.pockets
   return p+"/"+bag.group+"/"+str(not bag.confirming.is_empty())
  "pause/wiki":
   var wiki=ship.menu.wiki
   return p+"/"+wiki.input_surface()
  "winch":
   var drive=ship.frontier.waterfront.drive
   return "%s/%d/%d"%[p,drive.stage,drive.state]
  "island":return p+"/"+str(ship.frontier.menu_stamp)+"/"+str(ship.frontier.confirm)
  "companion":return p+"/"+ship.companion.panel.screen+"/"+str(ship.companion.panel.keys.visible)
  "terminal":return p+"/"+ship.computer.input_surface()
  "Chart","Local","waypoint":
   var chart=ship.instruments.chart
   var ticket=chart.ticket
   return "%s/%s/%s/%s/%s/%s/%s/%s/%s/%s/%s/%s"%[p,chart.places,ticket.active,chart.archive.active,
    chart.directory.search.active,chart.sounding!=null,chart.composing(),
    ticket.editor.mode if ticket.editor.active else "",not ticket.armed.is_empty(),chart.directory.comparing,
    chart.remote,chart.pointer_pos.is_finite()]
  "galley":return "%s/%s/%s/%s"%[p,ship.galley.step,ship.galley.leaving,ship.galley.rations]
  "aquarium":
   var tank=ship.fishing.aquarium
   return "%s/%s/%s"%[p,tank.watching,tank.releasing]
  "dock":return p+"/"+str(ship.dock.inspection!=null)
  "wardrobe":return "%s/%s/%s"%[p,ship.parts.visible,ship.cards.visible]
 return p

func atlas()->bool:return context in ["Chart","Local","waypoint"]

func can_open_scope()->bool:
 if not atlas() or context=="waypoint":return false
 var chart=ship.instruments.chart
 return chart.field_controls() and not chart.composing()

func can_switch()->bool:
 if context in ["clan/build","pause/course"]:return false
 if context=="terminal":
  if tuning:return true
  var pc=ship.computer
  if pc.get("dock_rig") and pc.dock_rig.visible:return true
  if pc.splitter.visible or pc.engineering.visible or pc.papers.visible:return false
  # The catalogue has its own sheet. R3 can scroll rows there, but
  # review and delivery never borrow a button from the question.
  if pc.boutique.visible:return not pc.boutique.cover.visible
  return pc.desk.themed and pc.sheet.visible and pc.page!=pc.PORT_MAP
 # R3 already means Help at the physical splitter console.
 return context not in ["terminal","crew","Ship","Power","Contacts","Modules","Scope","Drive","Radio","Contact","Flight service","Fire control"]

func _sync():
 var page:=_context()
 var address:=surface(page) if page!="" else ""
 if address!=sheet:
  if context=="island" and ship and ship.frontier.panel:ship.frontier.panel.reset()
  if context=="winch" and ship:ship.frontier.waterfront.drive.reset_contacts()
  if atlas() and is_instance_valid(ship):ship.instruments.chart.release_pointer()
  if tuning and is_instance_valid(ship):ship.computer.receiver.tuner.release_pointer()
  tuning=page=="terminal" and ship.computer.receiver.scanning()
  if not digital and held>=0 and device>=0:wait_left[device]=axes
  _reset();context=page;sheet=address
 if page=="" and pointer.page=="":return
 var prefs:Dictionary=ship.preferences.values if ship else get_parent().settings.prefs.values
 var ui:=address
 if page in ["cooking","fishing","mining","clan/build","pause/viewfinder"]:ui=""
 var borrowed:=atlas() or tuning or page in ["comms","pause/photo","pause/travel","wardrobe","dye"]
 if page=="title" and get_parent().mode=="editor":borrowed=true
 if page=="pause/wiki" and ship.menu.wiki.library.visible:borrowed=true
 if page=="market":
  var festival=ship.flight.market.desk.festival
  if festival.visible and festival.round_controls():ui=""
 if ui!="" or pointer.page!="":
  pointer.scope(ui,borrowed,prefs,last_pad)

func _reset():
 held=-1;axes=Vector2.ZERO;device=-1;digital=false

func _send(button:int,down:bool,id:int):
 if context=="receipt" and button in [JOY_BUTTON_A,JOY_BUTTON_B]:
  if down and _context()=="receipt":ship.market_sheet.face(button==JOY_BUTTON_B)
  return
 if context=="market" and button in [JOY_BUTTON_A,JOY_BUTTON_B] and _context()=="market":
  var festival=ship.flight.market.desk.festival
  if festival.visible and festival.round_controls() and not festival._round_active():return
  if down:ship.flight.market.desk.face(button==JOY_BUTTON_B,id)
  return
 var e:=InputEventJoypadButton.new()
 e.button_index=button;e.device=id;e.pressed=down
 dispatching=true
 get_viewport().push_input(e,true)
 dispatching=false

func _pulse():
 var key:=held
 var id:=device
 _send(DIRECTIONS[key],true,id)
 _send(DIRECTIONS[key],false,id)

func _axis(axis:int,value:float)->int:
 axes[axis]=value
 var dominant:=0 if absf(axes.x)>absf(axes.y) else 1
 if held>=0:
  var current:=held/2
  var signed_value:=axes[current]*(1 if held%2 else -1)
  if signed_value>RELEASE and absf(axes[dominant])<signed_value+.22:return held
 if absf(axes[dominant])<PRESS:return -1
 return dominant*2+int(axes[dominant]>0)

# Intercept Select before the different on-foot, EVA and cockpit handlers.
# A tap is replayed once. L1+Select goes straight to flight controls.
const HOLD_MS:=280
var talk_pad:=-1
var talk_at:=0
var talk_key:=false
var talk_started:=false
var talk_epoch:=-1

func _release_talk():
 talk_at=0;talk_pad=-1;talk_key=false;talk_started=false;talk_epoch=-1
 if is_instance_valid(ship) and is_instance_valid(ship.comms):
  ship.comms.link.push_talk(false)

func _can_talk()->bool:
 var link=ship.comms.link
 return link.prefs.push and link.can_speak() and not ship.suspended_for_focus and (not ship.paused or ship.comms.visible)

func _talk_input(e:InputEvent)->bool:
 var link=ship.comms.link
 if not link.prefs.push and not talk_key and talk_pad<0:return false
 if e is InputEventKey and (e.physical_keycode or e.keycode) and (e.physical_keycode if e.physical_keycode else e.keycode)==ship.comms.talk_key():
  if not e.pressed:
   if not talk_key:return false
   talk_key=false
   if not talk_started:link.push_talk(false)
   return true
  if not _can_talk() or e.ctrl_pressed or e.alt_pressed or e.meta_pressed:return false
  if not e.echo:
   talk_epoch=link._voice_epoch;talk_key=true;link.push_talk(true)
  return true
 if not e is InputEventJoypadButton or e.button_index!=JOY_BUTTON_BACK:return false
 if e.pressed:
  if not _can_talk() or ship.modifier or Input.is_joy_button_pressed(e.device,JOY_BUTTON_LEFT_SHOULDER):return false
  if talk_pad<0:
   talk_pad=e.device;talk_at=Time.get_ticks_msec();talk_epoch=link._voice_epoch
  return true
 if talk_pad<0 or e.device!=talk_pad:return false
 var tap=not talk_started and Time.get_ticks_msec()-talk_at<HOLD_MS and talk_epoch==link._voice_epoch and _can_talk()
 talk_pad=-1;talk_started=false
 if not talk_key:link.push_talk(false)
 if tap and not ship.comms.visible:
  _send(JOY_BUTTON_BACK,true,e.device)
  _send(JOY_BUTTON_BACK,false,e.device)
 return true

func _talk_tick():
 if talk_pad<0 and not talk_key:return
 var link=ship.comms.link
 if talk_epoch!=link._voice_epoch or not _can_talk():
  _release_talk();return
 if talk_pad>=0 and not talk_started and Time.get_ticks_msec()-talk_at>=HOLD_MS:
  talk_started=true;link.push_talk(true)

# Confine PC navigation to menu focus. Leave text entry, live mini-games,
# the helm and the remapping listener in full control of physical keys.
func _menu_key(e:InputEventKey) -> bool:
 if e.alt_pressed or e.ctrl_pressed or e.meta_pressed:return false
 var key:=e.physical_keycode if e.physical_keycode else e.keycode
 var arrow:int={KEY_W:KEY_UP,KEY_S:KEY_DOWN,KEY_A:KEY_LEFT,KEY_D:KEY_RIGHT}.get(key,0)
 if not arrow:return false
 var focus:=get_viewport().gui_get_focus_owner()
 if ship and ship.clan_visit:focus=ship.clan_visit.viewport.gui_get_focus_owner()
 if focus is LineEdit or focus is TextEdit:return false
 var page:=_context()
 if page in ["","galley","cooking","mining","fishing","garden","waypoint","comms","pause/photo","pause/viewfinder","clan/build"]:return false
 if page in ["Chart","Local"] and ship.instruments.chart.field_controls():return false
 if page=="market":
  var festival=ship.flight.market.desk.festival
  if festival.visible and festival.round_controls():return false
 if page=="title" and not get_parent().visible:return false
 var nav:InputEventKey=e.duplicate()
 nav.keycode=arrow;nav.physical_keycode=arrow;nav.unicode=0;nav.key_label=arrow
 dispatching=true
 get_viewport().push_input(nav,true)
 dispatching=false
 return true

func _dialogue(e:InputEvent):
 if ship and ship.speech.visible:ship.speech.handle(e)
 get_viewport().set_input_as_handled()

func _input(e:InputEvent):
 if dispatching or pointer.in_pointer_call:
  if context=="talk":_dialogue(e)
  return
 if not awake:return
 if ship and not ship.clan_visit and (e is InputEventKey or e is InputEventJoypadButton) and _talk_input(e):
  get_viewport().set_input_as_handled();return
 if not dispatching and e is InputEventKey and _menu_key(e):
  get_viewport().set_input_as_handled();return
 if e is InputEventJoypadButton and e.pressed:last_pad=e.device
 elif e is InputEventJoypadMotion and absf(e.axis_value)>.35:last_pad=e.device
 elif e is InputEventKey or e is InputEventMouseButton or e is InputEventScreenTouch:last_pad=-1
 _sync()
 var joy:=e is InputEventJoypadButton or e is InputEventJoypadMotion
 if ship and context!="" and (joy or context=="talk"):ship.prompts._input(e)
 var accept:int=JOY_BUTTON_A if joy and display.south_accept(e.device) else JOY_BUTTON_B
 if pointer.consume(e,accept):
  get_viewport().set_input_as_handled();return
 if not joy:
  if context=="talk":_dialogue(e)
  return
 # Route releases according to the original press even if that press changed
 # the layout or closed a menu. Never send a stray release to the new page.
 if e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_A,JOY_BUTTON_B]:
  var id:=Vector2i(e.device,e.button_index)
  if not e.pressed and faces.has(id):
   var prior=faces[id];faces.erase(id)
   if prior[0]==sheet:_send(prior[1],false,e.device)
   get_viewport().set_input_as_handled();return
 var page:=context
 if e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y] and wait_left.has(e.device):
  var blocked:Vector2=wait_left[e.device]
  blocked[e.axis]=e.axis_value
  if maxf(absf(blocked.x),absf(blocked.y))<RELEASE:wait_left.erase(e.device)
  else:wait_left[e.device]=blocked
 if page=="":return
 if e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_A,JOY_BUTTON_B]:
  if not e.pressed:return
  var id:=Vector2i(e.device,e.button_index)
  if not faces.has(id):
   var key:int=e.button_index
   if display.south_accept(e.device):key=1-key
   faces[id]=[sheet,key]
   _send(key,true,e.device)
  get_viewport().set_input_as_handled();return
 # These tools have a physical ratchet. Normalise A/B and the pointer,
 # then let the original threshold and neutral crossing own each notch.
 if page in ["winch","workshop"]:return
 if e is InputEventJoypadMotion:
  if page in ["waypoint","fishing","cooking","mining","pause/photo","pause/viewfinder","clan/build"]:return
  if page=="market":
   var festival=ship.flight.market.desk.festival
   if festival.visible and festival.round_controls():return
  if atlas() and ship.instruments.chart.field_controls() and not ship.instruments.chart.sounding:return
  if e.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:return
  get_viewport().set_input_as_handled()
  if digital or wait_left.has(e.device):return
  if e.device!=device:
   if absf(e.axis_value)<PRESS:return
   _reset();device=e.device
  var dir:=_axis(e.axis,e.axis_value)
  if dir==held:return
  held=dir
  if held>=0:
   repeat_at=Time.get_ticks_msec()+DELAY;_pulse()
  get_viewport().set_input_as_handled()
 elif e.button_index in DIRECTIONS:
  var dir:=DIRECTIONS.find(e.button_index)
  if e.pressed:
   if digital and held==dir and device==e.device:
    get_viewport().set_input_as_handled();return
   digital=true;held=dir;device=e.device;repeat_at=Time.get_ticks_msec()+DELAY
  elif digital and device==e.device and held==dir:_reset()
 if page=="talk" and e is InputEventJoypadButton:_dialogue(e)

func _process(dt:float):
 _talk_tick()
 _sync()
 pointer.advance(dt)
 if held<0:return
 if context!=_context():_reset();return
 var now:=Time.get_ticks_msec()
 if now>=repeat_at:
  repeat_at=now+INTERVAL
  _pulse()
