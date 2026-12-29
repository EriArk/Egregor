# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One spread for the pilot's course. Only the position in the list belongs
## to the reader. The course owns the objectives, their order and all proof.
const Story=preload("academy_day/chapter.gd")
const Record=preload("pilot_card/entries.gd")
const Yard=preload("keel_book/rules.gd")
const Entries=preload("journal_entries.gd")
const Language=preload("game_language.gd")
const KEY:="academy/first-day"
const WINDOW:=4
var _session:=0
var _step:=""
var _start:=0

static func t(source:String)->String:
 return Language.t(source,"journal-academy")

static func _owned(h)->bool:
 if not h.get(&"day") or not h.day.ready() or h.crew.bridge.guest or h.flight.remote_helm:return false
 var pilot=h.day.pilot
 return pilot==h.store.pilot and pilot.profile==h.profile and not h.profile.is_empty() and not pilot.actor.is_empty()

func append_pages(book)->void:
 var h=book.ship
 if book.tab==book.LATER or not _owned(h):return
 var pilot=h.day.pilot
 var course=pilot.course
 if book.archive!=course.graduated:return
 var now:Dictionary=course.current()
 if not book.archive and now.is_empty():return
 var progress:Dictionary=course.progress()
 var goals:Array[Dictionary]=[]
 var steps:=[]
 var focus:=0
 var available:=false
 for page:Dictionary in course.itinerary():
  if page.completed!=book.archive:continue
  if page.goal==now.get("goal"):
   focus=goals.size()
   available=page.available
  goals.append(page)
  steps.append([page.title,page.completed])
 if goals.is_empty():return
 var session:int=pilot.get_instance_id()
 var step:String=now.get("id","")
 if session!=_session or step!=_step:
  _session=session
  _step=step
  _start=focus-focus%WINDOW
 if _start>=goals.size():_start=0
 var story:=Story.heading(now,course)
 if story.is_empty():return
 var row:=Entries.entry(KEY,story.title,"course",-1,0,story.hint,steps)
 row.story=story
 row.details=false
 row.academy=goals
 row.current=now
 row.progress=progress
 row.available=available
 row.session=session
 row.course=course.get_instance_id()
 row.endpoint=Language.t("Threshold Isle","pilot-card") if book.archive else now.landmark
 row.serial=""
 row.work=""
 # Only a real local reservation may be shown. Before registration the
 # predictable serial alone doesn't mean that a ship is being built.
 var hull:Dictionary=pilot.world.keel.display(pilot.actor)
 var stage:=Yard.STAGES.find(hull.get("stage",""))
 if hull.get("booked",false) and stage>0 and hull.get("serial")==course.serial():
  row.serial=hull.serial
  row.work=Language.t(Record.WORK[Yard.ACTIONS[stage-1]],"pilot-card")
 if book.archive:book.pages.append(row)
 else:book.pages.push_front(row)

# Only a walking route can be offered here. The journal never plots a
# flight, selects a navigation contact or issues a manual map proof.
static func _stop(h,row:Dictionary)->String:
 if not row.available or not h.day.ashore() or h.day.opening.busy():return ""
 var isle=h.day.grounds()
 if not isle or not h.day.pilot.course.completed("rise"):return ""
 var place:String=row.current.place
 if place=="flight":place="deck"
 if place=="deck" and not h.day.parked():return ""
 return place if isle.trail.stops.has(place) else ""

func actions(book,row:Dictionary)->Array:
 var keys:=[]
 if row.details:
  if row.academy.size()>WINDOW:keys.append("Next page")
  keys.append("Overview")
  return keys
 if book.archive or row.current.get("goal")!="graduate":keys.append("Activities")
 var h=book.ship
 row.stop=""
 if not book.archive and _owned(h) and row.session==h.day.pilot.get_instance_id() and row.course==h.day.pilot.course.get_instance_id():
  row.stop=_stop(h,row)
  row.previous=h.day.chosen
  # A practice route can temporarily cover the pilot's saved destination.
  row.route=h.day.pilot.route.duplicate()
  if row.stop!="" and row.stop!=row.previous:
   keys.append("Replace route" if row.previous!="" or row.route.has("stop") else "Set route")
 return keys

func label(key:String,row:Dictionary)->String:
 if key=="Set route":return Language.t("To the gangway" if row.stop=="deck" else key,"pilot-card")
 return t(key)

func act(book,row:Dictionary,slot:int)->void:
 var h=book.ship
 if slot<0 or slot>=book.action_keys.size() or not book.is_visible_in_tree():return
 if not h.paused or h.menu.page!="journal" or h.menu.journal!=book or h.closing or h.transit_locked or h.suspended_for_focus:return
 if not _owned(h) or book.reader!=h.profile or row.session!=h.day.pilot.get_instance_id():
  book.open()
  return
 var course=h.day.pilot.course
 var now:Dictionary=course.current()
 if row.course!=course.get_instance_id() or course.graduated!=book.archive or now.get("id")!=row.current.get("id") \
   or row.progress!=course.progress():
  book.section(book.tab)
  return
 match book.action_keys[slot]:
  "Activities","Overview":
   row.details=not row.details
   slot=0
  "Next page":
   _start=_start+WINDOW if _start+WINDOW<row.academy.size() else 0
  "Set route","Replace route":
   if not book.archive and not now.is_empty() and now.place==row.current.place and row.stop!="" \
     and row.previous==h.day.chosen and row.route==h.day.pilot.route and _stop(h,row)==row.stop:
    h.day.set_destination(row.stop)
 book.present(slot)

func dismiss(book)->bool:
 if book.index<0 or book.index>=book.pages.size() or not book.pages[book.index].get("details",false):return false
 var row:Dictionary=book.pages[book.index]
 if not row.has("academy"):return false
 row.details=false
 book.present()
 return true

# Reuse the ship's actual order for the test flight and the signed log.
static func postcard(book,row:Dictionary)->void:
 var ink:=Color("143b40")
 var mint:=Color("94e6da")
 book.box(Rect2(10,10,421,206),ink,4)
 for i in 10:
  var x:=float(i)*40.+40.
  book.draw_line(Vector2(x,24),Vector2(x,202),Color("275053"),1.)
 for y in [45.,85.,125.,165.]:book.draw_line(Vector2(22,y),Vector2(414,y),Color("275053"),1.)
 book.Icons.draw(book,"ship",Vector2(86,101),94,mint)
 book.text(Vector2(151,88),"Wayfarer",38,book.PAPER,245)
 book.text(Vector2(151,126),row.serial,23,mint,258)
 book.draw_line(Vector2(34,152),Vector2(405,152),Color("568583"),1.5)
 book.text(Vector2(36,189),row.work,21,book.PAPER,370)

static func landmark(row:Dictionary)->String:
 var place:String=Language.t("Wayfarer · gangway","academy-day") if row.stop=="deck" else row.endpoint
 return t("Route set")+"  ·  "+place if row.stop!="" and row.stop==row.previous else place

static func overview(book,row:Dictionary)->void:
 # The right page is a first-person log. No checklist, next button,
 # or suggested route is needed to make progress in the world.
 book.text(Vector2(693,166),t("Day one on Threshold"),28,book.INK,438)
 book.Paper.lines(book,Rect2(693,191,436,176),row.story.note,22,book.INK)
 if row.serial.is_empty():return
 book.draw_dashed_line(Vector2(693,390),Vector2(1125,390),Color("c6bea4"),2.,6.)
 book.Icons.draw(book,"assigned" if book.archive else "ship",Vector2(715,426),34,book.TEAL)
 book.text(Vector2(746,434),t("Flight log" if book.archive else "Shipyard order"),21,book.TEAL,375)
 if book.photo:
  book.text(Vector2(693,473),"Wayfarer  ·  "+row.serial,22,book.INK,436)
  book.text(Vector2(693,505),row.work,20,book.PEN,437)
 else:
  book.Paper.lines(book,Rect2(693,448,436,70),t("Threshold · Pad 33") if not book.archive else t("Wayfarer received"),20,book.INK)

func checklist(book,row:Dictionary)->void:
 if not row.details:
  overview(book,row)
  return
 var top:=166.
 var count:int=row.academy.size()
 var heading:=Language.t("Record","pilot-card") if book.archive else t("Goals left · %d")%row.progress.remaining
 book.text(Vector2(693,top),heading,27,book.INK,331)
 if count>WINDOW:
  var counter:="%d / %d"%[floori(float(_start)/WINDOW)+1,ceili(float(count)/WINDOW)]
  book.text(Vector2(1028,top),counter,18,book.PLUM,100,HORIZONTAL_ALIGNMENT_RIGHT)
 var stride:=78.
 var first:=230.
 var end:=mini(_start+WINDOW,count)
 for i in range(_start,end):
  var page:Dictionary=row.academy[i]
  var current:bool=page.goal==row.current.get("goal")
  var at:=Vector2(713,first+(i-_start)*stride)
  if i+1<end:book.draw_dashed_line(at,at+Vector2(0,stride),Color("a4b499"),2.,5.)
  var accent:Color=book.TEAL if page.completed else book.HONEY if current else Color("dbd4be")
  book.draw_circle(at,16,accent)
  if page.completed:
   book.draw_polyline(PackedVector2Array([at+Vector2(-8,0),at+Vector2(-2,6),at+Vector2(8,-6)]),book.PAPER,3.,true)
  elif current:book.Icons.draw(book,"next",at,20,book.INK)
  elif page.available:book.draw_circle(at,5,book.TEAL)
  var place:String=page.landmark
  if not page.available and not page.completed:place=t("Later · %s")%place
  book.text(at+Vector2(32,-1),page.title,20,book.INK if current else book.PEN,390)
  book.text(at+Vector2(32,21),place,17,book.TEAL if current else book.PEN,390)
