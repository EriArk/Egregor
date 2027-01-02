# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## The survey mask and each sample vial are read from the live assignment.
const SAMPLE_TONES:=[Color("41abc6"),Color("e8ae61"),Color("b589cf")]
const SHORT:=["Water","Sand","Pollen"]
const PORTRAITS=preload("res://assets/fabricator/field_wildlife.res")
const FieldText=preload("expedition_duty/text.gd")
const Chart=preload("survey_pay/terms.gd")
var pictures:=Control.new()
var need:=0
var collected:=0
var _boarding_tick:=-1

func _process(delta:float):
 super._process(delta)
 if not is_visible_in_tree() or not pc or pc.items.is_empty() or pc.index>=pc.items.size():return
 var item:Dictionary=pc.items[pc.index]
 if item.get("field_op")!="researcher" and not item.has("field_plan"):return
 var now:int=pc.ship.flight.avionics.world.now
 if now!=_boarding_tick:
  _boarding_tick=now;queue_redraw()

func setup(computer):
 capacity=6
 super.setup(computer)
 pictures.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(pictures)

func present():
 var row:Dictionary=pc.items[pc.index]
 for child in pictures.get_children():pictures.remove_child(child);child.queue_free()
 if row.id==pc.ship.survey.FISH:
  var i:=0
  for key in pc.ship.survey.NOTES:
   var art:Control=pc.item_art({"id":key})
   if art:
    art.mouse_filter=MOUSE_FILTER_IGNORE
    art.position=Vector2(791+i*203,204);art.size=Vector2(167,112)
    pictures.add_child(art)
   i+=1
 var w=pc.ship.flight.avionics.world
 need=int(row.get("samples_needed",w.expedition.get("need",0)))
 collected=0 if row.has("samples_needed") else int(w.expedition.get("samples",0))
 arrange_counter(117. if row.id in ["field-status","field-idle"] and pc.items.size()==1 else 396.)

func requests():
 for i in buttons.size():
  if not buttons[i].visible:continue
  var item:Dictionary=pc.items[first+i]
  if item.id.begins_with("sounding-"):
   var pay:int=item.survey_offer.pay
   tile(i,item.name.get_slice(" · ",0),item.name.get_slice(" · ",1),"radar",P.BLUE,OCEAN,"+"+pc.desk.t("%d cr")%pay)
  elif item.has("biology"):tile(i,item.name,pc.desk.t("Dr. Neri"),item.symbol,P.SOFT,P.HEAD,pc.desk.t("Active") if item.active else "Echo Orchard")
  elif item.has("meal"):preload("field_meals/paper.gd").tile(self,i,item)
  elif item.has("field_plan"):
   tile(i,item.name,item.field_pair,"scan",P.LILAC,PLUM,item.get("field_pay",""))
  elif item.has("samples_needed"):
   var op:String=item.field_op
   var icon:String={"pilot":"ship","traverse":"manual","researcher":"scan"}[op]
   tile(i,item.name,item.field_pair,icon,P.SUN if op=="pilot" else P.LILAC,HONEY if op=="pilot" else PLUM,item.field_pay)
  else:tile(i,item.name,item.measure,"scan",P.LILAC,PLUM,item.get("field_pay",""))

func _draw():
 if not visible or pc.page!=pc.RESEARCH or pc.items.is_empty():return
 paper("Research","scan",pc.latest_label.text)
 requests()
 var row:Dictionary=pc.items[pc.index]
 if row.id.begins_with("sounding-"):
  coverage(pc.ship.flight.avionics.world,row.id.trim_prefix("sounding-").to_int())
 elif row.has("biology"):
  heading(row.name,row.symbol,P.SOFT,P.HEAD)
  if row.id==pc.ship.survey.FISH:
   var i:=0
   for key:String in pc.ship.survey.NOTES:
    var x:=780.+i*203
    box(Rect2(x,194,194,159),P.BLUE.lerp(P.CREAM,.28),P.BLUE,20)
    centered(x+97,336,pc.desk.t(pc.ship.Catch.SPECIES[key][0]),179,19,P.HEAD)
    i+=1
  else:
   box(Rect2(780,194,401,159),P.SOFT,P.RULE,20)
   draw_texture_rect_region(PORTRAITS,Rect2(906,198,149,149),PORTRAITS.get_meta("plates")["reedhare"])
  P.lines(self,Rect2(780,367,401,105),row.body,19,INK)
  note(pc.desk.t("Hand in at the lab aquarium.") if row.active else "")
 elif row.id=="reed-study":preload("meridian_watch/study.gd").draw(self)
 elif row.id=="empty":
  heading(preload("game_language.gd").t("No open requests","contact-signs"),"scan",P.BLUE,P.HEAD)
  note(pc.desk.t("Try the mission board at another port."))
 else:field_case(row)

func coverage(w,id:int):
 var survey=w.survey
 var brief:Array=survey.BRIEFS[id]
 var active:bool=survey.active==id
 var mask:int=survey.progress(id)
 var next:int=survey.next_cell() if active else -1
 var c:int=survey.surveyed(mask)
 heading(pc.desk.t("Aerial survey"),"radar",P.BLUE,OCEAN)
 for i in survey.SIDE*survey.SIDE:
  var pos:=Vector2(781,201)+Vector2(i%survey.SIDE,i/survey.SIDE)*39.
  var done:=bool(mask&(1<<i))
  box(Rect2(pos,Vector2(34,34)),P.SEA if done else P.SUN if next==i else P.PAPER,P.RULE,9,0)
  if done or next==i:S.Icons.draw(self,"assigned" if done else "focus",pos+Vector2(17,17),22,P.CREAM if done else HONEY)
  else:draw_circle(pos+Vector2(17,17),2,P.RULE)
 var stats:=[[pc.desk.t("Mapped"),"%d / %d"%[c,survey.SIDE*survey.SIDE]],[pc.desk.t("Above ground"),pc.desk.t("%d–%d m")%[survey.MIN_ALT,survey.MAX_ALT]],[Chart.t("Reward"),"+"+pc.desk.t("%d cr")%survey.fee(id)]]
 for i in stats.size():
  P.print_at(self,Vector2(998,219+67*i),stats[i][0],182,18,P.MUTED)
  P.print_at(self,Vector2(998,248+67*i),stats[i][1],182,25,HONEY if i==2 else INK)
 divider(407)
 P.lines(self,Rect2(780,420,401,53),pc.desk.t(brief[2]),19)
 var tip:String=Chart.t("Map 20 of 25 cells. Return to %s.")%w.R.CONTACTS[brief[0]].name
 if active and next>=0:tip=Chart.t("Map 20 of 25 cells.")+" "+Chart.t("Sensors on · Normal thrust")
 elif c>=survey.REQUIRED:tip=pc.desk.t("File at %s.")%w.R.CONTACTS[brief[0]].name
 note(tip)

func field_case(row:Dictionary):
 if row.id=="field-idle":
  heading("Field office","scan",P.LILAC,PLUM)
  P.lines(self,Rect2(780,215,401,174),row.body,22)
  return
 var finished:bool=row.id=="field-status" and pc.ship.flight.avionics.world.expedition.get("phase")=="done"
 heading(row.get("field_title","Filed samples" if finished else "Sample case"),"bag",P.LILAC,PLUM)
 for i in 3:specimen(i)
 divider(364)
 var body:String=row.body
 var boarding:=""
 if row.has("samples_needed") and (row.field_op=="researcher" or row.has("field_plan")) and message.is_empty():
  var w=pc.ship.flight.avionics.world
  boarding=pc.FieldCounter.boarding(w,w.Trip.LAB)
 P.lines(self,Rect2(780,381,401,139 if message.is_empty() and boarding.is_empty() else 90),body,18 if row.has("field_title") else 20)
 note(boarding,P.HEAD)

func specimen(i:int):
 var wanted:=bool(need&(1<<i))
 var done:=bool(collected&(1<<i))
 var tone:Color=SAMPLE_TONES[i] if wanted else P.RULE
 var x:=843.+138*i
 box(Rect2(x-63,196,126,151),P.CREAM.lerp(tone,.21 if wanted else .08),tone,21)
 # Graduated glass, a curved meniscus and matter appropriate to each vial.
 box(Rect2(x-22,214,44,76),P.CREAM,tone,15,2)
 box(Rect2(x-17,245,34,40),tone.lightened(.23) if wanted else P.PAPER,Color.TRANSPARENT,11,0)
 box(Rect2(x-26,207,52,15),tone.darkened(.21) if wanted else tone,tone,5)
 if wanted:
  for n in 10:
   var p:=Vector2(x+sin(5.*n)*11,278-fposmod(n*17.6,16. if i==1 else 29.))
   draw_circle(p,1.6+n%2,tone.darkened(.23) if i else P.CREAM,i!=0,-1. if i!=0 else 1.2,true)
  draw_line(Vector2(x-13,231),Vector2(x-13,267),Color(P.CREAM,.88),3.,true)
 if done:
  draw_circle(Vector2(x+32,272),14,P.SEA)
  S.Icons.draw(self,"assigned",Vector2(x+32,272),19,P.CREAM)
 var row:Dictionary=pc.items[pc.index]
 if row.has("field_title"):
  centered(x,312,FieldText.sample(i),119,19,INK)
  if row.has("field_archive"):
   centered(x,335,FieldText.t("Archive · %d")%int(row.field_archive[i]),119,16,P.HEAD)
  else:
   var caption:=FieldText.t("Collected") if done else FieldText.t("Required") if wanted else "—"
   centered(x,335,caption,119,16,P.HEAD if wanted else P.MUTED)
  return
 centered(x,312,SHORT[i],119,19,INK)
 centered(x,335,"Collected" if done else ("Required" if wanted else "Unused"),119,16,P.HEAD if wanted else P.MUTED)
