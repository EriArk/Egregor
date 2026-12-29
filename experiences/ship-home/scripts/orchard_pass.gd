# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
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
 if pc.ship.desktop_input:
  pc.nameplate.text=t("A through ticket")
  pc.close_button.text=pc.ship.training.trip.payday.t(pc.close_button.text)
  pc.action.text=t(pc.action.text)
  if pc.atlas_count.text.ends_with(" credits") and pc.atlas_count.text.trim_suffix(" credits").is_valid_int():
   pc.atlas_count.text=pc.ship.training.trip.payday.t("%d credits")%pc.atlas_count.text.to_int()
 arrange(497,94)
 prepare_archive()

func card(row:Dictionary)->Array:
 var tone:Color=HONEY if row.get("goal",-1)>=0 else P.HEAD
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
 return [row.get("symbol","ticket"),tone,row.name,subtitle]

# Printed in the story page. The previous preview was a separate control
# above the text and took half of the available reading area.
func _ticket(mem:Dictionary):
 var booked:=mem.has("arranged") or mem.has("boarded")
 var landed:=mem.has("arrived")
 var status:="ENQUIRY"
 if landed:status="ARRIVED"
 elif mem.has("arranged"):status="FERRY" if Passage.route(mem)!="" else "COURIER"
 elif booked:status="ABOARD"
 var tone:=P.HEAD if landed else OCEAN if booked else HONEY
 var r:=Rect2(73,352,594,96)
 draw_style_box(P.frame(P.SOFT if landed else P.PAPER,P.RULE,0,0,19),r)
 draw_dashed_line(Vector2(493,362),Vector2(493,438),P.RULE,2.,6.)
 journey(Rect2(83,362,400,78),"Echo Orchard","Glass Atoll",tone)
 centered(579,395,t(status),150,18,tone)
 centered(579,422,t("1 passenger"),150,16,P.MUTED)

func _steps(mem:Dictionary):
 P.print_at(self,Vector2(761,151),t("PASSAGE   /   ECHO ORCHARD"),438,20,P.HEAD)
 var milestones:=[["met","Meet Sella","chat"],["boarded","Cross to Glass Atoll","ship"],["arrived","Deliver the saplings","island"]]
 for i in 3:
  var m:Array=milestones[i]
  var completed:bool=m[0] in mem or (i==1 and "arranged" in mem)
  var pos:=Vector2(788,205+i*67)
  if i<2:draw_line(pos,pos+Vector2(0,67),P.RULE,3.)
  archive_stamp(pos,"assigned" if completed else m[2],P.HEAD if completed else P.MUTED,23)
  var caption:String=m[1]
  if i==1 and mem.has("arranged"):caption="Travel by ferry" if Passage.route(mem)!="" else "Travel by courier"
  P.print_at(self,pos+Vector2(43,8),t(caption),361,21,P.HEAD if completed else P.DARK)
 draw_dashed_line(Vector2(762,384),Vector2(1203,384),P.RULE,2.,6.)
 P.print_at(self,Vector2(763,437),t("CLUES"),139,17,P.MUTED)
 var i:=0
 for key in Passage.CLUES:
  archive_stamp(Vector2(937+i*102,429),"assigned" if key in mem else "search",HONEY if key in mem else P.MUTED,21)
  i+=1

func _draw():
 if not visible or pc.page!=pc.THROUGH or pc.items.is_empty():return
 var w=pc.ship.flight.avionics.world
 var mem:=Passage.journey(w)
 var r:Dictionary=pc.items[pc.index]
 var ticket:bool=r.get("orchard","") in ["route","met","open","boarded","arranged"]
 archive(t("A through ticket"),"ticket",pc.latest_label.text)
 P.card(self,Rect2(42,96,658,383))
 P.card(self,Rect2(727,96,509,383))
 archive_stamp(Vector2(109,156),r.get("symbol","ticket"),P.HEAD,31)
 P.print_at(self,Vector2(163,149),r.name,502,28,P.DARK)
 P.print_at(self,Vector2(163,183),r.measure,502,20,HONEY)
 P.lines(self,Rect2(76,211,589,128 if ticket else 235),r.body,21,P.DARK)
 if ticket:_ticket(mem)
 _steps(mem)
 for i in buttons.size():
  if not buttons[i].visible:continue
  var bits:=card(pc.items[first+i])
  archive_row(i,bits[0],bits[2],bits[3],bits[1])
