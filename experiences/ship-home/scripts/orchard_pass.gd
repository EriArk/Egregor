# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## Sella's passage, travel choices and the clues already found by the pilot.
const Passage=preload("orchard_passage.gd")
var player:AudioStreamPlayer

func t(value:String)->String:
 return Passage.t(pc.ship,value)

func play_archive():
 if not is_visible_in_tree():return
 if not is_instance_valid(player):
  player=AudioStreamPlayer.new();add_child(player)
  player.stream=preload("res://assets/audio/return-flight/archive.ogg")
  player.bus=&"Effects";player.volume_db=-2.
  visibility_changed.connect(func():
   if not is_visible_in_tree() and is_instance_valid(player):player.stop())
 player.play()

func present():
 heading_font.base_font=pc.ship.training.trip.font()
 if pc.ship.desktop_input:
  pc.nameplate.text=t("A through ticket")
  pc.close_button.text=pc.ship.training.trip.payday.t(pc.close_button.text)
  pc.action.text=t(pc.action.text)
  if pc.atlas_count.text.ends_with(" credits") and pc.atlas_count.text.trim_suffix(" credits").is_valid_int():
   pc.atlas_count.text=pc.ship.training.trip.payday.t("%d credits")%pc.atlas_count.text.to_int()
 display(497,94,Vector2(85,276))

# Preserve the existing ticket geometry and fallback font for ideographs.
func text(at:Vector2,value:String,width:float,px:int,tint:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 var font:Font=pc.ship.training.trip.font()
 while px>14 and font.get_string_size(value,align,-1,px).x>width:px-=1
 draw_string(font,at,value,align,width,px,tint)

func passage_body(r:Rect2,value:String,px:int):
 var font:Font=pc.ship.training.trip.font()
 while px>14 and font.get_multiline_string_size(value,0,r.size.x,px).y>r.size.y:px-=1
 draw_multiline_string(font,r.position+Vector2(0,font.get_ascent(px)),value,0,r.size.x,px,-1,S.INK)

func card(row:Dictionary)->Array:
 var tone:Color=S.GOLD if row.get("goal",-1)>=0 else LEAF
 # Only the small ribbon needs a shorter subtitle. Keep the full details
 # in the selected ticket and in each button's accessibility name.
 var subtitle:String=row.measure
 var w=pc.ship.flight.avionics.world
 var mem:=Passage.journey(w)
 match row.get("orchard",""):
  "route","met":
   if mem.has("arrived"):subtitle=t("The saplings arrived")
   elif mem.has("boarded"):subtitle="Glass Atoll"
   elif mem.has("arranged"):
    var left:int=maxi(0,Passage.arrival(mem)-w.now)
    subtitle=t("Courier · %s" if Passage.route(mem)=="" else "Ferry · %s")%Passage.Journey.clock(left)
   else:subtitle="Reed 03"
  "boarded":subtitle=t("One seat")
  "arranged":subtitle=t("Courier · %s")%Passage.Journey.clock(Passage.due(w.now)-w.now)
  "recorder","hint-recorder":
   subtitle=Passage.L.t("Fishing pier","mission") if pc.ship.desktop_input else "Fishing pier"
 return [row.symbol,tone,row.name,subtitle]

func _draw():
 if not visible or pc.page!=pc.THROUGH or pc.items.is_empty():return
 ribbon()
 var r:Dictionary=pc.items[pc.index]
 var mem:Dictionary=pc.ship.flight.avionics.world.Ticket.journey(pc.ship.flight.avionics.world)
 box(Rect2(42,96,1194,376),WELL,S.LINE,18)
 box(Rect2(727,96,509,376),FACE,S.LINE,18)
 for y in [96,472]:draw_circle(Vector2(727,y),14,S.BG)
 draw_dashed_line(Vector2(727,116),Vector2(727,452),S.MUTED,2.,7.)
 badge(Vector2(111,160),r.symbol,LEAF,32)
 strong(Vector2(168,153),r.name,515,29,S.INK)
 text(Vector2(169,188),r.measure,514,20,S.GOLD)
 var start:=340 if has_chart else 235
 passage_body(Rect2(86,start,592,450-start),r.body,21)
 text(Vector2(763,146),t("PASSAGE   /   ECHO ORCHARD"),420,18,LEAF)
 var milestones:=[["met","Meet Sella","chat"],["boarded","Cross to Glass Atoll","ship"],["arrived","Deliver the saplings","island"]]
 for i in 3:
  var m:Array=milestones[i]
  var complete:bool=m[0] in mem or (i==1 and "arranged" in mem)
  var p:=Vector2(790,207+i*63)
  if i<2:draw_line(p,p+Vector2(0,63),S.LINE,3.)
  badge(p,"assigned" if complete else m[2],LEAF if complete else S.MUTED,21)
  var caption:String=m[1]
  if i==1 and mem.has("arranged"):caption="Travel by ferry" if Passage.route(mem)!="" else "Travel by courier"
  text(p+Vector2(42,7),t(caption),321,21,LEAF if complete else S.INK)
 text(Vector2(768,416),t("CLUES"),100,16,S.MUTED)
 var i:=0
 for key in pc.PassageDesk.T.CLUES:
  var c:=Vector2(895+i*85,409)
  badge(c,"assigned" if key in mem else "search",S.GOLD if key in mem else S.MUTED,20)
  i+=1
