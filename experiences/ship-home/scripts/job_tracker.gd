# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## One short directive in free play. Give the corner back to lessons, panels,
## encounter HUDs and transient notifications when those need it.
const Entries=preload("journal_entries.gd")
const Book=preload("seeker_book.gd")
const Paper=preload("world_paper.gd")
var flying:=false
var ship
var cooldown:=0.
var current:Dictionary={}
var key:=""
var pilot_id:=""
var last_status:=""
var title:=""
var tip:=""
var heavy:=FontVariation.new()
var pins:=preload("mission_tracking.gd").new()

func bind_profile():
 hide();current={};key="";pilot_id="";cooldown=0.
 pins.bind_profile()

func _ready():
 pins.setup(ship)
 mouse_filter=MOUSE_FILTER_IGNORE
 size=Vector2(356,72);position=Vector2(22,54)
 heavy.base_font=ThemeDB.fallback_font;heavy.variation_embolden=.6
 hide()

func quiet_deck() -> bool:
 return not ship.outside and not ship.walker.seated and (ship.flight.autopilot.active() or is_instance_valid(ship.leisure))

func _process(delta:float):
 if not ship.cabin_ready or not ship.store.tracked_job:
  hide();key="";current={};return
 if ((ship.get(&"speech") and ship.speech.visible) or ship.foot.wheel or ship.contact_ring.visible or ship.suspended_for_focus or ship.transit_locked or ship.editing or ship.riding
  or ship.dock.visible or quiet_deck()
  or ship.eva.active or (ship.harbour.active or ship.frontier.active) or ship.crew.seat
  or ship.comms.visible or ship.quick.visible or ship.instruments.page!="" or ship.echoes.on_crown()
  or ship.computer.visible or ship.galley.visible or ship.fabricator.visible or ship.fitting.active
  or ship.survey.visible or ship.fishing.phase!=ship.fishing.Phase.AWAY or ship.mine.active or ship.garden.active):
  hide();cooldown=0.;return
 cooldown-=delta
 var gps=ship.beacons
 var status:String=gps.status if gps.last_key==ship.store.tracked_job else ""
 if cooldown>0 and flying==ship.walker.seated and key==ship.store.tracked_job and pilot_id==ship.profile and status==last_status:return
 last_status=status
 cooldown=Traits.value(Traits.current(ship),"management","refocus_time",.5);key=ship.store.tracked_job;pilot_id=ship.profile
 var row:=Entries.find(ship,key)
 current=row
 if row.is_empty():
  # A stale lookup is not a completion. Never guess the missing coordinates.
  row={"title":gps.text("Checking assignment"),"tip":gps.text("Updating waypoint…")}
 elif row.has("frontier") or row.has("waybill"):
  row=row.duplicate()
  row.tip=ship.store.frontier.compass(ship,row)
  status=""
 elif row.has("lot"):
  var lot:Dictionary=ship.computer.freight.manifest()
  row=row.duplicate()
  var action:="Unload at %s" if row.goal==ship.passage_site() else "Deliver to %s"
  row.tip=gps.text(action if lot.stage==2 else "Load at %s")%Entries.place(row.goal)
  row.title="%d × %s"%[lot.units,gps.text(lot.cargo)]
 elif row.key in ship.survey.JOBS:
  row=row.duplicate()
  row.title=gps.text(row.title);row.tip=gps.text(row.tip)
 if status!="" and not current.is_empty():
  row=row.duplicate()
  row.tip=gps.text(status)
 if gps.path.manual or ship.training.visible or ship.fighter.active or ship.rover.driving or ship.status.visible:
  hide();return
 var space:=get_viewport_rect().size
 scale=Vector2.ONE*clampf(minf(space.x/1280.,space.y/720.),.7,1.25)
 position=Vector2(22,54)*scale
 if not visible or title!=row.title or tip!=row.tip or flying!=ship.walker.seated:
  flying=ship.walker.seated
  heavy.base_font=ship.training.trip.font() if flying else Paper.face(900)
  title=row.title;tip=row.tip;show();queue_redraw()

func _draw():
 var heading:=Color("ffda88") if flying else Paper.HEAD
 if flying:draw_style_box(Book.Deck.frame(Color("122c29e6"),Color.TRANSPARENT,0,0,15,0),Rect2(Vector2.ZERO,size))
 else:Paper.card(self,Rect2(Vector2.ZERO,size),Paper.CREAM,18)
 Book.Icons.draw(self,"pin",Vector2(24,23),21,heading)
 draw_string(heavy,Vector2(44,29),title,0,292,17,heading)
 var font:Font=ship.training.trip.font() if flying else Paper.face(800)
 var px:=18
 while px>14 and font.get_string_size(tip,0,-1,px).x>323:px-=1
 var line:=tip
 while line.length()>1 and font.get_string_size(line,0,-1,px).x>323:line=line.left(-2)+"…"
 draw_string(font,Vector2(17,56),line,0,325,px,Book.PAPER if flying else Paper.INK)
