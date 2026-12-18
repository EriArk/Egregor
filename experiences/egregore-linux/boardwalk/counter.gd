# SPDX-License-Identifier: GPL-3.0-or-later
extends CanvasLayer
## UI adapter for the same SDK checkout, dialogue and festival clients as Crates.
## Created only while ashore. No second walker, login, world session or event loop.
const Market=preload("res://market/plaza/scripts/service_menu.gd")
const Games=preload("festival_controls.gd")
const Dialogue=preload("res://market/plaza/scripts/conversation.gd")
const Lines=preload("res://market/plaza/scripts/resident_lines.gd")
var square
var ship
var services:=Market.new()
var festival:=Games.new()
var dialogue:=Dialogue.new()
var visits:Dictionary={}
var service_camera:=Camera3D.new()
var modal:=false
var cue
var prior_mouse:int
var exchange=preload("exchange.gd").new()
# The fitting booth owns an isolated visual copy. Never modify the live rig
# or send a try-on outfit to other visitors as a wardrobe change.
var visitor:Node:
 get:return self
var anchor:=Node3D.new()
var fallback:=Node3D.new()
var visual:Node3D
var fitting_pose:=false
var locomotion:Node
var worn_items:Array=[]
var active_pad:=-1
var effects_toggle:=CheckButton.new()
var panel:=Control.new()

func _ready() -> void:
 ship=square.ship;layer=12;cue=ship.prompts
 square.add_child(service_camera);square.add_child(anchor);anchor.add_child(fallback)
 add_child(panel);panel.hide();add_child(effects_toggle);effects_toggle.hide()
 # A standalone game may supply its own account endpoint. Keep the service
 # panel, festival tickets and online cup on the same host as the captain.
 if not ship.avatar_client.endpoint_override.is_empty():
  for client in [services.client,festival.wallet,festival.cup]:
   client.endpoint_override=ship.avatar_client.endpoint_override
 services.square=square;services.cue=cue
 services.outfit_selected.connect(square.fitting_booth.select)
 services.turn_model.connect(func(angle:float):if fitting_pose:anchor.rotate_y(angle))
 services.closed.connect(hide_menu)
 services.client.snapshot.connect(snapshot)
 services.client.unavailable.connect(func(_reason:String):square.update_counters([]))
 services.client.read_failed.connect(func(method:String,_reason:String):
  if method=="bazaar.world":square.update_counters([]))
 add_child(services)
 festival.world=self;festival.ground=square.festival
 festival.closed.connect(hide_menu);add_child(festival)
 add_child(dialogue);dialogue.finished.connect(hide_menu)
 var center:=CenterContainer.new();add_child(center)
 center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 center.mouse_filter=Control.MOUSE_FILTER_IGNORE
 center.add_child(exchange);exchange.closed.connect(hide_menu)
 cue.device_changed.connect(refresh_guidance)

func _exit_tree() -> void:
 if is_instance_valid(service_camera):service_camera.queue_free()
 if is_instance_valid(anchor):anchor.queue_free()

func refresh_guidance() -> void:
 if services.visible:services.update_guidance()
 if festival.visible:festival.update_guidance()

func snapshot(method:String,data:Dictionary) -> void:
 if method=="bazaar.world":
  square.update_counters(data.get("places",[]))
  square.festival.gallery.show_collection(data.get("won",[]))

func control_pad() -> int:
 return active_pad if active_pad in Input.get_connected_joypads() else cue.active_pad

func enter_space(_at:Vector3,_yaw:float) -> void:
 # The cup is already here. Returning from a match leaves the pilot at the desk.
 hide_menu()

func show_menu() -> void:
 if modal:return
 modal=true;prior_mouse=Input.mouse_mode
 ship.foot.reset();ship.kit.cancel_use();ship.walker.walking=false
 Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 ship.prompts.clear_world();ship.prompts.actions([])
 effects_toggle.button_pressed=not AudioServer.is_bus_mute(0)
 ship.walker.visual.hide()

func hide_menu() -> void:
 if not modal:return
 modal=false
 if fitting_pose:
  square.fitting_booth.leave()
  visual.queue_free();visual=null;anchor.hide()
 ship.walker.visual.show();ship.walker.camera.make_current()
 ship.walker.walking=true;ship.walker.require_neutral=true
 Input.mouse_mode=prior_mouse
 if ship.profile!="" and not ship.avatar_client.busy:ship.avatar_client.refresh_workshop()

func cancel() -> void:
 if services.visible:services.close()
 elif festival.visible:festival.close()
 elif dialogue.visible:dialogue.close()
 elif exchange.visible:exchange.close()
 else:hide_menu()

func open(row:Dictionary) -> void:
 if modal:return
 # The promenade uses the same shop, wallet and private fitting model as ports.
 if row.get("service","") in ["tea","tailor","curios"]:
  ship.foot.reset();ship.kit.cancel_use();ship.walker.walking=false
  ship.prompts.clear_world();ship.prompts.actions([])
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
  ship.computer.terminal=-1
  ship.computer.open_counter(row.service)
  return
 show_menu()
 if row.has("festival"):festival.open(row.festival);return
 if row.has("exchange"):
  ship.walker.visual.show()
  exchange.open(ship);return
 var at:Vector3=square.to_global(row.get("attention",row.position+Vector3.UP))
 var front:Vector3=ship.walker.global_position-at;front.y=0
 front=front.normalized() if front.length_squared()>.01 else Vector3.BACK
 var offset:=0.
 if row.has("service"):
  if row.has("slot"):
   var stall:Dictionary=square.stall_layout(row.slot)
   front=(stall.approach-stall.seller).normalized()
  elif row.has("yaw"):front=Vector3.BACK.rotated(Vector3.UP,row.yaw)
  offset=1.17
  services.open(row.service,int(row.get("slot",1)))
 else:
  var person:String=row.actor.speaker
  var visit:int=visits.get(person,0)
  visits[person]=visit+1
  dialogue.begin(person,Lines.pages(person,visit),1.)
 ship.walker.counter_camera=service_camera
 var target:=at+Vector3.UP.cross(front)*offset
 service_camera.global_position=target+front*3.3+Vector3.UP*.39
 service_camera.look_at(target);service_camera.fov=42;service_camera.make_current()

# MenuPad translates the configured face layout and filters held input before
# the Crates panels see it. Keep the festival's aiming axes analog.
func face(accept:bool,id:int) -> void:
 active_pad=id
 if not accept:cancel();return
 if dialogue.visible:dialogue.advance();return
 if festival.visible and festival.mode in ["rings","gallery"] and (festival.training or festival.wallet.playable()):
  festival._play();return
 var focus:=get_viewport().gui_get_focus_owner()
 if focus is BaseButton and is_ancestor_of(focus) and not focus.disabled:
  focus.pressed.emit()
