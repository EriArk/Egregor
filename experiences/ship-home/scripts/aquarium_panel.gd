# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
const Activity=preload("res://scripts/activity_controls.gd")
const Deck=preload("res://scripts/world_paper.gd")
const UI=preload("activity_paper.gd")
## The glass remains in view while the player moves one identifiable specimen.
const Catch = preload("res://scripts/shore_catch.gd")
var fishing
var ship
var client
var selected_id := ""
var selected_index := 0
var releasing := ""
var page_anchor := ""
var follow_move := ""
var capacity := Label.new()
var title := Label.new()
var origin := Label.new()
var message := Label.new()
var buttons := {}
var marker:=Panel.new()
var saved_mouse:=Input.MOUSE_MODE_CAPTURED

const Plate=preload("fabricator_plate.gd")
const WINDOW=6
const CLOSE:=Rect2(1089,24,154,47)
const MOVE:=Rect2(946,563,286,54)
const RELEASE:=Rect2(946,627,286,50)
const RETRY:=Rect2(641,657,285,40)
# The original Release target is covered only by the warning, even on retry.
const CANCEL:=Rect2(470,594,213,Deck.ACTION.size.y)
const CONFIRM:=Rect2(CANCEL.end.x+Deck.LIST_GAP,594,231,Deck.ACTION.size.y)
const WARNING:=Rect2(MOVE.position,Vector2(MOVE.size.x,RELEASE.end.y-MOVE.position.y))
var press:=UI.Press.new()
var portraits:Array[Control]=[]
var slots:Array[Button]=[]
var visible_fish:Array=[]
var collection:Array=[]
var portrait:=Plate.new()
var watching:=false
var viewer_pose:Transform3D
var viewer_fov:=72.
var zoom:=0.
var last_input:=false
var last_touch:=false
var focus_action:="use"
var use_hint:Label

func _text(source:String)->String:
 if source in ["Close","Cancel"]:return UI.t(source,"devices")
 if source=="Add to aquarium":return UI.t(source,"notebook")
 return UI.t(source)

func _fish_title(item:Dictionary)->String:
 return fishing.Shore.catch_title(ship,item)

func button(key:String,caption:String,r:Rect2,callback:Callable,action:=""):
 var b:=Button.new()
 add_child(b);buttons[key]=b
 b.focus_mode=FOCUS_NONE;b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 b.text=_text(caption);b.position=r.position;b.size=r.size
 b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 b.add_theme_font_size_override("font_size",19)
 Deck.button(b,"",Deck.ROSE if key in ["release","confirm"] else Deck.HEAD)
 if action!="":ship.prompts.button_hint(b,action)
 if key=="use":use_hint=b.get_child(0) as Label
 b.pressed.connect(callback)
 track_button(b)

func track_button(b:Button):
 # Keep native hover, labels and accessibility. Handle real touch and mouse
 # releases once, including the pad pointer, without a second emulated click.
 b.button_mask=0
 b.gui_input.connect(button_input.bind(b))

func button_input(e:InputEvent,b:Button):
 if not (e is InputEventMouseMotion or e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventScreenDrag):return
 if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return
 b.accept_event()
 var inside:bool=b.is_visible_in_tree() and not b.disabled and Rect2(Vector2.ZERO,b.size).has_point(e.position)
 if press.click(e,b.get_instance_id() if inside else -1):b.pressed.emit()

func _notification(what:int):
 if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED,NOTIFICATION_VISIBILITY_CHANGED]:
  press.reset()
  if not releasing.is_empty():
   focus_action="back";refresh_focus()

func caption(label:Label,r:Rect2,px:int,ink:Color):
 add_child(label);label.mouse_filter=MOUSE_FILTER_IGNORE
 label.clip_text=true;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 label.position=r.position;label.size=r.size;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 label.add_theme_color_override("font_color",ink);label.add_theme_font_size_override("font_size",px)

func configure(activity) -> void:
 fishing=activity;ship=fishing.home
 marker.size=Vector2(14,14);marker.pivot_offset=Vector2(7,7);marker.rotation=PI/4
 marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var mark:=Deck.frame(Deck.HEAD,Deck.SUN,0,0,2,3)
 marker.add_theme_stylebox_override("panel",mark);get_parent().add_child(marker);marker.hide()
 size=Deck.CANVAS;get_viewport().size_changed.connect(fit);fit()
 caption(capacity,Rect2(83,21,314,55),24,Deck.INK)
 caption(title,Rect2(146,566,311,41),24,Deck.INK)
 caption(origin,Rect2(146,606,307,47),17,Deck.MUTED)
 caption(message,Rect2(46,654,868,43),17,Deck.HEAD)
 origin.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
 add_child(portrait);portrait.position=Vector2(40,562);portrait.size=Vector2(103,95);portrait.mouse_filter=MOUSE_FILTER_IGNORE
 button("back","Close",CLOSE,back,"cancel_ship")
 button("watch","Observe",Rect2(879,24,191,47),observe,"quick_ship")
 button("prev","‹",Rect2(462,593,57,58),browse.bind(-1))
 button("next","›",Rect2(869,593,57,58),browse.bind(1))
 button("use","",MOVE,apply,"interact")
 button("release","",RELEASE,ask_release,"decorate")
 button("retry","",RELEASE,retry)
 button("confirm","",CONFIRM,confirm_release)
 for i in WINDOW:
  var b:=hit(Rect2(527+56*i,591,53,65),"",pick_card.bind(i))
  track_button(b)
  var pic:=Plate.new();b.add_child(pic);pic.size=Vector2(50,45);pic.position=Vector2(1,1)
  pic.mouse_filter=MOUSE_FILTER_IGNORE
  slots.append(b);portraits.append(pic)
 hide()

func fit():
 press.reset()
 var extent:=get_viewport_rect().size
 scale=Vector2.ONE*minf(extent.x/Deck.CANVAS.x,extent.y/Deck.CANVAS.y)
 position=(extent-size*scale)*.5

func pick_card(i:int):
 if not releasing.is_empty() or i>=visible_fish.size():return
 focus_action="use"
 selected_id=visible_fish[i].id
 page_anchor="";follow_move="";fishing.outcome="";client.fish_move_note=""
 refresh()

func observe():
 if not releasing.is_empty() or selected().get("place")!="tank":return
 focus_action="watch";watching=true;marker.hide();hide()

func restore_view():
 watching=false;zoom=0.
 fishing.view.global_transform=viewer_pose;fishing.view.fov=viewer_fov
 show();refresh()

func _draw():
 var alarm:=not releasing.is_empty()
 var tone:=Deck.ROSE if alarm else Deck.HEAD
 Deck.card(self,Rect2(20,14,1240,68))
 Deck.badge(self,Vector2(54,48),"fish")
 for i in Catch.TANK_LIMIT:
  var filled:bool=i<ship.studio.fish.size()
  Deck.pill(self,Rect2(398+i*29,40,23,16),Deck.SEA if filled else Deck.PAPER,Deck.HEAD if filled else Deck.RULE,1)
 if alarm and not ship.prompts.touch:
  var choose:String=ship.prompts.glyph("horizontal")+" "+UI.t("Action")+"     "+ship.prompts.glyph("interact")+" "+UI.t("Select","devices")
  Deck.print_at(self,Vector2(660,55),choose,563,19,Deck.HEAD,HORIZONTAL_ALIGNMENT_RIGHT)
 elif not collection.is_empty() and not ship.prompts.touch:
  var nav:String=ship.prompts.glyph("vertical")+" "+UI.t("Action")
  if buttons.prev.visible:nav=ship.prompts.glyph("horizontal")+" "+UI.t("Fish","devices")+"    "+nav
  Deck.print_at(self,Vector2(635,55),nav,234,18,Deck.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
 Deck.card(self,Rect2(21,546,1238,157))
 if portrait.visible:
  draw_circle(Vector2(91,611),48,Deck.PEACH if alarm else Deck.BLUE,true,-1,true)
  draw_arc(Vector2(91,611),48,0,TAU,60,tone,2,true)
 else:Deck.Icons.draw(self,"fish",Vector2(91,610),68,Deck.MUTED)
 if alarm:
  Deck.card(self,WARNING,Deck.PEACH,21,false)
  var warning:=_text("Once you release this fish, you can’t get it back.")
  var lines:=Deck.face().get_multiline_string_size(warning,HORIZONTAL_ALIGNMENT_CENTER,WARNING.size.x-28,20)
  var area:=WARNING.grow(-14)
  area.size.y=minf(area.size.y,ceilf(lines.y)+2.)
  area.position.y=WARNING.get_center().y-area.size.y*.5
  Deck.lines(self,area,warning,20,tone,900,HORIZONTAL_ALIGNMENT_CENTER)
  return
 if collection.is_empty():return
 var count:=_text("Collection    %d / %d%s")%[selected_index+1,collection.size(),"+" if client.fish_next!="" else ""]
 Deck.print_at(self,Vector2(492,578),count,404,18,Deck.HEAD,HORIZONTAL_ALIGNMENT_CENTER)
 for i in visible_fish.size():
  var item:Dictionary=visible_fish[i]
  var r:=slots[i].get_rect()
  var active:bool=item.id==selected_id
  Deck.row(self,r,active,false,false,13)
  Deck.print_at(self,Vector2(r.position.x,r.end.y-8),"%d"%Catch.length_cm(item),r.size.x,16,Deck.DARK,HORIZONTAL_ALIGNMENT_CENTER)
  if item.place=="tank":draw_circle(r.position+Vector2(9,10),4.,Deck.SEA,true,-1,true)

func collection_view(stock:Array,item:Dictionary):
 collection=stock
 var first:=clampi(selected_index-2,0,maxi(stock.size()-WINDOW,0))
 visible_fish=stock.slice(first,first+WINDOW) if releasing.is_empty() else []
 for i in WINDOW:
  slots[i].visible=i<visible_fish.size()
  if not slots[i].visible:continue
  portraits[i].specimen(visible_fish[i].species)
  slots[i].accessibility_name=_fish_title(visible_fish[i])
  slots[i].tooltip_text=_fish_title(visible_fish[i])+" · "+Catch.WATERS[int(visible_fish[i].site)]
 portrait.visible=not item.is_empty()
 if portrait.visible:portrait.specimen(item.species)
 buttons.watch.visible=item.get("place")=="tank" and releasing.is_empty()
 var exit_rect:=CANCEL if not releasing.is_empty() else CLOSE
 buttons.back.position=exit_rect.position;buttons.back.size=exit_rect.size
 buttons.use.position.y=MOVE.position.y if buttons.release.visible or buttons.retry.visible else 595
 if buttons.retry.visible and buttons.release.visible:
  buttons.retry.position=RETRY.position;buttons.retry.size=RETRY.size
  message.size.x=580
 else:
  message.size.x=870
  buttons.retry.position=RELEASE.position if buttons.use.visible else Vector2(RELEASE.position.x,595)
  buttons.retry.size=RELEASE.size
 title.add_theme_color_override("font_color",Deck.ROSE if not releasing.is_empty() else Deck.INK)
 refresh_focus()
 last_input=ship.prompts.gamepad;last_touch=ship.prompts.touch;queue_redraw()

func refresh_focus(direction:=0):
 var actions:Array[String]=[]
 for key in ["back","watch","use","release","retry","confirm"]:
  var b:Button=buttons[key]
  if b.visible:actions.append(key)
 # A temporarily unavailable move must never turn a second Confirm into
 # a different action while the inventory request is in flight.
 if not releasing.is_empty():
  if direction!=0:focus_action="confirm" if direction>0 else "back"
  if focus_action!="confirm" or buttons.confirm.disabled:focus_action="back"
 elif focus_action not in actions:
  focus_action="use" if "use" in actions else "retry" if "retry" in actions else ""
 if releasing.is_empty():
  if focus_action=="" and collection.is_empty() and not client.fish_busy:focus_action="back"
  if direction!=0:focus_action=actions[posmod(actions.find(focus_action)+direction,actions.size())]
 for key in buttons:
  var b:Button=buttons[key]
  if not b.visible:continue
  UI.highlight(b,key==focus_action,false,key=="confirm")
  if key=="use" and use_hint:use_hint.visible=key==focus_action and not ship.prompts.touch
  var margin:=b.get_theme_stylebox("normal").get_content_margin(SIDE_LEFT)
  UI.fit(b,b.size.x-margin-13,19)

func open() -> void:
 Deck.stationery(self,18);focus_action="use"
 viewer_pose=fishing.view.global_transform;viewer_fov=fishing.view.fov;zoom=0.;watching=false
 client=ship.avatar_client
 saved_mouse=Input.mouse_mode;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 selected_id="";selected_index=0;releasing="";page_anchor="";follow_move="";client.fish_move_note=""
 show()
 if ship.can_query_fish():client.read_fish()
 refresh()

func close() -> void:
 if visible or watching:Input.mouse_mode=saved_mouse
 press.reset();watching=false;releasing=""
 hide();marker.hide()

func track_swimmer(dt:float) -> void:
 var swimmer:Node3D=ship.studio.aquarium.get_node_or_null(NodePath("Fish_"+selected_id))
 if watching:
  if not is_instance_valid(swimmer):restore_view();return
  zoom=move_toward(zoom,1.,dt*1.75)
  var w:=smoothstep(0.,1.,zoom)
  var eye:Camera3D=fishing.view
  var tank:Node3D=ship.studio.aquarium
  var at:=swimmer.position
  eye.global_position=viewer_pose.origin.lerp(tank.to_global(Vector3(at.x*.86,at.y+.125,1.04)),w)
  eye.look_at((viewer_pose.origin-viewer_pose.basis.z*1.35).lerp(swimmer.global_position,w))
  eye.fov=lerpf(viewer_fov,36.,w)
  return
 if last_input!=ship.prompts.gamepad or last_touch!=ship.prompts.touch:refresh(true)
 marker.visible=is_instance_valid(swimmer) and not fishing.view.is_position_behind(swimmer.global_position)
 if marker.visible:marker.position=fishing.view.unproject_position(swimmer.global_position+Vector3.UP*0.09)-Vector2(0,12)

func pick_swimmer(at:Vector2) -> void:
 var point:=get_global_transform().affine_inverse()*at
 if not releasing.is_empty() or point.y<87 or point.y>540:return
 var nearest:=42.0
 var picked:Node3D
 for swimmer:Node3D in ship.studio.fish:
  if fishing.view.is_position_behind(swimmer.global_position):continue
  var distance:float=fishing.view.unproject_position(swimmer.global_position).distance_to(at)
  if distance<nearest:picked=swimmer;nearest=distance
 if picked:
  focus_action="use"
  selected_id=str(picked.name).trim_prefix("Fish_")
  page_anchor="";follow_move="";fishing.outcome="";client.fish_move_note=""
  refresh()

func back() -> void:
 press.reset()
 if releasing.is_empty():fishing.close()
 else:releasing="";focus_action="release";refresh()

func show_button(key:String, text:String, enabled:=true) -> void:
 var b:Button=buttons[key]
 b.text=_text(text);b.visible=not text.is_empty();b.disabled=not enabled

func locate(stock:Array, id:String) -> int:
 return stock.find_custom(func(item):return item.id==id)

func browse(direction:int) -> void:
 if not releasing.is_empty():return
 focus_action="use"
 var stock:Array=ship.fish_stock()
 if stock.is_empty():return
 var index:=locate(stock,selected_id)
 if direction>0 and index==stock.size()-1 and not client.fish_next.is_empty():
  if not client.fish_busy and client.fish_ready:
   page_anchor=selected_id;client.read_fish(true)
  return
 page_anchor="";follow_move="";fishing.outcome="";client.fish_move_note=""
 selected_index=posmod(index+direction,stock.size());selected_id=stock[selected_index].id
 refresh()

func retry() -> void:
 if ship.can_query_fish() and not client.fish_busy:
  fishing.outcome="";client.read_fish()

func selected() -> Dictionary:
 var stock:Array=ship.fish_stock()
 var index:=locate(stock,selected_id)
 return stock[index] if index>=0 else {}

func apply() -> void:
 if not releasing.is_empty() or not buttons.use.visible or buttons.use.disabled:return
 var item:=selected()
 if item.is_empty():return
 fishing.outcome=""
 if item.place=="sending":return
 if item.get("account",false):
  follow_move=item.id
  client.display_fish(item.id,item.place!="tank")
 else:
  fishing.outcome=ship.move_fish(item.id,"bag" if item.place=="tank" else "tank")
 refresh()

func ask_release() -> void:
 if not visible or not releasing.is_empty() or not buttons.release.visible or buttons.release.disabled:return
 var item:=selected()
 if item.get("place")!="bag" or item.get("account",false):return
 press.reset();focus_action="back";releasing=selected_id;refresh()

func confirm_release():
 if not visible or releasing.is_empty() or not buttons.confirm.visible or buttons.confirm.disabled:return
 var id:=releasing
 # Recheck the same livewell specimen, including changes during the press.
 # Never fall through to the ordinary move action on a replacement row.
 refresh()
 if releasing!=id or selected_id!=id or buttons.confirm.disabled:return
 press.reset();releasing="";focus_action="back"
 fishing.outcome=ship.release_fish(id)
 if not fishing.outcome.is_empty():focus_action="release"
 refresh()

func refresh(hints_only:=false) -> void:
 # Inventory callbacks may replace the specimen or action under a held finger.
 # A change of input hints alone must not cancel the first real touch.
 if not hints_only:press.reset()
 if watching:
  if selected().get("place")!="tank":restore_view()
  return
 if not visible:return
 var stock:Array=ship.fish_stock()
 var index:=locate(stock,selected_id)
 if not page_anchor.is_empty() and not client.fish_busy:
  var anchor:=locate(stock,page_anchor);page_anchor=""
  if anchor>=0 and anchor+1<stock.size():index=anchor+1
 if follow_move!="" and not client.fish_busy and client.fish_ready:
  if index<0 and not client.fish_next.is_empty():
   client.read_fish(true);return
  follow_move=""
 var item:Dictionary={}
 if not stock.is_empty():
  selected_index=clampi(selected_index if index<0 else index,0,stock.size()-1)
  item=stock[selected_index]
  # Keep the identity while verifying a move or recovering a lost reply.
  if follow_move.is_empty() or index>=0:selected_id=item.id
 else:selected_index=0
 if not releasing.is_empty() and (item.get("id")!=releasing or item.get("place")!="bag" or item.get("account",false)):
  press.reset();releasing="";focus_action="back"
 var confirming:=not releasing.is_empty()
 var waiting:bool=client.fish_busy
 var failed:bool=ship.can_query_fish() and not client.fish_error.is_empty() and not waiting
 var more:bool=stock.size()>1 or not client.fish_next.is_empty()
 var place:String=item.get("place","")
 var owned:bool=item.get("account",false)
 var uncertain:bool=not follow_move.is_empty() and item.get("id")!=follow_move
 capacity.text=_text("Aquarium   %d / %d")%[ship.studio.fish.size(),Catch.TANK_LIMIT]
 show_button("back","Cancel" if confirming else "Close")
 buttons.watch.text=_text("Observe")
 show_button("prev",ship.prompts.glyph("previous_item") if ship.prompts.gamepad and more and not confirming else "‹" if more and not confirming else "")
 show_button("next",ship.prompts.glyph("next_item") if ship.prompts.gamepad and more and not confirming else "›" if more and not confirming else "")
 title.text=_text("Release this fish?") if confirming else (_text("No fish here yet") if item.is_empty() else _fish_title(item))
 origin.text="%s   ·   %s"%[_text({"tank":"In aquarium","bag":"In livewell","inventory":"In inventory","sending":"Syncing to inventory"}.get(place,"")),Catch.WATERS[int(item.site)]] if not item.is_empty() else _text("Catch a fish at a pier and choose Keep.")
 if confirming:origin.text=_fish_title(item)
 var action:=""
 if place=="tank":action="Return to inventory" if owned else "Return to livewell"
 elif place=="sending":action=""
 elif place!="":action="Add to aquarium"
 var full:bool=place in ["bag","inventory"] and ship.tank_full()
 var can_move:bool=not uncertain and not full and (not owned or (client.fish_ready and not waiting)) and (place!="sending" or (ship.can_export() and not waiting))
 var can_release:bool=place=="bag" and not owned and not uncertain
 show_button("use","" if confirming else action,can_move)
 show_button("confirm","Release fish" if confirming else "",can_release)
 show_button("release","Release…" if can_release and not confirming else "")
 show_button("retry",ship.prompts.glyph("interact" if item.is_empty() else "pick_item")+"  "+_text("Retry inventory") if failed and not confirming else "")
 message.text=client.fish_move_note if not client.fish_move_note.is_empty() else fishing.outcome
 if failed:
  message.text="Sign in to your OctoFox account to see inventory fish." if client.fish_error=="Sign In Required" else "Couldn’t verify profile inventory."
 elif waiting:message.text="Checking inventory…"
 elif full and message.text.is_empty():message.text="Tank full. Move a fish back to the livewell or inventory."
 elif place=="sending" and not ship.can_export():message.text="Your catch is safe aboard. It’ll sync when you reconnect."
 elif item.is_empty() and not ship.can_query_fish():message.text="Connect your profile to see inventory fish."
 if item.is_empty() and (failed or waiting):
  title.text=_text("Profile inventory");origin.text=""
 message.text=_text(UI.t(message.text,"shore"))
 origin.visible=not origin.text.is_empty()
 message.visible=not message.text.is_empty() and (not confirming or not can_release)
 collection_view(stock,item)

func control(event:InputEvent) -> void:
 var confirm:=event.is_action_pressed("interact") or event.is_action_pressed("ui_accept")
 var cancel:=event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel")
 if event.device==InputEvent.DEVICE_ID_EMULATION and (event is InputEventMouse or event is InputEventScreenTouch):return
 if watching:
  if cancel or event.is_action_pressed("quick_ship") or confirm or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):restore_view()
  return
 if not visible:return
 if event is InputEventScreenTouch or (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):
  if not press.active and event.pressed and releasing.is_empty():pick_swimmer(event.position)
  return
 if event.is_pressed():press.reset()
 if cancel:back()
 elif confirm and focus_action!="":
  var b:Button=buttons[focus_action]
  if b.visible and not b.disabled:b.pressed.emit()
 elif not releasing.is_empty():
  if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):refresh_focus(-1)
  elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):refresh_focus(1)
 elif event.is_action_pressed("quick_ship"):observe()
 elif event.is_action_pressed("ui_up",true):refresh_focus(-1)
 elif event.is_action_pressed("ui_down",true):refresh_focus(1)
 elif event.is_action_pressed("pick_item") and buttons.retry.visible:retry()
 elif Activity.step(event)>0 or event.is_action_pressed("next_item") or event.is_action_pressed("ui_right",true):browse(1)
 elif Activity.step(event)<0 or event.is_action_pressed("previous_item") or event.is_action_pressed("ui_left",true):browse(-1)
 elif event.is_action_pressed("decorate"):ask_release()
