# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Dialogue, tactile rows and the same prompts for pad and mouse.
const L=preload("ledger.gd")
const Food=L.Recipe
const Paper=preload("res://scripts/world_paper.gd")
const Sheet=preload("../fares/choice_sheet.gd")

static func t(line:String)->String:return L.t(line)
static func flavour(v,k)->String:
 return Food.mix(v.entry.habitat.biome,k.choice(v)) if k.choice(v)>=0 else t("Choose a blend at the sideboard")

static func say(v,k,index:int,line:String,note:String)->void:
 var host:=t(Food.COMPANY[Food.occupation(v.entry)]) if index==0 else t("Neighbour")
 if index==1 and k.room.resident:host=Food.Neighbour.person(v.id)
 k.room.voice=index
 v.conversation.show(v,host,line,note,k.room.people[index].key)

static func list(v,rows:Array,spot:String,select_item:="")->void:
 rows.append(["close",v.t("Back")])
 v.open_menu(rows,spot,false)
 if select_item!="":
  for i in rows.size():
   if rows[i][0]==select_item:v.cursor=i;break
 v.panel.reset()

static func open(v,k,spot:String)->void:
 match spot:
  "meet_table":table(v,k)
  "meet_shelf":shelf(v,k)
  "meet_stove":stove(v,k)

static func table(v,k,seat:=0)->void:
 var status:int=k.phase(v)
 var rows:=[]
 var site:String=v.entry.habitat.biome
 var line:=t(Food.MEET[Food.occupation(v.entry)])
 var note:=Food.meal(site)
 var where:String=v.Log.address(v.id)
 match status:
  L.OPEN:
   rows.append(["meal_invite",t("Ring the supper bell"),v.id])
   note+="   ·   "+t("The kitchen’s stocked.")
  L.INVITED:
   rows.append(["meal_find",t("Choose a blend at the sideboard"),v.id,"meet_shelf"])
   line=t("The jars? Just on your right as you come in.")
   note=t("House blend")+"   ·   "+Food.mix(site,Food.favourite(v.id,site))
  L.CHOSEN:
   rows.append(["meal_find",t("Warm the kettle"),v.id,"meet_stove"])
   rows.append(["meal_find",t("Choose another blend"),v.id,"meet_shelf"])
   line=t("The kettle? Over on the far side of the kitchen.")
   note=flavour(v,k)+"   ·   "+Food.request(v.id,k.choice(v))
  L.SERVED:
   rows.append(["meal_share",t("Raise a cup with the neighbours"),v.id,k.choice(v)])
   line=t("How did you get us all to sit down at once?")
   note+="   ·   "+flavour(v,k)
  L.SHARED:
   rows.append(["meal_toast",t("Another toast"),v.id])
   line=t("We still put a cup out for you.")
   note+="   ·   "+flavour(v,k)
 if status>=L.INVITED:
  if seat!=1:rows.append(["meal_chat",Food.Neighbour.person(v.id) if k.room.resident else t("The seat by the window"),v.id,1])
  if seat!=0:rows.append(["meal_chat",t(Food.COMPANY[Food.occupation(v.entry)]),v.id,0])
 if status>=L.SERVED and seat!=2:rows.append(["meal_chat",t("The seat by the stove"),v.id,2])
 if status==L.SHARED:rows.append(["meal_find",t("Back to the street"),v.id,"meet_door"])
 rows.append(["meal_view",t("Look around the table"),v.id])
 list(v,rows,"meet_table")
 if seat==1:
  line=Food.first_taste(v.id,v.entry,k.choice(v)) if status>=L.SERVED else t("I’ve spotted my favourite on the pantry shelf.")
  note=t("House blend")+"   ·   "+Food.mix(site,Food.favourite(v.id,site))
 elif seat==2:
  line=t(Food.STOVE[Food.occupation(v.entry)])
  note=where+"   ·   "+Food.meal(site)
 k.room.lens(v,"table",seat)
 say(v,k,seat,line,note)

static func shelf(v,k)->void:
 var rows:=[]
 var site:String=v.entry.habitat.biome
 if k.phase(v) in [L.INVITED,L.CHOSEN]:
  for i in 3:
   var label:=Food.mix(site,i)
   if i==k.choice(v):rows.append(["meal_find",label+"   ✓",v.id,"meet_stove"])
   else:rows.append(["meal_pick",label,v.id,i])
 else:rows.append(["meal_find",t("Common table"),v.id,"meet_table"])
 list(v,rows,"meet_shelf")
 k.room.lens(v,"shelf")

static func stove(v,k)->void:
 var rows:=[]
 var pot=k.room.pot
 var status:int=k.phase(v)
 var focus:=""
 if status==L.CHOSEN:
  for i in 3:
   var title:=t(Food.HINTS[i])+"   ·   "+str(Food.TEMP[i])+" °C"
   if pot.setting==i:title+="  ✓"
   rows.append(["meal_heat",title,v.id,i])
  if pot.brewed(v.id,k.choice(v)):
   rows.append(["meal_pour",t("Pour the tea"),v.id,k.choice(v)])
   focus="meal_pour"
  rows.append(["meal_find",t("Choose another blend"),v.id,"meet_shelf"])
 else:
  var point:String=k.next(v) if status!=L.SHARED else "meet_table"
  rows.append(["meal_find",k.label(point),v.id,point])
 list(v,rows,"meet_stove",focus)
 if status==L.CHOSEN and focus=="" and pot.setting>=0:v.cursor=pot.setting
 k.room.lens(v,"stove")

static func hint(v,k,row:Array)->String:
 var op:String=row[0]
 match op:
  "meal_pick":return t(Food.FLAVOURS[row[3]])+"  ·  "+Food.request(v.id,row[3])
  "meal_pour":return flavour(v,k)
  "meal_heat":return flavour(v,k)+"  ·  "+Food.request(v.id,k.choice(v))
  "meal_invite":return Food.meal(v.entry.habitat.biome)
  "meal_show","meal_paths":return t("Look for a glowing kettle")
  "meal_share","meal_toast":return flavour(v,k)
  "meal_find":return k.label(row[3])
  "meal_chat","meal_view":return t("Common table")
 return t("Neighbourhood kitchen")

static func choose(v,k,row:Array)->void:
 if row.size()<3 or row[2]!=v.id or v.ship.paused:return
 var op:String=row[0]
 if op=="meal_paths" and k.ready(v):
  list(v,row[3].duplicate(),v.contact);return
 if op=="meal_show" and k.ready(v):
  k.guide(v,k.PORCH);return
 if not k.inside():return
 if op=="meal_find" and k.room.SPOTS.has(row[3]):
  k.guide(v,row[3]);return
 if v.contact=="" or k.nearest(v)!=v.contact:return
 if op=="meal_chat" and v.contact=="meet_table":
  if row[3] in [0,1,2] and row[3]<=k.room._occupants:table(v,k,row[3])
  return
 if op in ["meal_view","meal_toast"] and v.contact=="meet_table":
  if op=="meal_toast" and k.phase(v)==L.SHARED:toast(v,k)
  else:view(v,k)
  return
 if op=="meal_return" and v.contact=="meet_table":table(v,k);return
 if op=="meal_heat" and v.contact=="meet_stove" and k.phase(v)==L.CHOSEN:
  if k.room.pot.light(v.id,k.choice(v),row[3]):
   k.room.sound("turn")
   stove(v,k)
  return
 if op not in ["meal_invite","meal_pick","meal_pour","meal_share"]:return
 if op=="meal_share" and not v.confirm:
  if v.contact!="meet_table" or k.phase(v)!=L.SERVED:return
  v.open_menu([["close",v.t("Back")],row],"meet_table",false)
  v.panel.reset();v.confirm=true
  k.room.lens(v,"table")
  return
 var blend:=int(row[3]) if row.size()>3 else -1
 var error:String=k.logbook(v).change(v.ship,v.id,op,blend)
 if not error.is_empty():
  v.notify(error);v.close_menu();return
 k.street.stage(k.logbook(v).stage(v.id))
 match op:
  "meal_invite":
   k.room.sound("bell")
   k.guide(v,"meet_shelf")
  "meal_pick":
   k.room.pot.reset();k.room.sound(Food.KEYS[blend])
   k.guide(v,"meet_stove")
  "meal_pour":
   k.room.sound("serve")
   k.guide(v,"meet_table")
  "meal_share":
   v.guide="meet_door"
   toast(v,k)

static func view(v,k)->void:
 list(v,[["meal_return",t("Common table"),v.id]],"meet_table")
 k.room.lens(v,"table")

static func toast(v,k)->void:
 view(v,k)
 k.room.cups=0.
 k.room.sound("toast")
 var wish:=t(Food.FLIGHT if k.room.resident else Food.CHEERS[v.entry.habitat.biome])
 say(v,k,1,wish,Food.meal(v.entry.habitat.biome)+"   ·   "+flavour(v,k))

static func basket(v,k,p,index:int,plate:=false)->Vector2:
 # The pantry board turns a quarter turn. Each basket and the dish in
 # front of it are on the same Z centreline. Project from the room so
 # both targets follow its actual camera, letterboxing and aspect.
 var point:=Vector3(3.302 if plate else 3.629,.961 if plate else 1.043,.8+.696*(index-1))
 var lens:Camera3D=v.shore.lens
 var pos:Vector3=k.room.to_global(point)
 if not lens.current or lens.is_position_behind(pos):return Vector2(-600.,-600.)
 return (lens.unproject_position(pos)-p.offset())/p.factor()

static func mark(pot,index:int)->Vector2:
 var amount:float=(Food.TEMP[index]-pot.COLD)/(Food.TEMP[-1]-pot.COLD)
 return Vector2(74.+567.*amount,623.)

static func button(v,k,p,value:Vector2)->int:
 if v.confirm or v.menu.size()<4 or value.x>=746. or v.contact not in ["meet_shelf","meet_stove"]:return -1
 if k.nearest(v)!=v.contact:return -1
 var closest:=-1
 var best:=1.
 for i in 3:
  var row:Array=v.menu[i]
  var score:=2.
  if v.contact=="meet_shelf" and row[0] in ["meal_pick","meal_find"]:
   var gap:=(value-basket(v,k,p,i))/Vector2(79.,62.)
   var tray:=(value-basket(v,k,p,i,true))/Vector2(67.,36.)
   score=minf(gap.length_squared(),tray.length_squared())
  elif v.contact=="meet_stove" and row[0]=="meal_heat":
   var gap:=(value-mark(k.room.pot,i))/Vector2(42.,31.)
   score=gap.length_squared()
  if score<best:best=score;closest=i
 return closest

static func paint(v,k,p)->void:
 if v.contact=="meet_shelf" and v.menu.size()>=4:
  # Keep the enamel tabs on the projected dishes, inside the touch ellipse.
  for i in 3:
   var at:=basket(v,k,p,i,true)+Vector2(0.,24.)
   if at.x<24. or at.x>722. or at.y<10. or at.y>710.:continue
   var focused:bool=i==v.cursor
   var half:=Vector2(23.,8.) if focused else Vector2(13.,5.)
   Paper.pill(p,Rect2(at-half,half*2.),Paper.HEAD if focused else Paper.CREAM,Paper.HONEY if focused else Paper.HEAD,2)
   if focused:p.draw_circle(at,3.5,Paper.CREAM,true,-1.,true)
  return
 if v.contact!="meet_stove" or k.phase(v)!=L.CHOSEN:return
 var pot=k.room.pot
 var line:String=Food.request(v.id,k.choice(v))
 var settled:bool=pot.at_rest()
 var adjust:bool=settled and not pot.right()
 var ink:=Paper.DARK if adjust else Paper.HEAD
 if settled:
  line=t("Ready to pour") if pot.right() else t("Try a cooler setting") if pot.degrees>Food.degrees(v.id,k.choice(v)) else t("Try a hotter setting")
 Paper.card(p,Rect2(24.,547.,700.,149.))
 Paper.pill(p,Rect2(46.,555.,42.,42.),Paper.PEACH if adjust else Paper.SOFT)
 Paper.Icons.draw(p,"tea",Vector2(67.,576.),26.,ink)
 Sheet.words(p,Rect2(101.,553.,449.,46.),line,23,ink)
 var badge:=Rect2(564.,555.,134.,42.)
 Paper.pill(p,badge,Paper.PEACH if adjust else Paper.HEAD)
 Sheet.words(p,badge,str(roundi(pot.degrees))+" °C",23,Paper.DARK if adjust else Paper.CREAM,900,HORIZONTAL_ALIGNMENT_CENTER)
 # Centred on the original touch ellipses. The gold fill is the recipe,
 # the dark rim the setting, and the outer ring follows menu focus.
 var target:=Food.degrees(v.id,k.choice(v))
 var rail:=Vector2.DOWN*42.
 for i in 3:
  var at:=mark(pot,i)
  var wanted:bool=Food.TEMP[i]==target
  var focused:bool=i==v.cursor and v.menu[i][0]=="meal_heat"
  var setting:bool=pot.setting==i
  var tab:=Rect2(at-Vector2(36.,18.),Vector2(72.,36.))
  p.draw_line(at,at+rail,Paper.HEAD if setting else Paper.RULE,3.,true)
  if focused:Paper.pill(p,tab.grow(5.),Paper.HONEY)
  Paper.pill(p,tab,Paper.SUN if wanted else Paper.SOFT if setting else Paper.PAPER,Paper.HEAD if setting else Paper.RULE,3 if setting else 1)
  Sheet.words(p,tab,str(Food.TEMP[i])+" °C",19,Paper.DARK,900,HORIZONTAL_ALIGNMENT_CENTER)
 var start:=Vector2(74.,623.)+rail
 var end:=mark(pot,2)+rail
 var hot:=start.lerp(end,pot.hot())
 p.draw_line(start,end,Paper.RULE,8.,true)
 p.draw_line(start,hot,ink,8.,true)
 p.draw_circle(hot,9.,ink,true,-1.,true)
 p.draw_circle(hot,4.,Paper.CREAM,true,-1.,true)
