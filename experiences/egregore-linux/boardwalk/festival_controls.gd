# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://market/plaza/scripts/festival_panel.gd"
## Egregore uses a travelling island. Project the pointer onto its own ring
## board, keeping the Crates round, ticket and prize handling unchanged.
const Activity=preload("res://scripts/activity_controls.gd")

const World=preload("res://scripts/world_paper.gd")
const Nav=preload("stall_controls.gd")
var leaving_cup:=false

func t(source:String)->String:return Nav.t(source)

func _ready() -> void:
 super()
 World.stationery(self,18)
 World.panel(self,17,10)
 headline.add_theme_font_size_override("font_size",23)
 headline.clip_text=true
 headline.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 info.add_theme_color_override("font_color",World.DARK)
 info.add_theme_font_size_override("font_size",17)
 for b in actions.get_children():
  var mark:Array=b.get_meta("deck_mark",[])
  World.button(b,mark[0] if not mark.is_empty() else "",World.HEAD,8)
  b.custom_minimum_size=Vector2(90,44)
  b.add_theme_font_size_override("font_size",17)
 World.selection(play,true)
 practice.text=t("Free practice");lobby.text=t("Open Lobby")
 bag.text=t("View prize bag");back.text=t("Back")

func open(kind:String) -> void:
 super(kind)
 trigger_held=true
 # A pending wallet can disable every action except Back.
 if not round_controls() and not Nav.available(get_viewport().gui_get_focus_owner()):back.grab_focus()
 if kind in ["golf_local","golf_online"]:back.grab_focus()

func close() -> void:
 if mode in ["golf_local","golf_online"] and not leaving_cup:
  var source:=join if mode=="golf_online" else play
  open("arena")
  Nav.focus(source if Nav.available(source) else back)
  return
 super()

func _return_to_desk() -> void:
 # Match transitions must close the whole panel, including the ticket page.
 leaving_cup=true
 super()
 leaving_cup=false

func input_surface()->String:
 return "festival/%s/%s/%s/%s"%[mode,training,round_controls(),wallet.offer.get("checkout_pending",false)]

func _covered()->bool:
 var sheet=world.ship.market_sheet
 return sheet and sheet.visible

# A submitted shot temporarily makes wallet.playable() false. Its answer
# still belongs to this round: keep menu repeat and the pointer out.
func round_controls()->bool:
 if not visible or mode not in ["gallery","rings"]:return false
 if training:return true
 var ticket:Dictionary=wallet.ticket()
 return not ticket.is_empty() and not ticket.get("complete",false) and not wallet.offer.get("checkout_pending",false)

func _round_active() -> bool:
 return round_controls() and (training or wallet.playable()) and not _covered()

func _refresh() -> void:
 var prior:=get_viewport().gui_get_focus_owner()
 super()
 var icon:String={"rings":"radar","gallery":"focus"}.get(mode,"cup")
 World.heading(headline,icon,World.HEAD,26)
 for marker in tally.get_children():
  marker.color=World.SEA if marker.color==Deck.AQUA else World.ROSE if marker.color==Deck.ROSE else World.RULE
 for b in [play,join]:
  var parts:PackedStringArray=b.text.split(" · ")
  if parts.size()==2 and parts[1].ends_with(" Sparks"):
   b.text=t(parts[0])+" · "+t("%s Sparks")%parts[1].trim_suffix(" Sparks")
  else:b.text=t(b.text)
 if training:
  var score:=headline.text.get_slice("    /    ",1).to_int()
  headline.text=t("Practice")+"   ·   "+t("%d hits" if mode=="gallery" else "%d points")%score
 elif mode=="arena":headline.text=t("Festival Cup")+"   ·   Pocket Golf"
 else:
  var title:String={"gallery":"Toy gallery","rings":"Ring toss","golf_online":"Online cup","golf_local":"Local cup"}.get(mode,"")
  var pieces:=headline.text.split("   /   ")
  headline.text=t(title)
  for part in pieces:
   if part.ends_with(" HITS") or part.ends_with(" POINTS"):
    headline.text+="   ·   "+t("%d hits" if mode=="gallery" else "%d points")%part.to_int()
   elif part in ["TICKETS","TEST SPARKS"]:headline.text+="   ·   "+t(part)
 # Keep error details, prize names, player names and live scores verbatim.
 var messages:=info.text.split("    ·    ")
 for i in messages.size():
  var message:String=messages[i]
  if message.begins_with("Won ") and message.ends_with("!"):messages[i]=t("Won %s!")%message.substr(4,message.length()-5)
  elif mode!="arena" or message==cup.message or message.begins_with("Install Pocket Golf") or message.begins_with("Local pair") or message.begins_with("Form a two-player"):
   messages[i]=t(message)
 info.text="    ·    ".join(messages)
 if not visible:return
 if _covered():
  if is_instance_valid(prior) and world.ship.market_sheet.is_ancestor_of(prior):Nav.focus(prior)
  return
 var focus:=get_viewport().gui_get_focus_owner()
 if round_controls():
  if not play.disabled:play.grab_focus()
  elif focus==back:back.release_focus()
  if not training and not wallet.pending.is_empty() and wallet.message.is_empty():info.text=t("Checking…")
 elif not Nav.available(focus) or not actions.is_ancestor_of(focus):back.grab_focus()

func update_guidance() -> void:
 if not _round_active() or (training and tries.size()>=_limit()):return
 var rings:=mode=="rings"
 var help:=t("Mouse / WASD · Click or Space to throw" if rings else "Mouse / WASD · Click or Space to play")
 if world.cue.touch:help=t("Drag to aim · Tap Throw" if rings else "Tap a moving toy")
 elif world.cue.gamepad:
  help=t("Left stick · %s to throw")%world.cue.menu_key(true) if rings else t("Right stick · %s to play")%world.cue.trigger(false)
 var limit:=_limit() if training else int(wallet.offer.limit)
 var used:int=tries.size() if training else wallet.ticket().get("attempts",[]).size()
 info.text=help+"    ·    "+t("%d / %d left")%[limit-used,limit]

func _process(delta:float) -> void:
 # The inherited process polls raw sticks and RT even at the ticket desk.
 # Keep its golf watcher alive, but reserve aiming for an actual round.
 if visible and mode in ["rings","gallery"] and not _round_active():
  trigger_held=true
  if local_pid<=0:return
 super(delta)
 if not _round_active():return
 var axis:=Activity.wasd()
 if axis.is_zero_approx():return
 if mode=="rings":ground.move_aim(axis,delta)
 else:ground.gallery.point(ground.gallery.aim+Vector2(axis.x,-axis.y)*delta*1.85)

func _aim_ring(at:Vector2) -> bool:
 var camera:Camera3D=world.service_camera
 var start:=camera.project_ray_origin(at)
 var ray:=camera.project_ray_normal(at)
 var board:Vector3=ground.board_point(Vector2.ZERO)+Vector3.UP*(ground.PEG_HEIGHT+.016)
 var origin:Vector3=ground.to_local(start)
 var direction:Vector3=ground.global_basis.inverse()*ray
 var impact=Plane(Vector3.UP,board.y).intersects_ray(origin,direction)
 if impact==null:return false
 var offset:Vector3=(impact-board)/ground.SCALE
 if absf(offset.x)>1.5 or absf(offset.z)>.95:return false
 if not ground.flying:
  ground.aim=Vector2(offset.x,offset.z).clamp(Vector2(-1.17,-.66),Vector2(1.17,.65))
  ground._update_cursor()
 return true

func _input(event:InputEvent) -> void:
 if not visible or _covered():return
 var d:=Nav.direction(event)
 if not round_controls():
  if d!=Vector2i.ZERO:
   Nav.step(Nav.buttons(actions),get_viewport().gui_get_focus_owner(),d.x+d.y)
   get_viewport().set_input_as_handled()
  return
 if event is InputEventJoypadMotion or d!=Vector2i.ZERO:
  if event is InputEventJoypadMotion and absf(event.axis_value)>.35:world.visitor.active_pad=event.device
  get_viewport().set_input_as_handled();return
 if event is InputEventKey and Activity.key(event) in [KEY_A,KEY_D,KEY_S,KEY_W,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
  if _round_active() and event.is_action_pressed("ui_accept"):_play()
  get_viewport().set_input_as_handled();return
 if not _round_active() or event.device==InputEvent.DEVICE_ID_EMULATION:return
 if mode=="rings" and event is InputEventMouse and event.position.y<global_position.y:
  if (event is InputEventMouseMotion or Activity.mouse(event,MOUSE_BUTTON_LEFT)) and _aim_ring(event.position):
   if event is InputEventMouseButton:_play()
   get_viewport().set_input_as_handled();return
 if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag:super(event)
