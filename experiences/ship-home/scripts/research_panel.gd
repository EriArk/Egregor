# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## A sounding uses the flight computer's coverage mask. Specimen slots
## use the exact two samples selected by the laboratory for this shift.
const SAMPLE_TONES:=[ICE,Color("efbc82"),Color("d9a6ff")]
var need:=0
var collected:=0

func present():
 display(88,92)
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 need=int(row.get("samples_needed",w.expedition.get("need",0)))
 collected=0 if row.has("samples_needed") else int(w.expedition.get("samples",0))

func card(row:Dictionary)->Array:
 if row.id.begins_with("sounding-"):return ["radar",ICE,row.name.get_slice(" · ",0),row.name.get_slice(" · ",1)]
 if row.id=="field-atlas":return ["list",LEAF,row.name,row.measure]
 var role:String=row.name.get_slice(" · ",1)
 return [{"Researcher":"scan","Pilot":"ship","Buggy":"manual"}.get(role,"scan"),{"Pilot":S.GOLD,"Buggy":S.LILAC}.get(role,LEAF),role if role in ["Pilot","Buggy","Researcher"] else row.name,row.measure]

func _draw():
 if not visible or pc.page!=pc.RESEARCH or pc.items.is_empty():return
 ribbon()
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 var color:Color=card(row)[1]
 box(Rect2(42,201,1194,390),WELL,S.LINE,20)
 var atlas:bool=row.id=="field-atlas"
 var sounding:bool=row.id.begins_with("sounding-")
 var label:="AERIAL SURVEY" if sounding else ("PERSONAL ARCHIVE" if atlas else "FIELD LAB   /   ECHO ORCHARD")
 text(Vector2(78,249),label,496,18,color)
 strong(Vector2(78,299),row.name,484,31,S.INK)
 text(Vector2(78,342),row.measure,485,23,color)
 prose(Rect2(78,370,477,174),row.body,21,S.INK)
 if sounding:coverage(w.survey,row.id.trim_prefix("sounding-").to_int())
 elif atlas:
  var st=pc.ship.store
  label_box(Rect2(615,247,556,80),"scan","Field scanner",str(st.field_scans.size())+" records",LEAF)
  label_box(Rect2(615,352,556,80),"chart","Flight surveys",str(w.survey.reports.size())+" charts filed",ICE)
  label_box(Rect2(615,457,556,80),"list","Field notes",str(st.observations.size())+" observations",S.LILAC)
 else:
  for i in 3:specimen(i,w.Trip.LABELS[i])

func coverage(survey,id:int):
 var active:bool=survey.active==id
 var mask:int=survey.mask if active else 0
 var next:int=survey.next_cell() if active else -1
 var c:int=survey.surveyed(mask)
 var origin:=Vector2(631,262)
 box(Rect2(600,230,343,331),FACE,S.LINE,18)
 for i in survey.SIDE*survey.SIDE:
  var pos:=origin+Vector2(i%survey.SIDE,i/survey.SIDE)*57.
  var done:=bool(mask&(1<<i))
  var tone:=S.AQUA if done else (S.GOLD if i==next else S.LINE)
  box(Rect2(pos,Vector2(51,51)),WELL.lerp(tone,.34 if done else .09),tone,9)
  if done or next==i:S.Icons.draw(self,"assigned" if done else "focus",pos+Vector2(26,26),28,tone)
  else:draw_circle(pos+Vector2(26,26),2,S.MUTED)
 text(Vector2(976,288),"CELLS MAPPED",212,17,ICE)
 strong(Vector2(976,341),"%d / %d"%[c,survey.REQUIRED],212,40,S.AQUA)
 gauge(Rect2(976,362,210,10),c,survey.REQUIRED,S.AQUA)
 text(Vector2(976,439),"ABOVE TERRAIN",220,17,ICE)
 strong(Vector2(976,483),"%d – %d m"%[survey.MIN_ALT,survey.MAX_ALT],219,29,S.INK)
 text(Vector2(976,529),"Next cell in gold" if next>=0 else ("Ready to file" if active else "Parallel passes"),211,19,S.GOLD if next>=0 else S.MUTED)

func specimen(i:int,label:String):
 var wanted:=bool(need&(1<<i))
 var done:=bool(collected&(1<<i))
 var tone:Color=SAMPLE_TONES[i] if wanted else S.MUTED
 var x:=688.+201*i
 box(Rect2(x-92,235,184,320),WELL.lerp(tone,.1 if wanted else .025),tone if wanted else S.LINE,18)
 var c:=Vector2(x,352)
 for radius in [64,72]:draw_circle(c,radius,Color(tone,.2),false,1.5,true)
 # A sample vial with water, a sediment bed or floating grains of pollen.
 box(Rect2(x-34,287,68,133),Color(tone,.11),tone,24,2)
 box(Rect2(x-26,328,52,82),Color(tone,.46 if wanted else .08),Color.TRANSPARENT,17,0)
 box(Rect2(x-41,280,82,23),tone,tone,7)
 for n in 15:
  var h:=fposmod(n*21.7,64.)
  var p:=Vector2(x+sin(5.*n)*18,398-(h*.46 if i==1 else h))
  draw_circle(p,2.+n%3,tone,i!=0,-1. if i!=0 else 1.3,true)
 draw_line(Vector2(x-23,311),Vector2(x-23,362),Color(S.INK,.68),3.,true)
 center(Vector2(x,473),label,170,21,S.INK)
 center(Vector2(x,522),"Collected" if done else ("Required" if wanted else "Not requested"),169,18,tone)
