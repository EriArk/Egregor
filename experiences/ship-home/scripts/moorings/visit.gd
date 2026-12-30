# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The office and quay are two ends of a local excursion. Cargo never
## enters the ship's hold and only a successful ledger write lands it.
const Ledger=preload("ledger.gd")
const Guest=Ledger.Guest
const Landing=preload("landing.gd")
const Course=Landing.Course
const Tackle=preload("tackle.gd")
const Story=preload("story.gd")
var pier:Landing
var drive:=Tackle.new()
var sailing:=false
var operating:=false
var returning:=false
var clock:=0.
var _aboard:=false
var _home:=Vector3.INF
var _yaw:=0.
var _cause:=""
var _aim:=""
var _site:=-1
var _key:=""
var _camera:=Transform3D.IDENTITY
var _angle:=0.
var _runout:=0.

static func t(line:String)->String:return Ledger.t(line)

func on_deck()->bool:return _aboard and not sailing and pier!=null
func busy()->bool:return operating or sailing
func can_land(v,id:int)->bool:
 return on_deck() and operating and drive.state==Tackle.SECURED and _site==id and v.id==id and v.entry.key==_key

func ensure(v)->bool:
 if pier:return _site==v.id and _key==v.entry.key
 if not v.shore or not v.shore.town or not v.ship.store.frontier.passengers.records.has(v.id):return false
 var area:=Landing.new()
 _site=v.id;_key=v.entry.key
 pier=area
 v.shore.add_child(pier)
 pier.mount(v)
 return true

func attach(v)->void:
 if v.shore.town and v.ship.store.frontier.moorings.phase(v.id)>=Ledger.EXPECTED:ensure(v)

func drop()->void:
 if pier:pier.drop();pier=null
 drive.reset_contacts();drive.clear()
 sailing=false;operating=false;_aboard=false;returning=false
 _site=-1;_key="";_aim="";_cause="";_home=Vector3.INF

func reset(v)->void:
 if not pier:return
 if busy():stand(v)
 if _aboard or sailing:pier.arrive(true,true)
 _aboard=false;sailing=false;operating=false;returning=false
 drive.reset_contacts();drive.clear()
 _aim="";_cause="";_home=Vector3.INF

func abort()->void:
 drive.reset_contacts()
 if pier:pier.quiet()

func phase(v)->int:return v.ship.store.frontier.moorings.phase(v.id)

func nearby(v)->String:
 if not on_deck():return ""
 var point:=pier.at(v.local())
 if point.distance_to(Course.PIER)<2.05:return "boat"
 # The worker and controls share a strip along the same rail. Divide the
 # *whole* overlap at the midpoint. Nesting a smaller radius inside the
 # worker's reach briefly offered the winch, then took it away on braking.
 var at_peer:=point.distance_to(Course.PARTNER)<2.17
 var at_wheel:=point.distance_to(Course.WINCH)<1.89 and phase(v)==Ledger.EXPECTED
 if at_wheel and (not at_peer or point.x>=(Course.PARTNER.x+Course.WINCH.x)*.5):return "winch"
 if at_peer:return "partner"
 return ""

func goal(v)->String:
 if _aim!="":return _aim
 match phase(v):
  Ledger.EXPECTED:return "winch"
  Ledger.LANDED:return "boat"
 return "partner"

func location(key:String)->Vector3:
 match key:
  "winch":return pier.point(Course.WINCH)
  "partner":return pier.point(Course.PARTNER+Vector3(.55,0.,.76))
 return pier.point(Course.PIER)

static func caption(v,key:String)->String:
 match key:
  "partner":return v.Shops.t("Talk to %s")%Guest.person(v.id)
  "winch":return t("Cargo winch")
 return t("Village boat")

func freeze(v)->void:
 v.close_menu()
 v.touch.reset(v)
 var w=v.ship.walker
 w.stop_maneuvers();w.velocity=Vector3.ZERO;w.stationary=true;w.walking=false
 v.ship.foot.reset()
 v.ship.prompts.clear_world();v.ship.prompts.actions([])
 v.decay=0.
 var eye:Camera3D=v.shore.lens
 _camera=eye.transform;_angle=eye.fov;_runout=eye.far
 eye.make_current()

func stand(v)->void:
 var eye:Camera3D=v.shore.lens
 eye.transform=_camera;eye.fov=_angle;eye.far=_runout
 var w=v.ship.walker
 w.stationary=false;w.walking=true;w.require_neutral=true
 w.camera.make_current();w.reset_physics_interpolation()
 v.ship.foot.reset();v.ship.prompts.clear_world();v.ship.prompts.actions([])
 v.ship._capture_gameplay()

func sail(v,back:bool)->void:
 if busy() or v.ship.paused or back!=on_deck():return
 var book=v.ship.store.frontier
 if back:
  if not _home.is_finite():return
 else:
  if not book.moorings.present(v.ship,v.id) or phase(v)==Ledger.QUIET or v.nearby()!="town":return
  if not ensure(v):
   v.close_menu();v.notify(book.t("Check the current assignment"));return
  _home=v.local();_yaw=v.ship.walker.yaw
  if v.platform.resident:v.platform.resident.hide()
 freeze(v)
 clock=0.;sailing=true;returning=back;_aim=""
 pier.cast_off(back)
 var lens:Camera3D=v.shore.lens
 lens.global_transform=pier.show_crossing(0.,back,0.)
 lens.fov=55.
 lens.reset_physics_interpolation()

func arrive(v,skipped:=false)->void:
 if not sailing:return
 sailing=false;_aboard=not returning
 pier.arrive(returning,skipped)
 if returning:
  v.Exchange.place(v,_home+Vector3.UP*.025,_yaw)
  _home=Vector3.INF
  v.guide="town"
 else:
  v.Exchange.place(v,pier.point(Course.ARRIVAL+Vector3.UP*.08),pier.direction())
  v.guide=""
 returning=false
 stand(v)

func begin(v,helped:bool)->void:
 if busy() or not on_deck() or v.nearby()!="winch" or phase(v)!=Ledger.EXPECTED:return
 if not v.ship.store.frontier.moorings.present(v.ship,v.id):return
 freeze(v)
 drive.start(v.entry.key,pier.spec.role,helped)
 operating=true;_cause=""
 if DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 # The wheel, hook and load remain visible above the hand controls.
 var eye:Camera3D=v.shore.lens
 eye.global_transform=pier.global_transform*Transform3D(Basis.IDENTITY,Vector3(-3.07,2.68,2.41)).looking_at(Vector3(3.94,3.08,-4.40))
 eye.fov=72.
 eye.reset_physics_interpolation()

func shift(v,dt:float)->void:
 drive.tick(dt)
 if drive.state==Tackle.SECURED:
  _cause=v.ship.store.frontier.moorings.change(v.ship,v.id,"quay_unload")
  if not _cause.is_empty():
   drive.cancel();v.ship.sound.cue("warn",-12.)
   return
  drive.clear()
  _aim="boat"
  _cause=t("Crate secured. Bring it to the village.")
 if drive.state!=Tackle.IDLE:return
 operating=false;drive.reset_contacts()
 stand(v)
 if _cause!="":v.notify(_cause)
 _cause=""

func motion(v,dt:float)->void:
 if operating:shift(v,dt)
 elif sailing:
  clock+=dt
  var fraction:=clampf(clock/pier.course.duration,0.,1.)
  v.shore.lens.global_transform=pier.show_crossing(fraction,returning,dt)
  if fraction>=1.:arrive(v)
 var eye:Camera3D=v.shore.lens if busy() else v.ship.walker.camera
 v.shore.stir(v.ship,dt,eye)
 tick(v,dt,eye)

func tick(v,dt:float,eye:Camera3D)->void:
 if not pier:return
 var now:=phase(v)
 var signal_mark:=0
 if v.contact=="partner":signal_mark=1
 elif operating:
  if drive.state==Tackle.SETTING:signal_mark=2
  elif drive.stage==2:signal_mark=4
  else:signal_mark=3
 elif now==Ledger.LANDED:signal_mark=5
 elif now==Ledger.OPEN:signal_mark=6
 var progress:=1. if now>=Ledger.LANDED else drive.progress
 pier.tick(dt,eye.global_position,progress,signal_mark,v.conversation.active())

func paint(v,p)->void:
 if operating:
  drive.paint(p,Guest.person(v.id),Ledger.consignment(v.ship.store.frontier,v.id))
 elif sailing:
  var sub:String=v.t("Village office") if returning else t("Floating market")
  p.draw_style_box(p.slab,Rect2(29.,27.,394.,108.))
  p.label(sub,Vector2(52.,70.),26,p.GOLD,345.)
  p.label(v.Log.address(v.id)+"    ·    "+Guest.person(v.id),Vector2(52.,105.),21,p.IVORY,345.)
  p.draw_rect(Rect2(52.,118.,344.,4.),Color("405867"))
  p.draw_rect(Rect2(52.,118.,344.*clampf(clock/pier.course.duration,0.,1.),4.),p.ICE)

func portrait(v)->void:
 if v.portrait_far>0.:return
 var eye:Camera3D=v.shore.lens
 v.shot=eye.transform;v.angle=eye.fov;v.portrait_far=eye.far
 # Use the worker's own facing, including a rotated landing. Leave
 # the right column for replies and lift the signal above the speech box.
 eye.fov=52.;eye.far=140.
 var frame:Transform3D=pier.partner.portrait()
 # Pan towards the replies without orbiting behind the far ear. A
 # sideways dolly from here hid it under the hair on the first syllable.
 frame=frame.translated_local(Vector3(-.15,-.066,.36))
 eye.global_transform=pier.partner.global_transform*frame.rotated_local(Vector3.UP,-.445)
 eye.reset_physics_interpolation()
 eye.make_current()

func options(v)->void:
 if not on_deck() or busy():return
 var items:=[]
 var focus:="winch" if phase(v)==Ledger.EXPECTED else "partner"
 items.append(["quay_follow",caption(v,focus),v.id,focus])
 items.append(["quay_follow",t("Show me the boat"),v.id,"boat"])
 items.append(["quay_return",t("Return to the village"),v.id])
 items.append(["close",v.t("Back")])
 v.open_menu(items,"",false)

func choose(v,row:Array)->void:
 var book=v.ship.store.frontier
 var action:String=row[0]
 if busy() or row.size()<3 or row[2]!=v.id or v.ship.paused:return
 var here:String=v.nearby()
 if v.contact!="" and here!=v.contact:v.close_menu();return
 # Returning to land must stay possible even if the crew state changes.
 if action=="quay_return" or action=="quay_back":
  if on_deck() and (action=="quay_return" or here=="boat"):sail(v,true)
  return
 if not book.moorings.present(v.ship,v.id):
  v.close_menu();v.notify(book.t("Solo flight required"));return
 if action=="quay_follow":
  if not on_deck():return
  _aim=row[3] if row.size()>3 else ("winch" if phase(v)==Ledger.EXPECTED else "boat")
  v.close_menu();v.notify(caption(v,_aim));return
 if action in ["quay_help","quay_work"]:
  if here=="winch":begin(v,action=="quay_help")
  return
 if action=="quay_wait":
  v.close_menu();v.notify(book.t("Next shipment in %d s")%book.waiting(v.ship,v.id));return
 if action!="quay_trade" and (v.platform.talking!=v.id or here!="town" or on_deck()):return
 match action:
  "quay_story","quay_detail":
   Story.village(v,action=="quay_detail");return
  "quay_sail":sail(v,false);return
  "quay_trade","quay_decline":
   if not v.confirm:
    v.open_menu([["close",book.t("Back")],row],here,false)
    v.confirm=true
    v.conversation.person(v,v.id,t("Make this exchange?") if action=="quay_trade" else t("Shall we leave the unloading for another day?"),Story.hint(v,row),"curious")
    v.panel.reset();return
 if action=="quay_join" and not ensure(v):
  v.close_menu();v.notify(book.t("Check the current assignment"));return
 var error:String=book.change(v.ship,v.id,action) if action=="quay_trade" else book.moorings.change(v.ship,v.id,action)
 if not error.is_empty():
  v.close_menu();v.notify(error);v.ship.sound.cue("warn",-12.,.9);return
 match action:
  "quay_join","quay_open":
   if action=="quay_open" and pier:pier.open_market()
   v.guide="town"
   Story.village(v)
   v.ship.sound.cue("moor",-9.,1.05)
  "quay_decline":
   v.close_menu();drop()
   v.notify(t("The boat can wait. Ask again in the village."))
  "quay_trade":
   v.close_menu();v.notify(book.t("Exchange complete"))
   v.ship.sound.cue("freight",-9.)

