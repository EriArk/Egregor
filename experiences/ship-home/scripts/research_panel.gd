# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_counter.gd"
## The survey mask and each sample vial are read from the live assignment.
const SAMPLE_TONES:=[Color("41abc6"),Color("e8ae61"),Color("b589cf")]
const SHORT:=["Water","Sand","Pollen"]
var need:=0
var collected:=0

func setup(computer):
 capacity=5
 super.setup(computer)

func present():
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 need=int(row.get("samples_needed",w.expedition.get("need",0)))
 collected=0 if row.has("samples_needed") else int(w.expedition.get("samples",0))
 if row.id=="field-atlas":pc.action.text="Open field atlas"
 arrange_counter(117. if row.id in ["field-status","field-idle"] and pc.items.size()==1 else 396.)

func requests():
 for i in buttons.size():
  if not buttons[i].visible:continue
  var item:Dictionary=pc.items[first+i]
  if item.id.begins_with("sounding-"):
   var active:bool=pc.ship.flight.avionics.world.survey.active==item.id.trim_prefix("sounding-").to_int()
   tile(i,item.name.get_slice(" · ",0),item.name.get_slice(" · ",1),"radar",P.BLUE,OCEAN,item.measure if active else "Survey")
  elif item.id=="field-atlas":tile(i,"Field atlas",item.measure,"list",P.SOFT,P.HEAD)
  elif item.has("samples_needed"):
   var op:String=item.field_op
   var icon:String={"pilot":"ship","traverse":"manual","researcher":"scan"}[op]
   var name:String={"pilot":"Pilot","traverse":"Buggy survey","researcher":"Researcher"}[op]
   tile(i,name,item.measure.get_slice("/",1).strip_edges(),icon,P.SUN if op=="pilot" else P.LILAC,HONEY if op=="pilot" else PLUM,item.measure.get_slice("/",0).strip_edges())
  else:tile(i,item.name,item.measure,"scan",P.LILAC,PLUM)

func _draw():
 if not visible or pc.page!=pc.RESEARCH or pc.items.is_empty():return
 paper("Research","scan",pc.latest_label.text)
 requests()
 var row:Dictionary=pc.items[pc.index]
 if row.id.begins_with("sounding-"):
  coverage(pc.ship.flight.avionics.world,row.id.trim_prefix("sounding-").to_int())
 elif row.id=="field-atlas":archive()
 else:field_case(row)

func archive():
 var st=pc.ship.store
 var records:=[["scan","Scans",st.field_scans.size()],["chart","Charts filed",pc.ship.flight.avionics.world.survey.reports.size()],["list","Observations",st.observations.size()]]
 heading("Discoveries","list",P.SOFT,P.HEAD)
 for i in records.size():
  var y:=238+i*86
  box(Rect2(780,y-35,401,70),P.PAPER,P.RULE,18)
  S.Icons.draw(self,records[i][0],Vector2(818,y),34,P.HEAD)
  P.print_at(self,Vector2(855,y+7),records[i][1],217,21,INK)
  P.print_at(self,Vector2(1071,y+8),str(records[i][2]),91,25,P.HEAD,2)
 note("Browse the records from your travels.")

func coverage(w,id:int):
 var survey=w.survey
 var brief:Array=survey.BRIEFS[id]
 var active:bool=survey.active==id
 var mask:int=survey.mask if active else 0
 var next:int=survey.next_cell() if active else -1
 var c:int=survey.surveyed(mask)
 heading("Aerial survey","radar",P.BLUE,OCEAN)
 for i in survey.SIDE*survey.SIDE:
  var pos:=Vector2(781,201)+Vector2(i%survey.SIDE,i/survey.SIDE)*39.
  var done:=bool(mask&(1<<i))
  box(Rect2(pos,Vector2(34,34)),P.SEA if done else P.SUN if next==i else P.PAPER,P.RULE,9,0)
  if done or next==i:S.Icons.draw(self,"assigned" if done else "focus",pos+Vector2(17,17),22,P.CREAM if done else HONEY)
  else:draw_circle(pos+Vector2(17,17),2,P.RULE)
 var stats:=[["Mapped","%d / %d"%[c,survey.REQUIRED]],["Above ground","%d–%d m"%[survey.MIN_ALT,survey.MAX_ALT]],["Chart fee","+%d cr"%w.CHART_FEE]]
 for i in stats.size():
  P.print_at(self,Vector2(998,219+67*i),stats[i][0],182,18,P.MUTED)
  P.print_at(self,Vector2(998,248+67*i),stats[i][1],182,25,HONEY if i==2 else INK)
 divider(407)
 P.lines(self,Rect2(780,420,401,53),brief[2],19)
 var tip:="Fly parallel passes with sensors on."
 if active:tip="Map the gold cell next." if next>=0 else "File at %s."%w.R.CONTACTS[brief[0]].name
 note(tip)

func field_case(row:Dictionary):
 if row.id=="field-idle":
  heading("Field office","scan",P.LILAC,PLUM)
  P.lines(self,Rect2(780,215,401,174),row.body,22)
  return
 var finished:bool=row.id=="field-status" and pc.ship.flight.avionics.world.expedition.get("phase")=="done"
 heading("Filed samples" if finished else "Sample case","bag",P.LILAC,PLUM)
 for i in 3:specimen(i)
 divider(364)
 var body:String=row.body
 if row.has("samples_needed"):body=body.trim_prefix(pc.ship.flight.avionics.world.Trip.brief(need)+"\n")
 if row.id=="field-status" and "Still needed" in body:
  body=body.get_slice("\n",0)
  if "Suggested next stop" in row.body:body+="\nNext · "+row.body.get_slice("Suggested next stop · ",1)
 P.lines(self,Rect2(780,381,401,139 if message=="" else 90),body,20)
 note()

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
 centered(x,312,SHORT[i],119,19,INK)
 centered(x,335,"Collected" if done else ("Required" if wanted else "Unused"),119,16,P.HEAD if wanted else P.MUTED)
