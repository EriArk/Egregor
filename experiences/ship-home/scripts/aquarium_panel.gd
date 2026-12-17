# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
const Activity=preload("res://scripts/activity_controls.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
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

func button(key:String,caption:String,r:Rect2,callback:Callable,action:=""):
 var b:=Button.new()
 add_child(b);buttons[key]=b
 b.focus_mode=FOCUS_NONE;b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
 b.text=caption;b.position=r.position;b.size=r.size
 b.add_theme_font_size_override("font_size",19)
 Deck.button(b)
 if action!="":ship.prompts.button_hint(b,action)
 b.pressed.connect(callback)

func caption(label:Label,r:Rect2,px:int,ink:Color):
 add_child(label);label.mouse_filter=MOUSE_FILTER_IGNORE
 label.clip_text=true;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 label.position=r.position;label.size=r.size;label.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 label.add_theme_color_override("font_color",ink);label.add_theme_font_size_override("font_size",px)

func configure(activity) -> void:
 fishing=activity;ship=fishing.home
 marker.size=Vector2(14,14);marker.pivot_offset=Vector2(7,7);marker.rotation=PI/4
 marker.mouse_filter=Control.MOUSE_FILTER_IGNORE
 var mark:=Deck.frame(Color("183241"),Deck.GOLD,0,0,2,3)
 marker.add_theme_stylebox_override("panel",mark);get_parent().add_child(marker);marker.hide()
 size=Vector2(1280,720);get_viewport().size_changed.connect(fit);fit()
 caption(capacity,Rect2(83,21,293,55),24,Deck.INK)
 caption(title,Rect2(146,566,301,41),24,Deck.INK)
 caption(origin,Rect2(146,608,310,37),16,Deck.MUTED)
 caption(message,Rect2(46,653,868,40),17,Deck.GOLD)
 add_child(portrait);portrait.position=Vector2(40,562);portrait.size=Vector2(103,95);portrait.mouse_filter=MOUSE_FILTER_IGNORE
 button("back","Close",Rect2(1089,24,154,47),back,"cancel_ship")
 button("watch","Observe",Rect2(879,24,191,47),observe,"quick_ship")
 button("prev","‹",Rect2(462,593,57,58),browse.bind(-1))
 button("next","›",Rect2(869,593,57,58),browse.bind(1))
 button("use","",Rect2(946,562,286,54),apply,"interact")
 button("release","",Rect2(946,631,286,50),ask_release,"decorate")
 button("retry","",Rect2(946,631,286,50),retry)
 for i in WINDOW:
  var b:=hit(Rect2(527+56*i,591,53,65),"",pick_card.bind(i))
  var pic:=Plate.new();b.add_child(pic);pic.size=Vector2(50,45);pic.position=Vector2(1,1)
  pic.mouse_filter=MOUSE_FILTER_IGNORE
  slots.append(b);portraits.append(pic)
 hide()

func fit():
 var extent:=get_viewport_rect().size
 scale=Vector2.ONE*minf(extent.x/1280.,extent.y/720.)
 position=(extent-size*scale)*.5

func pick_card(i:int):
 if not releasing.is_empty() or i>=visible_fish.size():return
 selected_id=visible_fish[i].id
 page_anchor="";follow_move="";fishing.outcome="";client.fish_move_note=""
 refresh()

func observe():
 if not releasing.is_empty() or selected().get("place")!="tank":return
 watching=true;marker.hide();hide()

func restore_view():
 watching=false;zoom=0.
 fishing.view.global_transform=viewer_pose;fishing.view.fov=viewer_fov
 show();refresh()

func _draw():
 var alarm:=not releasing.is_empty()
 var tone:=Deck.ROSE if alarm else Deck.AQUA
 box(Rect2(20,14,1240,68),Color("0d222ef7"),Deck.LINE,20)
 Deck.Icons.draw(self,"fish",Vector2(54,48),37,Deck.AQUA)
 for i in Catch.TANK_LIMIT:
  var filled:bool=i<ship.studio.fish.size()
  var color:=Deck.AQUA if filled else Deck.LINE
  box(Rect2(313+i*26,41,21,13),color,color,6)
 box(Rect2(21,546,1238,157),Color("0d222efb"),tone if alarm else Deck.LINE,21)
 if portrait.visible:
  draw_circle(Vector2(91,611),49,Color("1a3c49"))
  draw_arc(Vector2(91,611),49,0,TAU,60,tone,1.6,true)
 else:Deck.Icons.draw(self,"fish",Vector2(91,610),68,Deck.LINE)
 if alarm:
  center(Vector2(690,614),"This cannot be undone.",370,22,tone)
  return
 if collection.is_empty():return
 center(Vector2(694,578),"Collection    %d / %d%s"%[selected_index+1,collection.size(),"+" if client.fish_next!="" else ""],407,17,Deck.MUTED)
 for i in visible_fish.size():
  var item:Dictionary=visible_fish[i]
  var r:=slots[i].get_rect()
  var active:bool=item.id==selected_id
  box(r,Deck.SELECTED if active else WELL,Deck.GOLD if active else Deck.LINE,10,2 if active else 1)
  center(r.get_center()+Vector2(0,23),"%d"%Catch.length_cm(item),48,15,Deck.INK)
  if item.place=="tank":draw_circle(r.position+Vector2(9,10),3.3,Deck.AQUA,true,-1,true)

func collection_view(stock:Array,item:Dictionary):
 collection=stock
 var first:=clampi(selected_index-2,0,maxi(stock.size()-WINDOW,0))
 visible_fish=stock.slice(first,first+WINDOW) if releasing.is_empty() else []
 for i in WINDOW:
  slots[i].visible=i<visible_fish.size()
  if not slots[i].visible:continue
  portraits[i].specimen(visible_fish[i].species)
  slots[i].accessibility_name=Catch.title(visible_fish[i])
  slots[i].tooltip_text=Catch.title(visible_fish[i])+" · "+Catch.WATERS[int(visible_fish[i].site)]
 portrait.visible=not item.is_empty()
 if portrait.visible:portrait.specimen(item.species)
 buttons.watch.visible=item.get("place")=="tank" and releasing.is_empty()
 buttons.retry.position.y=627 if buttons.use.visible else 595
 buttons.use.position.y=563 if buttons.release.visible or buttons.retry.visible else 595
 buttons.release.position.y=624 if buttons.retry.visible else 627
 if buttons.retry.visible and buttons.release.visible:
  buttons.retry.position=Vector2(641,657);buttons.retry.size=Vector2(285,40)
  message.size.x=580
 else:
  message.size.x=870
  buttons.retry.position.x=946;buttons.retry.size=Vector2(286,50)
 title.add_theme_color_override("font_color",Deck.ROSE if not releasing.is_empty() else Deck.INK)
 last_input=ship.prompts.gamepad;queue_redraw()

func open() -> void:
 viewer_pose=fishing.view.global_transform;viewer_fov=fishing.view.fov;zoom=0.;watching=false
 client=ship.avatar_client
 saved_mouse=Input.mouse_mode;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 selected_id="";selected_index=0;releasing="";page_anchor="";follow_move="";client.fish_move_note=""
 show()
 if ship.can_query_fish():client.read_fish()
 refresh()

func close() -> void:
 if visible or watching:Input.mouse_mode=saved_mouse
 watching=false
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
 if last_input!=ship.prompts.gamepad:refresh()
 marker.visible=is_instance_valid(swimmer) and not fishing.view.is_position_behind(swimmer.global_position)
 if marker.visible:marker.position=fishing.view.unproject_position(swimmer.global_position+Vector3.UP*0.09)-Vector2(0,12)

func pick_swimmer(at:Vector2) -> void:
 if not releasing.is_empty() or (get_global_transform().affine_inverse()*at).y>540:return
 var nearest:=42.0
 var picked:Node3D
 for swimmer:Node3D in ship.studio.fish:
  if fishing.view.is_position_behind(swimmer.global_position):continue
  var distance:float=fishing.view.unproject_position(swimmer.global_position).distance_to(at)
  if distance<nearest:picked=swimmer;nearest=distance
 if picked:
  selected_id=str(picked.name).trim_prefix("Fish_")
  page_anchor="";follow_move="";fishing.outcome="";client.fish_move_note=""
  refresh()

func back() -> void:
 if releasing.is_empty():fishing.close()
 else:releasing="";refresh()

func show_button(key:String, text:String, enabled:=true) -> void:
 var b:Button=buttons[key]
 b.text=text;b.visible=not text.is_empty();b.disabled=not enabled

func locate(stock:Array, id:String) -> int:
 return stock.find_custom(func(item):return item.id==id)

func browse(direction:int) -> void:
 if not releasing.is_empty():return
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
 if not buttons.use.visible or buttons.use.disabled:return
 var item:=selected()
 if not releasing.is_empty():
  if item.get("id")==releasing:fishing.outcome=ship.release_fish(releasing)
  releasing="";refresh();return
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
 if buttons.release.visible and not buttons.release.disabled:
  releasing=selected_id;refresh()

func refresh() -> void:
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
 if releasing!="" and item.get("id")!=releasing:releasing=""
 var confirming:=not releasing.is_empty()
 var waiting:bool=client.fish_busy
 var failed:bool=ship.can_query_fish() and not client.fish_error.is_empty() and not waiting
 var more:bool=stock.size()>1 or not client.fish_next.is_empty()
 var place:String=item.get("place","")
 var owned:bool=item.get("account",false)
 var uncertain:bool=not follow_move.is_empty() and item.get("id")!=follow_move
 capacity.text="Aquarium   %d / %d"%[ship.studio.fish.size(),Catch.TANK_LIMIT]
 show_button("back","Cancel" if confirming else "Close")
 show_button("prev",ship.prompts.glyph("previous_item") if ship.prompts.gamepad and more and not confirming else "‹" if more and not confirming else "")
 show_button("next",ship.prompts.glyph("next_item") if ship.prompts.gamepad and more and not confirming else "›" if more and not confirming else "")
 title.text="Release this fish?" if confirming else ("No fish here yet" if item.is_empty() else Catch.title(item))
 origin.text="%s   ·   %s"%[{"tank":"In aquarium","bag":"In livewell","inventory":"In inventory","sending":"Syncing to inventory"}.get(place,""),Catch.WATERS[int(item.site)]] if not item.is_empty() else "Keep a fish caught at a pier."
 if confirming:origin.text=Catch.title(item)
 var action:=""
 if confirming:action="Release fish"
 elif place=="tank":action="Return to inventory" if owned else "Return to livewell"
 elif place=="sending":action=""
 elif place!="":action="Add to aquarium"
 var full:bool=place in ["bag","inventory"] and ship.tank_full()
 var can_move:bool=not uncertain and not full and (not owned or (client.fish_ready and not waiting)) and (place!="sending" or (ship.can_export() and not waiting))
 show_button("use",action,can_move)
 show_button("release","Release…" if place=="bag" and not confirming else "")
 show_button("retry",ship.prompts.glyph("interact" if item.is_empty() else "pick_item")+"  Retry inventory" if failed and not confirming else "")
 message.text=client.fish_move_note if not client.fish_move_note.is_empty() else fishing.outcome
 if failed:
  message.text="Sign in to your OctoFox account to see inventory fish." if client.fish_error=="Sign In Required" else "Couldn’t verify profile inventory."
 elif waiting:message.text="Checking inventory…"
 elif full:message.text="Aquarium full. Return a fish to make room."
 elif place=="sending" and not ship.can_export():message.text="Catch saved aboard. Sync resumes when connected."
 elif item.is_empty() and not ship.can_query_fish():message.text="Connect your profile to see inventory fish."
 if item.is_empty() and (failed or waiting):
  title.text="Profile inventory";origin.text=""
 origin.visible=not origin.text.is_empty()
 message.visible=not message.text.is_empty() and not confirming
 collection_view(stock,item)

func control(event:InputEvent) -> void:
 if watching:
  if event.is_action_pressed("cancel_ship") or event.is_action_pressed("quick_ship") or event.is_action_pressed("interact") or (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):restore_view()
  return
 if event.is_action_pressed("quick_ship"):observe()
 elif event is InputEventScreenTouch and event.pressed:pick_swimmer(event.position)
 elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:pick_swimmer(event.position)
 elif event.is_action_pressed("cancel_ship"):back()
 elif event.is_action_pressed("interact"):
  if not buttons.use.visible and buttons.retry.visible:retry()
  else:apply()
 elif not releasing.is_empty():return
 elif event.is_action_pressed("pick_item") and buttons.retry.visible:retry()
 elif Activity.step(event)>0 or event.is_action_pressed("next_item") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_right"):browse(1)
 elif Activity.step(event)<0 or event.is_action_pressed("previous_item") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left"):browse(-1)
 elif event.is_action_pressed("decorate"):ask_release()
