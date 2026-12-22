# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run in an isolated profile, with no SDK endpoint. With a renderer,
## ATLAS_PLACES_SHOTS can name an existing folder for the live timetable.
const Places=preload("res://scripts/atlas_places.gd")
const Card=Places.Card
const Line=Places.Ferries
var failed:=false
var c
var d:Places
var helm
var a

func _initialize()->void:run.call_deferred()

func check(ok:bool,what:String)->void:
 if not ok:failed=true;push_error(what)

func select(key:String)->void:
 for i in d.rows.size():
  if d.rows[i].key==key:
   d.select(i);return
 check(false,"Missing row "+key)

func state()->Array:
 return [a.target,a.arrival_target,a.route,a.charge,a.fuel,helm.f.throttle,helm.f.autopilot.active(),a.itinerary.snapshot()]

func layout()->void:
 d.card.arrange(d.details(c,d.rows[d.index],c.SEA))

func check_list(count:int)->void:
 layout()
 var visible:=0
 var y:=Card.BODY.position.y
 for row in d.card.lines:
  y+=row.height
  check(Card.font().get_string_size(row.text,0,-1,row.px).x<=row.width,"Wrapped text fits")
  if row.icon=="ship":visible+=1
 check(visible==count,"All departures")
 check(d.card.limit==0 and y<=Card.BODY.end.y and y<Places.SHOW.position.y,"No departure touches the buttons")
 check(d.card.lines.any(func(row):return row.text==Places.Pilot.cost_line(helm.f,d.rows[d.index].contact)),"Same fuel as the pilot")

func touch(at:Vector2,pressed:bool)->void:
 var event:=InputEventScreenTouch.new()
 event.position=c.ui_offset()+at*c.ui_scale();event.pressed=pressed
 c.pointer(event)

func mouse(at:Vector2,button:MouseButton,pressed:=true)->void:
 var e:=InputEventMouseButton.new()
 e.position=c.ui_offset()+at*c.ui_scale();e.button_index=button;e.pressed=pressed
 c.pointer(e)

func press(code:int,pad:=false)->void:
 var e:InputEvent
 if pad:
  e=InputEventJoypadButton.new();e.button_index=code
 else:
  e=InputEventKey.new();e.physical_keycode=code;e.keycode=code
 e.pressed=true;helm.event(e)
 e.pressed=false;helm.event(e)

func capture(name:String)->void:
 var path:=OS.get_environment("ATLAS_PLACES_SHOTS")
 if path.is_empty() or DisplayServer.get_name()=="headless":return
 c.queue_redraw()
 await process_frame
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(path.path_join(name+".png"))==OK,"Save "+name)

func test_search()->void:
 var tree:=[d.chosen,d.top,d.open.duplicate()]
 var saved:=state()
 a.world.corridor=""
 var started:=Time.get_ticks_usec()
 press(JOY_BUTTON_LEFT_SHOULDER,true)
 check(d.search.active,"Controller opens the directory search")
 var opened:=Time.get_ticks_usec()
 for i in 100:d.find_matches("EG 0097")
 print("Search us ",opened-started," · 100 queries us ",Time.get_ticks_usec()-opened)
 check(d.chosen=="r96" and d.rows.size()==1,"EG code from an unopened branch")
 for query in ["EG-97","eg – 0 0 9 7"]:
  d.find_matches(query)
  check(d.chosen=="r96" and d.rows.size()==1,"Punctuation and spacing")
 for query in ["EG 1205","Lumi","Linden","EG-0453","EG 9999"]:
  d.find_matches(query)
  check(d.rows.is_empty() and d.plan_action(c).is_empty(),"No hidden records for "+query)
  d.reveal(c);d.plan(c)
  check(c.places and not c.ticket.active,"No action on empty results")
 a.world.corridor="local";d.tick(c,.016)
 d.find_matches("Linden")
 check(d.rows.size()==2,"Only the open piers")
 var lang:=Card.L.current()
 for locale in Card.L.LANGS:
  Card.L._code=locale;Card.L._catalogs.clear()
  d.search.refresh(c)
  for query in ["Optical quartz",Card.L.t("Optical quartz","devices")]:
   d.find_matches(query)
   check(not d.rows.is_empty(),"Known material · "+locale)
   for row in d.rows:
    check(row.contact>=0 and "quartz" in a.CATALOG[row.contact].plan.resources,"Only public deposits")
 Card.L._code=lang;Card.L._catalogs.clear()
 d.find_matches("")
 d.search.refresh(c)
 for i in d.search.filters.find("quartz"):press(JOY_BUTTON_DPAD_RIGHT,true)
 check(not d.rows.is_empty() and d.search.filters[d.search.filter]=="quartz","Choose quartz without typing")
 await capture("quartz")
 press(JOY_BUTTON_A,true)
 check(not d.search.active and [d.chosen,d.top,d.open]==tree,"Back to the same tree")
 press(JOY_BUTTON_LEFT_SHOULDER,true)
 d.find_matches("Lantern Biostation")
 press(JOY_BUTTON_RIGHT_SHOULDER,true)
 check(c.ticket.active and c.ticket.target==15,"Preview from the result")
 press(JOY_BUTTON_A,true)
 check(c.places and d.search.active and d.chosen=="p15","Preview preserves the search")
 a.enabled[2]=false;d.tick(c,.016)
 check(not d.search.active,"Invalidate stale results when sensors go offline")
 press(JOY_BUTTON_LEFT_SHOULDER,true)
 d.find_matches("quartz")
 check(d.rows.is_empty() and "quartz" not in d.search.filters,"No ore filter without visible deposits")
 a.enabled[2]=true;a.world.lumi=true;d.tick(c,.016)
 press(JOY_BUTTON_LEFT_SHOULDER,true)
 d.find_matches("EG 1205")
 check(d.chosen=="fragment","Fragment code appears after discovery")
 a.world.lumi=false;d.tick(c,.016)
 check(not d.search.active and state()==saved,"Search leaves the course and fuel alone")

func run()->void:
 if OS.has_environment("TRAINEROS_SDK_ENDPOINT"):
  push_error("Use an isolated test profile.");quit(1);return
 var h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost)
 h.avatar_client.disconnect_host();h.avatar_client.set_process(false)
 h.store.directory="user://atlas-places-"+str(Time.get_ticks_usec())
 h._load_profile("navigator");h._pause(false);h.walker.sit()
 helm=h.instruments;a=h.flight.avionics;c=helm.chart;d=c.directory
 a.plot(12)
 var original:=state()
 var opened:=Time.get_ticks_usec()
 helm.open("Chart")
 var chart:=Time.get_ticks_usec()
 c.show_places(true)
 print("Atlas opening us ",chart-opened," · Places us ",Time.get_ticks_usec()-chart)
 for i in 3:await process_frame
 check(c.is_visible_in_tree(),"Live chart at the helm")
 h.process_mode=Node.PROCESS_MODE_DISABLED
 var language:=Card.L.current()
 for locale in Card.L.LANGS:
  Card.L._code=locale;Card.L._catalogs.clear()
  a.world.corridor="";a.world.now=0
  select("p8");check_list(0)
  select("p0");check_list(1);check(d.plan_action(c).is_empty(),"No flight to the current dock")
  select("p15");check_list(2)
  if locale==language:await capture("lantern-closed")
  for plan in Line.PLANS:
   a.world.corridor=plan
   a.world.now=0;check_list(3)
   var departure:Dictionary=d.card.lines.back()
   check(departure.text.contains("05 · Linden") and departure.text.contains("Meridian Rift"),"Linden uses contact 19")
   check(departure.aside==Card.t("Boarding"),"Open now")
   if locale==language:await capture("lantern-"+plan)
   a.world.now=Line.DWELL;check_list(3)
   var wait:=Line.wait_at(15,a.world.now,Line.LINK,plan)
   check(d.card.lines.back().aside==Card.t("Arrives in %d:%02d")%[wait/60,wait%60],"Live "+plan+" status")
  a.world.corridor="";check_list(2)
 Card.L._code=language;Card.L._catalogs.clear()
 # More than today's three lines, including a destination too long for
 # a single row. The controls must stay independent of the scrolling text.
 var rows:=d.details(c,d.rows[d.index],c.SEA)
 for i in 9:rows.append(Card.entry("Linden → "+"Meridian".repeat(12),c.INK,17,"ship","2:20"))
 d.card.arrange(rows)
 var top:=d.top
 check(d.card.limit>0,"Details scroll on overflow")
 mouse(Card.BODY.get_center(),MOUSE_BUTTON_WHEEL_DOWN)
 check(d.card.first==1 and d.top==top,"Wheel scrolls only details")
 var event:=InputEventScreenDrag.new()
 var at:=Card.BODY.get_center()
 touch(at,true)
 event.position=c.ui_offset()+(at-Vector2(0,120))*c.ui_scale()
 c.pointer(event);touch(Places.PLAN.get_center(),false)
 check(d.card.first>1 and d.top==top and c.places and not c.ticket.active,"Dragging cannot activate a button")
 d.card.scroll(999)
 check(d.card.first==d.card.limit,"Last line reachable")
 var last:=Card.BODY.position.y
 for i in range(d.card.first,d.card.lines.size()):last+=d.card.lines[i].height
 check(last<=Card.BODY.end.y,"Last page stays above the buttons")
 a.world.corridor="local";a.world.now=0;check_list(3)
 check(d.card.first==0 and d.chosen=="p15","Clamp scroll after timetable change")
 for input in ["mouse","touch","pad","key"]:
  match input:
   "mouse":
    mouse(Places.PLAN.get_center(),MOUSE_BUTTON_LEFT)
    mouse(Places.PLAN.get_center(),MOUSE_BUTTON_LEFT,false)
   "touch":
    touch(Places.PLAN.get_center(),true)
    touch(Places.PLAN.get_center(),false)
   "pad":press(JOY_BUTTON_RIGHT_SHOULDER,true)
   "key":press(KEY_BRACKETRIGHT)
  check(c.ticket.active and c.ticket.target==15,"Preview from Places · "+input)
  if input=="touch":await capture("lantern-offer")
  if input=="pad":press(JOY_BUTTON_A,true)
  else:press(KEY_ESCAPE)
  check(not c.ticket.active and c.places and d.chosen=="p15" and d.top==top,"Back preserves selection")
  check(original==state(),"Preview keeps the prior course and fuel")
 touch(Places.SHOW.get_center(),true);touch(Places.SHOW.get_center(),false)
 check(not c.places and c.focus==15 and helm.page=="Local","Show on map opens the right contact")
 press(KEY_TAB)
 check(d.chosen=="p15" and d.top==top and d.open.has("r0"),"Tree after map reveal")
 check(original==state(),"Showing a contact never commits a route")
 await test_search()
 if not failed:print("ATLAS PLACES PASS")
 h.queue_free();await process_frame;quit(int(failed))
