# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## One interaction owned by Home. Only the active modal route sends input here.
## No _input, polling, RPCs or persistent state. The optional name submit
## runs while the owner is live. All done callbacks run after release.
const Page=preload("page.gd")
const NameReply=preload("name_reply.gd")
const Neighbours=preload("neighbours.gd")
const Siskin=Neighbours.Siskin
const Paper=Page.Paper
const BASE:=Vector2(1280,720)
const NONE:=-1
const MOUSE:=-2
var ship
var page:=Page.new()
var stamp:=0
var actor:Node3D
var choices:Array=[]
var cursor:=0
var hot:=-1
var _visits:={}
var _options:Dictionary={}
var _name_reply:NameReply
var _profile:=""
var _bound:=false
var _old_walk:=false
var _old_idle:=false
var _mouse_mode:=Input.MOUSE_MODE_VISIBLE
var _press:=NONE
var _finger:=NONE
var _device:=-1
var _start:=Vector2.ZERO
var _released:=false
var _previous:Camera3D
var _portrait:Camera3D
var _prior_counter:Camera3D
var _toward:=Vector3.ZERO
var _was_outside:=false
var _drawn_symbol:=""
var _realm:=0

func _ready()->void:
 hide()
 mouse_filter=MOUSE_FILTER_IGNORE
 focus_mode=FOCUS_NONE
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 set_process(false)

func visits(identity:String)->int:
 return int(_visits.get(identity,0))

func reset()->void:
 interrupt()
 _visits.clear()

func chat(identity:String,name_tag:String,kind:String,who:Node3D,context:Dictionary={},options:Dictionary={})->bool:
 var n:=visits(identity)
 var props:=options.duplicate()
 if not props.has("mood"):props.mood=Neighbours.mood(identity,kind,n)
 return begin(identity,name_tag,Neighbours.pages(identity,kind,n,context),who,props)

func dispatch()->bool:
 if not ship or visible or not is_instance_valid(ship.flight.harbor):return false
 if not is_instance_valid(ship.flight.harbor.dispatcher):return false
 var officer:Node3D=ship.flight.harbor.dispatcher
 if not _at_dispatch(officer):return false
 var replies:=[{"id":"done","title":Page.t("See you!")},
  {"id":"news","title":Page.L.t("Local information","station")}]
 var opts:={"choices":replies,"alive":_at_dispatch.bind(officer),"done":_dispatch_reply.bind(officer)}
 if ship.flight.avionics.world.siskin.met():Siskin.new(ship,officer).offer(ship,opts)
 ship.walker.acknowledge(officer.global_position+Vector3.UP)
 return chat("harbor/harbor_control",Page.L.t("Dispatcher","frontier-vocations"),"port",officer,
  {"job":"dispatcher","place":"quay","dispatch_duty":not opts.has("siskin_voice")},opts)

func _at_dispatch(officer:Node3D)->bool:
 var port_window=ship.flight.harbor
 if not is_instance_valid(port_window) or not port_window.on_dispatch_duty() or officer!=port_window.dispatcher:return false
 if not ship.outside or ship.frontier.active or ship.harbour.active:return false
 if ship.flight.market and ship.flight.market.modal:return false
 if ship.market_sheet and ship.market_sheet.visible:return false
 if visible and is_instance_valid(_portrait) and not _portrait.current:return false
 # Before contact and after _finish the walker must own input again.
 if not visible and (not ship.kit.available() or not ship.menu_nav.surface().is_empty()):return false
 return ship._station()=="harbor_control"

func _dispatch_reply(answer:String,officer:Node3D)->void:
 if answer!="news" or not _at_dispatch(officer):return
 var pc=ship.computer
 ship.walker.walking=false;ship.walker.attend(null)
 pc.open_terminal()
 if pc.visible:pc.open_service("news")
 if not pc.visible:
  ship.walker.walking=true;return
 ship.status.hide();pc.show_hints()
 get_viewport().disable_3d=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE

func port(room)->void:
 if not is_instance_valid(room) or not is_instance_valid(room.resident):return
 var id:="station/%d/contact"%room.port
 var staff:Dictionary=room.STAFF[room.port]
 var local:bool=ship.visit_berth()==ship.flight.berth
 var service:="Contacts" if local else "Mark contact"
 var choices_here:=[{"id":"done","title":Page.t("See you!")},{"id":"service","title":Page.t(service)}]
 var opts:={"choices":choices_here,"done":_port_reply.bind(room,local),
  "alive":_at_port.bind(room)}
 if room.port==0 and ship.flight.avionics.world.siskin.met():Siskin.new(ship,room.resident).offer(ship,opts,room)
 ship.walker.acknowledge(room.resident.global_position+Vector3.UP*1.26)
 var turn:=visits(id)
 var aside:=""
 if local and not opts.has("siskin_voice"):
  aside=preload("../quay_crew/contacts.gd").line(ship.flight.avionics,staff.contact,turn)
 var lines:=[aside] if not aside.is_empty() else Neighbours.pages(id,"port",turn,{"index":room.port})
 if not opts.has("mood"):opts.mood=Neighbours.mood(id,"port",turn)
 if begin(id,Page.t(staff.name),lines,room.resident,opts):
  room.Resident.speak(room.resident)

func _at_port(room)->bool:
 return is_instance_valid(room) and ship.outside and ship.visit_berth()==room.port

func _port_reply(answer:String,room,local:bool)->void:
 if answer!="service" or not _at_port(room) or local!=(ship.visit_berth()==ship.flight.berth):return
 if local:
  ship.walker.walking=false;ship.computer.open(ship.computer.CONTACTS,0)
  get_viewport().disable_3d=true;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 else:
  var staff:Dictionary=room.STAFF[room.port]
  var tracked:bool=ship.flight.avionics.navigate_to(staff.contact)
  var report:String=ship.computer.album.ship_line(ship.flight.avionics.world.transmission(staff.contact))
  ship.notify(report+(" · "+Page.t("Contact marked.") if tracked else ""))

# Re-present a changed quest branch to the same speaker without tearing down
# its camera, releasing movement or firing the previous answer callback.
func update_reply(identity:String,title:String,lines:Array,replies:Array,note:String)->void:
 if not visible or page.identity!=identity or _name_reply:return
 if page.pages==lines and page.note==note and choices==replies and page.name_tag==title:return
 choices=replies.duplicate(true);_options.note=note;cursor=0;stamp+=1;_cancel()
 if not page.begin(self,ship,identity,title,lines,_options):interrupt();return
 if _bound and is_instance_valid(actor):page.animate(actor)

func _place()->int:
 if ship.frontier.active:return 1
 if ship.harbour.active:return 2
 return 0

func begin(identity:String,name_tag:String,pages:Array,who:Node3D=null,options:Dictionary={})->bool:
 if visible or not is_inside_tree() or identity.is_empty() or not ship or not ship.cabin_ready:return false
 if ship.suspended_for_focus or ship.paused or ship.transit_locked or ship.closing:return false
 if not is_instance_valid(ship.walker) or ship.walker.seated or ship.comms.visible:return false
 if who!=null and (not is_instance_valid(who) or not who.is_visible_in_tree() or who.is_queued_for_deletion()):return false
 if ship.frontier.active and not ship.frontier.menu.is_empty():return false
 if identity in Siskin.RIDERS:
  var rider:=Siskin.new(ship,who)
  var alive:Callable=options.get("alive",Callable())
  if not rider.aboard(ship,identity,alive):return false
  options=options.duplicate()
  options.siskin_voice=rider
  options.alive=rider.aboard.bind(ship,identity,alive)
  options.note=Siskin.t("Siskin crew · Lantern Station")
  var member:Dictionary=ship.flight.avionics.world.siskin.member(Siskin.RIDERS.find(identity))
  name_tag=member.label
  # Aboard may prefix a routine question about the autopilot.
  pages=pages.slice(-2)
 var name_spec:Variant=options.get("name_reply")
 if name_spec is Dictionary:
  if not name_spec.get("suggestion") is String or not name_spec.get("submit") is Callable:return false
  if not name_spec.submit.is_valid() or not name_spec.get("memory") is String or name_spec.memory.strip_edges().is_empty():return false
 var replies:Array=[] if name_spec is Dictionary else options.get("choices",[])
 if replies.size()>4:return false
 for reply in replies:
  if not reply is Dictionary or not reply.get("id","") or not reply.get("title",""):return false
 if not page.begin(self,ship,identity,name_tag,pages,options):return false
 actor=who;_bound=who!=null
 _profile=ship.profile
 if name_spec is Dictionary:_name_reply=NameReply.new(name_spec,_profile)
 _realm=_place();_was_outside=ship.outside
 _options=options.duplicate();choices=replies.duplicate(true)
 _visits[identity]=visits(identity)+1
 stamp+=1;cursor=0
 _cancel()
 _released=false
 var w=ship.walker
 _old_walk=w.walking;_old_idle=w.stationary;_mouse_mode=Input.mouse_mode
 ship.foot.reset();ship.stand_timer=-1;ship.modifier=false
 ship.prompts.cancel_pointer();ship.prompts.clear_world();ship.prompts.actions([])
 if ship.desktop_input:ship.desktop_input.mouse_delta=Vector2.ZERO
 w.walking=false;w.stationary=true
 if _bound:
  if actor.has_method(&"holding_chat"):actor.holding_chat(true)
  page.animate(actor)
  if options.get("camera",true):_frame()
 if DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 show();set_process(true);queue_redraw()
 return true

# Address the captain before taking the first picture, even between ticks.
func _frame()->void:
 var w=ship.walker
 if w.get_world_3d()!=actor.get_world_3d():return
 if actor.has_method(&"face_captain"):actor.call(&"face_captain",w.global_position)
 _previous=get_viewport().get_camera_3d()
 if not _previous or _previous!=w.camera:return
 var shot:=preload("portrait.gd").new()
 shot.environment=_previous.environment
 shot.attributes=_previous.attributes
 shot.near=.05;shot.far=_previous.far
 shot.top_level=true
 w.add_child(shot)
 # Home assigns every newly attached camera the exterior view. Borrow
 # the captain's actual deck layers after that hook, including in flight.
 shot.cull_mask=_previous.cull_mask
 _toward=Vector3.UP*w.AVATAR_EYE_HEIGHT
 if _name_reply or choices.size()>2:
  shot.reserve(page.frame(NameReply.ROWS.size() if _name_reply else choices.size(),_name_reply!=null).position.y)
 if _options.has("shop_front"):shot.at_counter(_options.shop_front,choices.size()>2)
 shot.bind(w,actor,float(_options.get("height",1.02)),page.species)
 if not shot.follow(w,_toward,0.):
  shot.release();shot.queue_free()
  return
 _prior_counter=w.counter_camera
 _portrait=shot
 w.counter_camera=_portrait
 _portrait.reset_physics_interpolation()
 _portrait.make_current()

func _release_view()->void:
 if is_instance_valid(_portrait):
  _portrait.call(&"release")
  if is_instance_valid(ship.walker) and ship.walker.counter_camera==_portrait:
   ship.walker.counter_camera=_prior_counter if is_instance_valid(_prior_counter) else null
  if _portrait.current and is_instance_valid(_previous) and _previous.is_inside_tree() and not _previous.is_queued_for_deletion():
   _previous.make_current()
  _portrait.queue_free()
 _portrait=null;_previous=null;_prior_counter=null

func _available()->bool:
 if not ship or ship.closing or ship.transit_locked or not ship.cabin_ready or not is_instance_valid(ship.walker):return false
 if ship.profile!=_profile or _realm!=_place() or _was_outside!=ship.outside or page.locale!=Page.L.current():return false
 if ship.walker.seated or ship.computer.visible or ship.comms.visible:return false
 if _bound:
  if not is_instance_valid(actor) or actor.is_queued_for_deletion() or not actor.is_visible_in_tree():return false
  var limit:=float(_options.get("range",3.8))
  if limit>0. and actor.global_position.distance_squared_to(ship.walker.global_position)>limit*limit:return false
 if _options.has("alive"):
  var valid:Callable=_options.alive
  if not valid.is_valid() or not valid.call():return false
 return true

func interrupt()->void:
 if visible:_finish("")

func _drop_name()->void:
 if _name_reply:
  _name_reply.dismiss()
  _name_reply=null

func _finish(answer:String)->void:
 if not visible or _released:return
 _released=true
 var done:Callable=_options.get("done",Callable())
 var w=ship.walker
 _drop_name()
 set_process(false);hide()
 _cancel();stamp+=1
 page.dismiss()
 if is_instance_valid(actor) and actor.has_method(&"holding_chat"):actor.holding_chat(false)
 _release_view()
 actor=null;_bound=false;_options={};choices=[]
 if is_instance_valid(w) and not w.seated and w.stationary and not w.walking:
  w.stationary=_old_idle;w.walking=_old_walk;w.require_neutral=true
 if is_inside_tree() and not ship.closing:
  ship.foot.reset();ship.wait_neutral=true
  if ship.desktop_input:ship.desktop_input.mouse_delta=Vector2.ZERO
  if DisplayServer.get_name()!="headless" and not ship.suspended_for_focus:Input.mouse_mode=_mouse_mode
 if done.is_valid():done.call(answer)

func _notification(what:int)->void:
 if what==NOTIFICATION_VISIBILITY_CHANGED and _name_reply and not is_visible_in_tree():
  if not visible:_drop_name()
  else:_name_reply.cancel_edit(self)
  _cancel()
 if not visible:return
 if what in [NOTIFICATION_RESIZED,NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED]:
  _cancel()
  if _name_reply and _name_reply.editor:
   if what==NOTIFICATION_RESIZED:_name_reply.editor.fit(self)
   else:_name_reply.cancel_edit(self)
  if what!=NOTIFICATION_RESIZED:page.silence()

func _exit_tree()->void:
 _drop_name()
 page.dismiss()

func _process(dt:float)->void:
 if not visible:return
 if _name_reply and (not is_visible_in_tree() or ship.paused or ship.suspended_for_focus):
  _name_reply.cancel_edit(self);page.silence();return
 if ship.paused or ship.suspended_for_focus:page.silence();return
 if not _available():interrupt();return
 if is_instance_valid(_portrait):
  if not _portrait.current:interrupt();return
  if actor.has_method(&"face_captain"):actor.call(&"face_captain",ship.walker.global_position)
  if not _portrait.call(&"follow",ship.walker,_toward,dt):_release_view()
 var before:=page.seen
 page.step(dt,ship.preferences.values)
 if before!=page.seen or (not ready_to_choose() and _drawn_symbol!=page.symbol()):queue_redraw()

func _scale_factor()->float:return minf(size.x/BASE.x,size.y/BASE.y)
func _origin()->Vector2:return (size-BASE*_scale_factor())*.5

func ready_to_choose()->bool:
 return page.ready(NameReply.ROWS.size() if _name_reply else choices.size())

func area(id:int)->Rect2:
 if _name_reply:return _name_reply.area(id)
 return page.answer(id,choices.size())

func hit(where:Vector2)->int:
 if _name_reply:
  if ready_to_choose():return _name_reply.hit(where)
  return page.hit(where,NameReply.ROWS.size(),0,true)
 return page.hit(where,choices.size(),cursor)

func _cancel()->void:
 _finger=NONE;_press=NONE;hot=NONE
 if is_inside_tree():queue_redraw()

func _activate(index:int)->void:
 if _name_reply and _name_reply.pending:return
 if not _available():interrupt();return
 if _name_reply and ready_to_choose():
  var reply:=_name_reply
  _cancel()
  if reply.activate(self,index) and _name_reply==reply:_finish("registered")
  return
 if index==Page.BACK:interrupt();return
 _cancel()
 if page.consume(ship.preferences.values):
  stamp+=1
  return
 if choices.is_empty():_finish("done");return
 if index==Page.TAP:return
 if index>=0 and index<choices.size() and not choices[index].get("disabled",false):
  var story:Siskin=_options.get("siskin_voice")
  if story and choices[index].id==story.command:
   var lines:=story.answer(ship,actor)
   if lines.is_empty():interrupt();return
   if story.pending():
    cursor=0
    update_reply(page.identity,page.name_tag,lines,choices,"")
   else:
    _options.erase("siskin_voice")
    update_reply(page.identity,page.name_tag,lines,choices.slice(0,-1),"")
   return
  _finish(choices[index].id)

func _pointer(e:InputEvent)->void:
 if e.device==InputEvent.DEVICE_ID_EMULATION:return
 var touch:=e is InputEventScreenTouch or e is InputEventScreenDrag
 if touch and e.index<0:return
 var id:int=e.index if touch else MOUSE
 if _finger!=NONE and (_finger!=id or _device!=e.device):return
 if not e.position.is_finite() or _scale_factor()<=0.:
  _cancel();return
 var at:Vector2=(e.position-_origin())/_scale_factor()
 var target:=hit(at)
 # A deliberate tap clear of the bubble dismisses the conversation.
 # Never treat the spaces between answers or a cancelled drag as Back.
 if touch and target==NONE:
  var expanded:=_name_reply!=null and page.last()
  var count:=NameReply.ROWS.size() if expanded else (choices.size() if page.last() else 0)
  if not page.frame(count,expanded).has_point(at) and not page.prompt_margin(at,count,expanded):target=Page.BACK
 if e is InputEventMouseMotion or e is InputEventScreenDrag:
  if _finger!=NONE and (target!=_press or at.distance_squared_to(_start)>676.):_cancel();return
  if not touch and target!=hot:
   hot=target;queue_redraw()
  return
 if not touch and e.button_index!=MOUSE_BUTTON_LEFT:
  if e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
   if _name_reply:
    if not e.canceled and not e.double_click:_activate(Page.BACK)
   else:interrupt()
  return
 if e.pressed:
  if _finger!=NONE or target==NONE or e.canceled:return
  var repeated:bool=e.double_tap if touch else e.double_click
  if _name_reply:
   if _name_reply.ignore_tap(at,target,repeated):return
  elif target>=0 and repeated:return
  _start=at;_finger=id;_device=e.device;_press=target;hot=target
  queue_redraw()
 elif _finger==id:
  var use:bool=target==_press and not e.canceled and at.distance_squared_to(_start)<=676.
  _cancel()
  if use:
   var before:=stamp
   var reply:=_name_reply
   _activate(target)
   if reply and reply==_name_reply and stamp!=before:reply.protect(at)

func handle(e:InputEvent)->void:
 if not visible or ship.paused or ship.suspended_for_focus:return
 if _name_reply:
  if _name_reply.pending or not is_visible_in_tree():return
  if not _available():interrupt();return
 if not (e is InputEventJoypadMotion):queue_redraw()
 if e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventMouse:
  _pointer(e);return
 if _name_reply and ready_to_choose():
  _name_reply.handle(self,e);return
 if not e.is_pressed() or e.is_echo() or e is InputEventJoypadMotion:return
 if e.is_action_pressed("ui_cancel") or e.is_action_pressed("cancel_ship") or e.is_action_pressed("pause_ship"):
  interrupt();return
 for i in choices.size():
  var shortcut:String=choices[i].get("shortcut","")
  if not shortcut.is_empty() and e.is_action_pressed(shortcut):
   _activate(i if ready_to_choose() else Page.TAP);return
 var back:bool=e.is_action_pressed("ui_up") or e.is_action_pressed("ui_left")
 var next:bool=e.is_action_pressed("ui_down") or e.is_action_pressed("ui_right")
 if back or next:
  _cancel()
  cursor=page.move(cursor,choices.size(),e)
  return
 if e.is_action_pressed("ui_accept") or e.is_action_pressed("interact") or e.is_action_pressed("field_interact"):
  _activate(cursor if ready_to_choose() else Page.TAP)

func _draw()->void:
 if not visible or _scale_factor()<=0.:return
 draw_set_transform(_origin(),0.,Vector2.ONE*_scale_factor())
 var ready:=ready_to_choose()
 _drawn_symbol="" if ready else page.symbol()
 if _name_reply and page.last():
  var detail:=_name_reply.hint() if ready and not _name_reply.editor else ""
  page.paint(self,not ready,hot,NameReply.ROWS.size(),true,detail,_name_reply.error!="")
  if ready:_name_reply.paint(self,cursor,hot,_press)
  return
 page.paint(self,not ready,hot,choices.size() if page.last() else 0)
 if not ready:return
 for i in choices.size():
  page.reply(self,area(i),choices[i].title,i==cursor,hot==i,choices[i].get("disabled",false))
