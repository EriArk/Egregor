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

func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
 display=get_node("/root/GameDisplay")
 Input.joy_connection_changed.connect(_connection)

func _connection(id:int,connected:bool):
 if connected:return
 if device==id:_reset()
 if talk_pad==id:_release_talk()
 for key in faces.keys():
  if key.x==id:faces.erase(key)

func _notification(what):
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
  _reset();faces.clear()
  if talk_pad>=0 or talk_key:_release_talk()

func _context()->String:
 if not ship:
  var title=get_parent()
  if title.settings.visible:return "" if title.settings.listening>=0 else "settings"
  return "title"
 if not ship.cabin_ready or ship.suspended_for_focus or ship.transit_locked:return ""
 if ship.market_sheet and ship.market_sheet.visible:return "receipt"
 if ship.clan_visit:
  var phase:String=ship.clan_visit.space.page
  return "" if phase=="walk" else "clan/"+phase
 if ship.comms.visible:return "comms"
 if ship.paused:
  var menu=ship.menu
  if menu.page in ["photo","course"]:return ""
  if menu.page=="desktop" and is_instance_valid(menu.desktop_settings) and menu.desktop_settings.listening>=0:return ""
  return "pause/"+menu.page
 if ship.flight.market and ship.flight.market.modal:return "market"
 if ship.dock.visible:return "dock"
 if ship.computer.visible:return "terminal"
 if ship.fabricator.visible:return "fabricator"
 if ship.fitting.active:return "dye" if ship.dye.visible else "wardrobe"
 if ship.quick.visible:return "stations"
 if ship.crew.seat and not ship.crew.panel.camera_view:return "crew"
 if ship.walker.seated:
  if ship.instruments.page=="Local" and ship.instruments.chart.editing:return "waypoint"
  return ship.instruments.page
 if ship.eva.phase==ship.eva.Phase.LOCKER:return "locker"
 if ship.fishing.phase==ship.fishing.Phase.AQUARIUM:return "aquarium"
 if ship.fishing.phase!=ship.fishing.Phase.AWAY:return "fishing"
 if ship.galley.visible:
  return "galley" if ship.galley.step in [ship.galley.Step.MENU,ship.galley.Step.RESULT] else "cooking"
 if ship.mine.active:return "mining"
 if ship.survey.visible:return "survey"
 if ship.garden.active:return "garden"
 return ""

func _reset():
 held=-1;axes=Vector2.ZERO;device=-1;digital=false

func _send(button:int,down:bool,id:int):
 if context=="receipt" and button in [JOY_BUTTON_A,JOY_BUTTON_B]:
  if down and _context()=="receipt":ship.market_sheet.face(button==JOY_BUTTON_B)
  return
 if context=="market" and button in [JOY_BUTTON_A,JOY_BUTTON_B] and _context()=="market":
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
 if page in ["","galley","cooking","mining","fishing","garden","waypoint","comms"]:return false
 if page=="market":
  var festival=ship.flight.market.desk.festival
  if festival.visible and festival.mode in ["gallery","rings"] and (festival.training or festival.wallet.playable()):return false
 if page=="title" and not get_parent().visible:return false
 var nav:InputEventKey=e.duplicate()
 nav.keycode=arrow;nav.physical_keycode=arrow;nav.unicode=0;nav.key_label=arrow
 dispatching=true
 get_viewport().push_input(nav,true)
 dispatching=false
 return true

func _input(e:InputEvent):
 if not dispatching and ship and not ship.clan_visit and (e is InputEventKey or e is InputEventJoypadButton) and _talk_input(e):
  get_viewport().set_input_as_handled();return
 if not dispatching and e is InputEventKey and _menu_key(e):
  get_viewport().set_input_as_handled();return
 if dispatching or not (e is InputEventJoypadButton or e is InputEventJoypadMotion):return
 # Route releases according to the original press even if that press changed
 # the layout or closed a menu. Never send a stray release to the new page.
 if e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_A,JOY_BUTTON_B]:
  var id:=Vector2i(e.device,e.button_index)
  if not e.pressed and faces.has(id):
   var prior=faces[id];faces.erase(id)
   if prior[0]==_context():_send(prior[1],false,e.device)
   get_viewport().set_input_as_handled();return
 var page:=_context()
 if page!=context:_reset();context=page
 if page=="":return
 if ship:ship.prompts._input(e)
 if e is InputEventJoypadButton and e.button_index in [JOY_BUTTON_A,JOY_BUTTON_B]:
  if not e.pressed:return
  var id:=Vector2i(e.device,e.button_index)
  if not faces.has(id):
   var key:int=e.button_index
   if display.south_accept(e.device):key=1-key
   faces[id]=[page,key]
   _send(key,true,e.device)
  get_viewport().set_input_as_handled();return
 if e is InputEventJoypadMotion:
  if page in ["waypoint","fishing","cooking","mining"]:return
  if e.axis not in [JOY_AXIS_LEFT_X,JOY_AXIS_LEFT_Y]:return
  get_viewport().set_input_as_handled()
  if digital:return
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

func _process(_dt:float):
 _talk_tick()
 if held<0:return
 if context!=_context():_reset();return
 var now:=Time.get_ticks_msec()
 if now>=repeat_at:
  repeat_at=now+INTERVAL
  _pulse()
