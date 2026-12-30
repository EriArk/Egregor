# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Second sheet of the same chart plotter. Actions belong to the selected
## stop. The open atlas does not lose its camera or keyboard focus.
const Plan=preload("passage_plan.gd")
const Order=preload("passage_order.gd")
const I=preload("bridge_symbols.gd")
const H=preload("instrument_hardware.gd")
const INK:=Color("fff1d8")
const AQUA:=Color("81ead2")
const BRASS:=Color("ffc77c")
const TEXT:=Color("bed5d6")
const BASE:=Color("09212b")
const RED:=Color("ffa58d")

static func t(key:String)->String:return Plan.t(key)

static func duration(seconds:float)->String:
 var n:=ceili(seconds)
 return "%d:%02d"%[floori(n/60.),n%60]

func totals(c,d,y:float,offer:Dictionary):
 if offer.is_empty():return
 var x:=443.
 var price:=t("%d cr")%offer.total if not (offer.beyond or offer.dry) else "—"
 for item in [["clock","≈ "+duration(offer.seconds),AQUA],["fuel","≈ %.1f"%offer.burn,BRASS],["market","≈ "+price if price!="—" else price,INK]]:
  I.draw(c,item[0],Vector2(x,y),20,item[2])
  d.label(c,x+19,y,item[1],116,18,item[2]);x+=147.

func strip(c,d,e,rows:Array,top:float,offer:Dictionary,compact:=false,proposed:=false):
 var a=c.helm.a
 var count:=mini(3,rows.size())
 var offset:=clampi(e.cursor-1,0,rows.size()-count)
 var gap:=16.
 var span:=float(864+gap)/count
 var height:=85. if compact else 102.
 var x:=576.-(span*count-gap)*.5
 var prev:=Vector2.ZERO
 for i in count:
  var slot:=offset+i
  var row:Dictionary=rows[slot]
  var here:bool=slot==e.cursor
  var width:=minf(395.,span-gap)
  var tile:=Rect2(x+(span-gap-width)/2.,top,width,height)
  var p:=tile.position
  var cy:=tile.get_center().y
  var tone:Color=AQUA if here else TEXT
  if compact and proposed and row!=e.rows[slot]:tone=BRASS
  if i>0:
   c.draw_dashed_line(prev,Vector2(p.x,cy),Color(tone,.7),1.6,5.)
   I.draw(c,"next",Vector2(p.x-8,cy),14,tone)
  prev=Vector2(tile.end.x,cy)
  var marked:bool=here and e.focus in ["stop","inspect"]
  H.plate(c,tile,14,tone if here else Color("405962"),tone.darkened(.44) if here else Color("243d44"))
  H.plate(c,tile.grow(-2),12,Color("235361") if here else Color("1a3540"),Color("18383c") if here else BASE)
  d.hits["pick/"+str(slot)]=tile
  if marked:c.draw_line(p+Vector2(18,height-2),p+Vector2(width-18,height-2),tone,3.,true)
  c.draw_circle(p+Vector2(26,25),15.,tone if here else Color("38565e"),true,-1,true)
  d.label(c,p.x+26,p.y+25,str(slot+1),26,16,BASE if here else INK,.5)
  var known:=Plan.known(a,row.id)
  var name:String=a.CATALOG[row.id].name if known else t("Destination unavailable")
  d.label(c,p.x+51,p.y+25,name,width-94.,21,INK)
  if Order.fixed(row,e.bound):I.draw(c,"pin",p+Vector2(width-22,24.),18,BRASS)
  I.draw(c,Plan.ICONS[Plan.PURPOSES.find(row.intent)],p+Vector2(26,56),18,tone)
  d.label(c,p.x+49,p.y+56,t(row.intent),width-98,16,tone)
  I.draw(c,"auto" if row.land else "manual",p+Vector2(width-22,56.),18,AQUA if row.land else TEXT)
  if not compact and not offer.is_empty():
   var leg:Dictionary=offer.legs[slot]
   var tag:=t("Thrusters") if leg.coast else t("Need %d")%leg.need
   d.label(c,p.x+17,p.y+82,tag,width*.52,15,TEXT)
   d.label(c,tile.end.x-17,p.y+82,t("Leg %s")%duration(leg.seconds+leg.jumps*(a.SHIFT_TIME+3.)),width*.43,15,TEXT,1.)
  x+=span
 if rows.size()>1:
  d.button(c,"prev",Rect2(89,top+height*.5-24,51,48),"","back",false)
  d.button(c,"next",Rect2(1012,top+height*.5-24,51,48),"","next",false)

func actions(c,d,e,a,keys:Array,y:float,commands:Dictionary):
 var span:=974./keys.size()
 for i in keys.size():
  var id:String=keys[i]
  var spec:Array=commands[id]
  var color:Color=spec[2] if spec.size()>2 else AQUA
  d.button(c,id,Rect2(94+i*span,y,span-10.,49.),spec[0],spec[1],id==e.focus,color)

func note(c,d,text:String,colour:Color=TEXT,y:=465.):
 H.lamp(c,Vector2(109,y),colour)
 d.label(c,133,y,text,913,19,colour)

func edit(c,d,e):
 var a=c.helm.a
 var f=c.helm.f
 var row:Dictionary=e.rows[e.cursor]
 var count:int=e.rows.size()
 var label:String=t("Stops")+"   %d / %d"%[e.cursor+1,count]
 d.label(c,118,92,label,298,27)
 totals(c,d,92,e.preview)
 strip(c,d,e,e.rows,134.,e.preview)
 var commands:={
  "purpose":[t("Plan · %s")%t(row.intent),Plan.ICONS[Plan.PURPOSES.find(row.intent)]],
  "landing":[t("Auto dock") if row.land else t("Hold above pad"),"auto" if row.land else "manual",BRASS],
  "earlier":[t("Earlier"),"back"],"later":[t("Later"),"next"],
  "pin":[t("Unpin") if row.pin else t("Pin stop"),"pin",BRASS],
  "remove":[t("Skip") if e.cursor==0 else t("Remove"),"minus",RED],
  "add":[t("Add stop"),"plus"],"insert":[t("Insert before"),"extend"],
  "return":[t("Round trip"),"refresh"],"improve":[t("Reorder"),"tune"],
  "save":[t("Save trip"),"copy"],"saved":[t("Saved trips")+" · "+str(a.itinerary.saved.size()),"list"],
  "plot":[t("Set course"),"course",AQUA]}
 var menu:Array=e.grid(c)
 for i in range(1,5):actions(c,d,e,a,menu[i],[0,252,312,372,509][i],commands)
 if e.notice!="":note(c,d,e.notice,BRASS)
 elif e.preview.is_empty():note(c,d,t("Destination unavailable"),RED)
 elif Plan.here(f)==e.rows.front().id:note(c,d,t("Already here · Skip the first stop"),BRASS)
 elif e.preview.beyond:note(c,d,t("Beyond tank range · Repair or stop"),RED)
 elif e.preview.dry:note(c,d,t("Refuel at a station or use the splitter"),BRASS)
 elif e.focus=="landing":note(c,d,t("Stay seated. At stations, the ship requests landing clearance.") if row.land else t("Autopilot stops above the pad"))
 elif e.focus=="purpose":note(c,d,t("A note to yourself. No order, no charge."))
 elif e.focus in ["pin","improve","earlier","later"]:note(c,d,t("Pinned stops and stops tied to jobs won’t move."))
 elif e.focus=="remove":note(c,d,t("This removes the stop from your draft. Your jobs stay active."))
 elif e.focus=="plot" and a.itinerary.active() and e.rows!=a.itinerary.details:note(c,d,t("This route will replace your current one."),BRASS)
 elif not e.preview.is_empty() and e.preview.legs[0].price>0:
  note(c,d,t("Top up before departure · %d cr")%e.preview.legs[0].price,BRASS)
 else:note(c,d,t("Estimates exclude landing and stops"))

func picker(c,d,e):
 var a=c.helm.a
 d.label(c,119,92,t("Add stop") if e.insert_at==e.rows.size() else t("Insert before"),466.,28)
 var total:=ceili(float(e.places.size())/e.PAGE_SIZE)
 d.label(c,860,92,"%d / %d"%[e.page+1,total],164,21,AQUA,1.)
 for i in mini(e.PAGE_SIZE,e.places.size()-e.page*e.PAGE_SIZE):
  var id:int=e.places[e.page*e.PAGE_SIZE+i]
  var key:="site/"+str(i)
  var r:=Rect2(94+(i%2)*488,142+floori(i*.5)*92,476,78)
  var lit:bool=e.focus==key
  d.button(c,key,r,"","station" if Plan.port(a,id) else "island",lit)
  d.label(c,r.position.x+57,r.position.y+24,a.CATALOG[id].name,390,21,BASE if lit else INK)
  d.label(c,r.position.x+57,r.position.y+53,a.SECTORS[a.CATALOG[id].sector],390,17,BASE if lit else TEXT)
 if e.notice!="":note(c,d,e.notice,BRASS)
 else:note(c,d,t("A note to yourself. No order, no charge."))
 var actions_:={"prev":[t("Previous"),"back"],"next":[t("Next"),"next"],"cancel":[t("Cancel"),"clear"]}
 actions(c,d,e,a,["prev","next","cancel"] if total>1 else ["cancel"],509,actions_)

func archive(c,d,e):
 var a=c.helm.a
 var archive_:Array=a.itinerary.saved
 var writing:bool=e.mode=="name"
 var erase:bool=e.mode=="delete"
 var rows:Array=e.rows if writing else archive_[e.saved_index].stops
 var name:String=e.title if writing else archive_[e.saved_index].name
 var heading:=t("Save trip") if writing else t("Saved trips")+"   %d / %d"%[e.saved_index+1,archive_.size()]
 d.label(c,119,92,heading,493.,27)
 H.plate(c,Rect2(167,151,818,72),16,AQUA if writing or e.focus=="bookmark" else Color("44696f"),BASE)
 H.plate(c,Rect2(169,153,814,68),14,BASE,Color("143437"))
 d.label(c,576,186,name+(" ▏" if writing else ""),767.,29,INK,.5)
 if not writing and not erase and archive_.size()>1:
  d.button(c,"prev",Rect2(94,160,54,54),"","back",false)
  d.button(c,"next",Rect2(1004,160,54,54),"","next",false)
 var n:=rows.size()
 var size:=minf(222.,914./mini(4,n))
 for i in n:
  var k:=i%4
  var col:=mini(n-i+k,4)
  var x:=576.-size*col*.5+k*size
  var y:=269.+floori(i*.25)*58.
  var id:int=rows[i].id
  I.draw(c,"pin" if rows[i].pin else "course",Vector2(x+13,y),17,BRASS if rows[i].pin else AQUA)
  d.label(c,x+30,y,a.CATALOG[id].name if Plan.known(a,id) else "—",size-32.,17,TEXT)
 var msg:=t("Type a name or keep this one") if writing else t("Load into draft · Recalculate from here")
 if erase:msg=t("Delete this saved trip?")
 note(c,d,e.notice if e.notice!="" else msg,BRASS if erase or e.notice!="" else TEXT)
 var actions_:={"cancel":[t("Cancel"),"back"],"write":[t("Save trip"),"copy"],
  "delete":[t("Delete"),"minus",RED],"erase":[t("Delete"),"minus",RED],"load":[t("Load trip"),"list"]}
 var opts:Array=["cancel","write"] if writing else (["cancel","erase"] if erase else ["delete","load"])
 actions(c,d,e,a,opts,509,actions_)

func compare(c,d,e):
 d.label(c,119,92,t("Reorder"),540.,28)
 d.label(c,119,144,t("Current order"),310,20,TEXT)
 totals(c,d,144,e.proposal.before)
 strip(c,d,e,e.rows,172,e.proposal.before,true)
 d.label(c,119,293,t("Suggested order"),310,20,BRASS)
 totals(c,d,293,e.proposal.after)
 strip(c,d,e,e.proposal.rows,321,e.proposal.after,true,true)
 note(c,d,t("Pinned stops and stops tied to jobs won’t move."))
 actions(c,d,e,c.helm.a,["cancel","apply"],509,{"cancel":[t("Cancel"),"back"],"apply":[t("Use this order"),"course"]})

func draw(c,d,e):
 match e.mode:
  "edit":edit(c,d,e)
  "places":picker(c,d,e)
  "name","delete","saved":archive(c,d,e)
  "compare":compare(c,d,e)
