# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## One short directive in free play. Give the corner back to lessons, panels,
## encounter HUDs and transient notifications when those need it.
const Entries=preload("journal_entries.gd")
const Book=preload("seeker_book.gd")
var ship
var cooldown:=0.
var current:Dictionary={}
var key:=""
var pilot_id:=""
var title:=""
var tip:=""
var heavy:=FontVariation.new()

func _ready():
 mouse_filter=MOUSE_FILTER_IGNORE
 size=Vector2(356,72);position=Vector2(22,54)
 heavy.base_font=ThemeDB.fallback_font;heavy.variation_embolden=.6
 hide()

func _process(delta:float):
 if not ship.cabin_ready or not ship.store.tracked_job:
  hide();key="";current={};return
 if (ship.foot.wheel or ship.contact_ring.visible or ship.suspended_for_focus or ship.transit_locked or ship.editing or ship.riding
  or ship.dock.visible
  or ship.eva.active or ship.harbour.active or ship.crew.seat
  or ship.comms.visible or ship.quick.visible or ship.instruments.page!="" or ship.echoes.on_crown()
  or ship.computer.visible or ship.galley.visible or ship.fabricator.visible or ship.fitting.active
  or ship.survey.visible or ship.fishing.phase!=ship.fishing.Phase.AWAY or ship.mine.active or ship.garden.active):
  hide();cooldown=0.;return
 cooldown-=delta
 if cooldown>0 and key==ship.store.tracked_job and pilot_id==ship.profile:return
 cooldown=.5;key=ship.store.tracked_job;pilot_id=ship.profile
 var row:=Entries.find(ship,key)
 current=row
 if row.is_empty():
  hide()
  # A missing shared manifest can be temporary. Keep its pin until the next sync.
  if not key.begins_with("linden/") and not key.begins_with("carrier/") and not ship.crew.bridge.guest and not ship.flight.remote_helm:
   ship.store.tracked_job=""
  return
 if ship.training.visible or ship.fighter.active or ship.rover.driving or (ship.status.visible and ship.status.get_line_count()>1):
  hide();return
 var space:=get_viewport_rect().size
 scale=Vector2.ONE*clampf(minf(space.x/1280.,space.y/720.),.7,1.25)
 position=Vector2(22,54)*scale
 if not visible or title!=row.title or tip!=row.tip:
  title=row.title;tip=row.tip;show();queue_redraw()

func _draw():
 draw_style_box(Book.Deck.frame(Color("122c29e6"),Color.TRANSPARENT,0,0,15,0),Rect2(Vector2.ZERO,size))
 Book.Icons.draw(self,"pin",Vector2(24,23),21,Color("ffda88"))
 draw_string(heavy,Vector2(44,29),title,0,292,17,Color("ffda88"))
 var font:=ThemeDB.fallback_font
 var px:=18
 while px>14 and font.get_string_size(tip,0,-1,px).x>323:px-=1
 var line:=tip
 while line.length()>1 and font.get_string_size(line,0,-1,px).x>323:line=line.left(-2)+"…"
 draw_string(font,Vector2(17,56),line,0,325,px,Book.PAPER)
