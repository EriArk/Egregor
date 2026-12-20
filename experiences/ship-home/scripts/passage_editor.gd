# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The captain works on a copy. A bookmark is independent of the course,
## even when brought back into the editor. Only "Set course" writes a target.
const Plan=preload("passage_plan.gd")
const Order=preload("passage_order.gd")
const View=preload("passage_editor_face.gd")
const PAGE_SIZE:=6
var active:=false
var mode:="edit"
var rows:=[]
var cursor:=0
var focus:="stop"
var notice:=""
var title:=""
var typed:=false
var places:Array=[]
var insert_at:=-1
var page:=0
var saved_index:=0
var proposal:={}
var preview:={}
var bound:={}
var source:=[]
var view:=View.new()

static func t(key:String)->String:return Plan.t(key)

func start(c,card):
 var f=c.helm.f
 var trip=f.avionics.itinerary
 var offer:Dictionary=card.selected()
 if offer.is_empty():return
 card.armed.clear();card.notice="";card.pressed.clear()
 active=true;mode="edit";cursor=0;focus="stop";notice="";saved_index=0
 source=trip.details.duplicate(true)
 rows=source.duplicate(true) if trip.active() else Plan.rows_for(offer.stops)
 if trip.active() and not card.returning and trip.goal()!=card.target:
  if rows.size()<Plan.MAX_STOPS:
   rows.append(Plan.entry(card.target))
   cursor=rows.size()-1
   notice=t("Added to draft · Back leaves your course intact")
  else:notice=t("Up to %d stops")%Plan.MAX_STOPS
 calculate(c)

func calculate(c):
 bound=Order.obligations(c.helm.f)
 preview=Plan.forecast(c.helm.f,Plan.ids(rows))
 c.queue_redraw()

func edit(c,key:="stop",msg:=""):
 mode="edit";notice=msg;focus=key;proposal={}
 cursor=clampi(cursor,0,rows.size()-1)
 if not focus in grid(c).reduce(func(cols,row):return cols+row,[]):focus="stop"
 calculate(c)

func back(c,card):
 match mode:
  "edit":
   active=false;notice="";card.action="stops";card.pressed.clear();card.rebuild(c)
  "delete":mode="saved";focus="delete";notice=""
  "name":edit(c,"save")
  "saved":edit(c,"saved")
  "places":edit(c,"add" if insert_at==rows.size() else "insert")
  "compare":edit(c,"improve")
 c.queue_redraw()

func grid(c)->Array:
 var trip=c.helm.a.itinerary
 if mode=="places":
  var result:Array=[]
  var available:=mini(PAGE_SIZE,places.size()-page*PAGE_SIZE)
  for i in range(0,available,2):
   var row:=["site/"+str(i)]
   if i+1<available:row.append("site/"+str(i+1))
   result.append(row)
  if places.size()>PAGE_SIZE:result.append(["prev","next"])
  result.append(["cancel"])
  return result
 if mode=="name":return [["cancel","write"]]
 if mode=="saved":return [["bookmark"],["delete","load"]]
 if mode=="delete":return [["cancel","erase"]]
 if mode=="compare":return [["inspect"],["cancel","apply"]]
 var change:=["pin"]
 if cursor>0:change.push_front("earlier")
 if cursor+1<rows.size():change.append("later")
 if rows.size()>1:change.append("remove")
 var controls:Array=[]
 if rows.size()<Plan.MAX_STOPS:controls.append_array(["add","insert"])
 if Plan.here(c.helm.f)>=0 and rows.back().id!=Plan.here(c.helm.f) and rows.size()*2<=Plan.MAX_STOPS:controls.append("return")
 if rows.size()>=3:controls.append("improve")
 var last:=[]
 if not trip.saved.is_empty():last.append("saved")
 if trip.saved.size()<Plan.MAX_SAVED:last.append("save")
 last.append("plot")
 return [["stop"],["purpose","landing"],change,controls,last]

func move(c,side:int,vertical:int):
 var menu:=grid(c)
 for i in menu.size():
  var pos:int=menu[i].find(focus)
  if pos<0:continue
  if vertical!=0:
   var row:Array=menu[posmod(i+vertical,menu.size())]
   var j:=floori((pos+.5)*row.size()/menu[i].size())
   focus=row[clampi(j,0,row.size()-1)]
  elif focus in ["stop","inspect","bookmark"]:
   scroll(c,side)
  elif mode=="places" and focus.begins_with("site/") and (pos+side<0 or pos+side>=menu[i].size()):
   scroll(c,side)
  else:focus=menu[i][posmod(pos+side,menu[i].size())]
  c.queue_redraw();return
 focus=menu[0][0]

func scroll(c,by:int):
 if mode in ["edit","compare"]:
  cursor=posmod(cursor+by,rows.size())
  focus="stop" if mode=="edit" else "inspect"
 elif mode=="saved":
  saved_index=posmod(saved_index+by,c.helm.a.itinerary.saved.size());focus="bookmark"
 elif mode=="places":
  page=posmod(page+by,ceili(float(places.size())/PAGE_SIZE));focus="site/0"
 notice="";c.queue_redraw()

func choose_site(c,before:bool):
 if rows.size()>=Plan.MAX_STOPS:return
 insert_at=cursor if before else rows.size()
 var prev:int=Plan.here(c.helm.f) if insert_at==0 else rows[insert_at-1].id
 var after:int=rows[insert_at].id if before else -1
 var a=c.helm.a
 places=[]
 for id in Plan.R.BERTH_CONTACT:
  if id!=prev and id!=after and Plan.known(a,id):places.append(id)
 if places.is_empty():notice=t("Destination unavailable");return
 places.sort_custom(func(x,y):
  var i:int=a.CATALOG[x].sector;var j:int=a.CATALOG[y].sector
  if i==j:return a.CATALOG[x].name<a.CATALOG[y].name
  return i==a.sector or (j!=a.sector and i<j))
 page=0;mode="places";focus="site/0"

func replace_rows(c,changed:Array,at:int,retain:="stop"):
 if not Plan.valid(changed):
  notice=t("Check the order of stops");return
 rows=changed;cursor=at
 edit(c,retain)

func reorder(c,side:int):
 var j:=cursor+side
 if j<0 or j>=rows.size():return
 if Order.fixed(rows[cursor],bound) or Order.fixed(rows[j],bound):
  notice=t("Pinned or linked to a job");return
 var changed:=rows.duplicate(true)
 changed[cursor]=rows[j];changed[j]=rows[cursor]
 replace_rows(c,changed,j,"earlier" if side<0 else "later")

func set_name(c):
 mode="name";focus="write";typed=false
 var a=c.helm.a
 var first:String=a.CATALOG[rows[0].id].name
 var last:String=a.CATALOG[rows.back().id].name
 var template:=Plan.clean_title(first+(" → "+last if first!=last else ""))
 title=template
 for i in range(2,Plan.MAX_SAVED+2):
  if not a.itinerary.saved.any(func(item):return item.name==title):break
  title=template.left(28)+" "+str(i)

func key(c,e:InputEventKey)->bool:
 if mode!="name":return false
 if e.keycode==KEY_BACKSPACE:
  title=title.left(maxi(0,title.length()-1));typed=true
 elif e.unicode>=32 and e.unicode!=127 and not e.is_command_or_control_pressed() and not e.alt_pressed:
  if not typed:title=""
  if title.length()<32:title+=String.chr(e.unicode)
  typed=true
 else:return false
 notice="";c.queue_redraw();return true

func apply_route(c,card):
 var f=c.helm.f
 var trip=c.helm.a.itinerary
 if f.get_parent().computer.wallet.pending():notice=t("Payment pending");return
 if trip.details!=source:
  notice=t("Conditions changed · Check again");return
 var error:String=trip.select_route(f,Plan.ids(rows),rows)
 if error!="":notice=error;return
 active=false;card.close(c);c.helm.open("")

func act(c,card,id:String):
 if id in ["back","cancel"]:back(c,card);return
 var f=c.helm.f
 var a=f.avionics
 var trip=a.itinerary
 if id in ["left","right","prev","next"]:
  scroll(c,-1 if id in ["left","prev"] else 1);return
 if id.begins_with("pick/") and mode in ["edit","compare"]:
  cursor=clampi(id.get_slice("/",1).to_int(),0,rows.size()-1)
  focus="inspect" if mode=="compare" else "stop";notice="";return
 if not grid(c).any(func(line):return id in line):return
 notice="";focus=id
 match id:
  "stop":focus="purpose"
  "purpose":
   var idx:int=Plan.PURPOSES.find(rows[cursor].intent)
   idx=posmod(idx+1,Plan.PURPOSES.size())
   if Plan.PURPOSES[idx]=="Refuel" and not Plan.port(a,rows[cursor].id):idx+=1
   rows[cursor].intent=Plan.PURPOSES[idx]
  "landing":rows[cursor].land=not rows[cursor].land
  "pin":rows[cursor].pin=not rows[cursor].pin
  "earlier":reorder(c,-1)
  "later":reorder(c,1)
  "remove":
   var changed:=rows.duplicate(true);changed.remove_at(cursor)
   replace_rows(c,changed,cursor)
  "return":
   var changed:=rows.duplicate(true)
   for i in range(rows.size()-2,-1,-1):changed.append(Plan.entry(rows[i].id))
   changed.append(Plan.entry(Plan.here(f), "Visit",true))
   replace_rows(c,changed,changed.size()-1)
  "improve":
   proposal=Order.new().suggest(f,rows)
   if proposal.is_empty():notice=t("No better order for these stops")
   else:
    cursor=0
    while rows[cursor]==proposal.rows[cursor]:cursor+=1
    mode="compare";focus="inspect"
  "inspect":focus="apply"
  "apply":
   if not Order.obligations(f)==proposal.bound or Plan.forecast(f,Plan.ids(rows))!=proposal.before:
    edit(c,"improve",t("Conditions changed · Check again"))
   else:replace_rows(c,proposal.rows,cursor)
  "insert","add":choose_site(c,id=="insert")
  "save":set_name(c)
  "write":
   if Plan.clean_title(title)=="":notice=t("Enter a name");return
   if trip.saved.any(func(item):return item.name==Plan.clean_title(title)):notice=t("Choose another name");return
   if not trip.store_template(f,title,rows):notice=t("Cannot save this course");return
   saved_index=trip.saved.size()-1;edit(c,"saved",t("Trip saved · Course unchanged"))
  "saved":
   saved_index=clampi(saved_index,0,trip.saved.size()-1)
   mode="saved";focus="bookmark"
  "bookmark":focus="load"
  "delete":mode="delete";focus="cancel"
  "erase":
   if not trip.store_template(f,"",[],saved_index):notice=t("Cannot save this course");return
   if trip.saved.is_empty():edit(c,"save")
   else:
    saved_index=mini(saved_index,trip.saved.size()-1);mode="saved";focus="bookmark"
  "load":
   var candidate:Array=trip.saved[saved_index].stops.duplicate(true)
   if Plan.forecast(f,Plan.ids(candidate)).is_empty():notice=t("Destination unavailable");return
   replace_rows(c,candidate,0)
  "plot":apply_route(c,card)
  _:
   if mode=="places" and id.begins_with("site/"):
    var pos:=page*PAGE_SIZE+id.get_slice("/",1).to_int()
    if pos>=places.size() or not Plan.known(a,places[pos]):notice=t("Destination unavailable");return
    var changed:=rows.duplicate(true)
    changed.insert(insert_at,Plan.entry(places[pos]))
    replace_rows(c,changed,insert_at)
 c.queue_redraw()
