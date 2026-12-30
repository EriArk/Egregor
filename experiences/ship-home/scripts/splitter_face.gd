# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
const L=preload("game_language.gd")
const H=preload("instrument_hardware.gd")
const Icons=preload("bridge_symbols.gd")
const Sources=preload("splitter_sources.gd")
const Art=preload("salvage_plate.gd")
const INK:=Color("10222b")
const PAPER:=Color("fff2d8")
const TEAL:=Color("78e6cd")
const MUTED:=Color("a3bfbf")
const GOLD:=Color("ffcf80")
var font:Font

static func t(key:String)->String:return L.t(L.t(Sources.t(key),"devices"),"passage")

func text(c,x:float,y:float,value:String,px:=20,tint:=PAPER,width:=500.,anchor:=0.):
 while px>13 and font.get_string_size(value,0,-1,px).x>width:px-=1
 var w:=minf(width,font.get_string_size(value,0,-1,px).x)
 c.draw_string(font,Vector2(roundf(x-w*anchor),roundf(y+(font.get_ascent(px)-font.get_descent(px))*.5)),value,HORIZONTAL_ALIGNMENT_LEFT,width,px,tint)

func key(c,r:Rect2,value:String,tint:=PAPER,lit:=false,icon:=""):
 H.plate(c,r,12,tint if lit else Color("456265"),tint.darkened(.5) if lit else INK)
 H.plate(c,r.grow(-2.),10,tint if lit else Color("1c3941"),tint.darkened(.16) if lit else Color("142d36"))
 var x:=0. if icon=="" else 13.
 var col:=INK if lit else tint
 if icon!="":Icons.draw(c,icon,Vector2(r.position.x+24,r.get_center().y),22,col)
 text(c,r.get_center().x+x,r.get_center().y,value,20,col,r.size.x-20.-2*x,.5)

func draw(c):
 font=L.font_for(L.current())
 c.draw_rect(Rect2(0,0,1280,720),INK)
 Icons.draw(c,"fuel",Vector2(67,54),38,TEAL)
 text(c,106,54,t("Fuel splitter"),34,PAPER,310.)
 H.lamp(c,Vector2(449,54),TEAL)
 text(c,474,54,t("Emergency power"),20,TEAL,296.)
 key(c,c.CLOSE,t("Cancel" if c.armed else "Back"),PAPER,false,"back")
 if c.guide:guide(c);return
 if not c.armed and c.delay<=0.:
  key(c,c.GUIDE,(c.ship.prompts.button_name(JOY_BUTTON_RIGHT_STICK) if c.ship.prompts.gamepad else "H")+"  "+t("How it works"),GOLD,false,"work")
 H.bezel(c,Rect2(43,107,628,526))
 H.bezel(c,Rect2(701,107,538,526))
 if c.armed:
  confirm(c);return
 if c.delay>0. and not c.last_batch.is_empty():
  transfer(c);return
 text(c,75,141,t("Supplies"),24,PAPER,175.)
 if c.entries.size()>5:
  key(c,c.UP,"↑",TEAL);key(c,c.DOWN,"↓",TEAL)
 if c.multiple:key(c,c.CLEAR,t("Reset"),GOLD,false,"refresh")
 elif not c.entries.is_empty():text(c,635,141,"%d / %d"%[c.selected+1,c.entries.size()],18,MUTED,166.,1.)
 for i in range(c.offset,mini(c.offset+5,c.entries.size())):
  var row:Dictionary=c.entries[i]
  line(c,c.tile(i),row,i==c.selected,c.basket.get(i,0),c.stock(row))
 if c.entries.is_empty():
  icon_ring(c,"bag",Vector2(355,248),TEAL)
  text(c,355,323,t("No local supplies"),25,PAPER,538.,.5)
  text(c,355,375,t("Bring food or a field harvest."),20,MUTED,539.,.5)
  if not c.ship.flight.avionics.world.devices.online():
   text(c,355,407,t("Fit the cargo board to use salvage."),19,GOLD,540.,.5)
  elif not c.nearest.is_empty():
   text(c,355,407,t("Nearest · %s")%c.ship.flight.avionics.CATALOG[c.nearest.id].name,19,TEAL,539.,.5)
  if not c.stores.splitter_trial_used:
   text(c,355,475,t("How it works · Try the free offcut"),19,GOLD,538.,.5)
 if not c.entries.is_empty():
  var item:Dictionary=c.entries[c.selected]
  text(c,753,149,t("Conversion"),24,PAPER,235.)
  if not c.art.visible:icon_ring(c,symbol(item),Vector2(808,208),GOLD)
  text(c,872,192,t(item.title),22,PAPER,326.)
  text(c,872,224,other_use(item),16,MUTED,326.)
  text(c,1190,149,t("%d left after use")%maxi(0,c.stock(item)-c.units),17,MUTED,205.,1.)
 else:
  text(c,759,154,t("Conversion"),24)
  text(c,759,217,t("No material loaded"),23,MUTED,428.)
 meter(c)
 key(c,c.SUB,"−",TEAL if c.units>0 else MUTED)
 key(c,c.ADD,"+",TEAL if not c.entries.is_empty() else MUTED)
 var tag:String=t("Add to load") if c.units<1 else t("In load · %d")%c.units
 key(c,c.MARK,c.ship.prompts.glyph("pick_item")+"   "+tag,TEAL if c.units>0 else MUTED)
 var need:int=c.route_need()
 var pad=c.ship.prompts
 key(c,c.JUMP,(pad.glyph("previous_item") if pad.gamepad else "[")+"  "+t("Jump · %d")%c.ship.flight.avionics.JUMP_COST,GOLD if c.reason_for=="jump" else PAPER)
 var path:=t("Route · %d")%need if need>0 else t("Route")
 key(c,c.ROUTE,(pad.glyph("next_item") if pad.gamepad else "]")+"  "+path,(GOLD if c.reason_for=="route" else PAPER) if need else MUTED)
 key(c,c.PORT,pad.glyph("field_swap")+"  "+t("Port"),GOLD if c.reason_for=="port" else PAPER)
 var reason:String=c.blocker()
 text(c,970,518,message(c,reason),18,GOLD,459.,.5)
 var title:=t("Transferred") if c.delay>0 else t("Review")
 if not c.basket.is_empty() and c.delay<=0:title+="   ·   "+str(c.basket.size())
 key(c,c.APPLY,title,MUTED if reason!="" else TEAL,true,"fuel")

func other_use(item:Dictionary)->String:
 if item.sku=="ice":return t("Also used in the loop radiator")
 if item.sku=="hull_scrap":return t("Two scraps make drive spares")
 if item.kind=="pantry":return t("Also used for cooking")
 if item.kind=="meal":return t("Can be eaten")
 if item.kind=="fish":return t("Can live in the aquarium")
 if item.kind=="ore" or item.kind=="herb":return t("Sample for the refinery")
 if item.kind=="bloom":return t("Restores your suit on Crown Isle")
 if item.sku=="spares":return t("Also repairs the fighter")
 return t("Also used at the shipyard")

func message(c,reason:String)->String:
 if c.note!="":return t(c.note)
 if c.goal>0 and c.goal>c.ship.flight.avionics.TANK:return t("Beyond tank range · Repair or stop")
 if c.reason_for=="port" and not c.nearest.is_empty():
  var ship=c.ship
  if not ship.flight.avionics.world.devices.online("fuel-loop"):return t("Fit the fuel system board before refuelling")
  var wallet=ship.computer.wallet
  if wallet.pending():return wallet.account_text("Payment pending")
  if ship.store.writable and wallet.needs_shift():return t("No credits · Dock shift at Repair & refuel")
 if reason!="":return t(reason)
 if c.goal>0:
  var shortage:float=maxf(0.,c.goal-c.quote.after)
  if shortage>.001:return t("Still short by %.1f fuel")%shortage
  if c.reason_for=="jump":
   var more:float=c.route_need()-c.quote.after
   if more>0:return t("Jump ready · Route needs %.1f more")%more
   return t("Jump only · Check the approach")
  if c.reason_for=="port" and not c.nearest.is_empty():
   return t("Nearest · %s")%c.ship.flight.avionics.CATALOG[c.nearest.id].name
  return t("Route includes reserve")
 if not c.ship.flight.avionics.world.devices.online():return t("Fit the cargo board to use salvage.")
 if not c.nearest.is_empty() and c.nearest.get("local",false) and c.ship.flight.avionics.fuel<1.:
  return t("Thrusters to %s · No fuel")%c.ship.flight.avionics.CATALOG[c.nearest.id].name
 return t("Adjust each stack · Review before use")

func meter(c):
 var a=c.ship.flight.avionics
 var before:float=c.quote.get("fuel",a.fuel)
 var after:float=c.quote.get("after",a.fuel)
 text(c,767,279,t("Tank   %.1f   →   %.1f / %d")%[before,after,a.TANK],24,TEAL,414.)
 H.meter(c,Rect2(767,303,410,22),after/a.TANK,24,GOLD)
 var fill:float=before/a.TANK*24.
 for i in ceili(fill):
  var pitch:=410./24.
  c.draw_rect(Rect2(767+i*pitch,303,(pitch-2)*minf(fill-i,1.),22),TEAL)
 if c.goal>0 and c.goal<=a.TANK:
  var x:float=767.+410.*c.goal/a.TANK
  c.draw_line(Vector2(x,298),Vector2(x,330),PAPER,2.,true)
 var waste:float=before+c.quote.get("raw",0.)-after
 var line_:String=t("%.1f excess will be lost")%waste if waste>.01 else t("Gain   +%.1f fuel")%(after-before)
 text(c,768,353,line_,19,GOLD,405.)

func line(c,r:Rect2,row:Dictionary,focus:bool,n:int,count:int,review:=false):
 var y:=r.get_center().y
 var hue:=TEAL if focus or review else MUTED
 H.plate(c,r,12,TEAL if focus else Color("496367"),Color("22414c") if focus else INK)
 H.plate(c,r.grow(-2),10,Color("255055") if focus else Color("19313a"),Color("162933"))
 Icons.draw(c,symbol(row),Vector2(105,y),27,hue)
 text(c,137,y-12,t(row.title),21,PAPER,267.)
 text(c,137,y+14,Sources.specimen(c.ship,row),16,hue,273.)
 if n>0:
  H.plate(c,Rect2(408,y-18,111,36),12,Color("1e6059"),Color("1a423d"))
  text(c,463,y,("−%d / %d" if review else "%d / %d")%[n,count],18,TEAL,103.,.5)
 else:text(c,463,y,"× %d"%count,18,MUTED,106.,.5)
 text(c,581,y-10,"+%d"%(row.rate*n if n>0 else row.rate),21,GOLD,75.,.5)
 text(c,581,y+14,t("Total" if n>0 else "Each"),14,MUTED,96.,.5)

func symbol(row:Dictionary)->String:
 match row.kind:
  "fish":return "fish"
  "ore":return "ore"
  "herb","bloom":return "life"
  "meal","pantry":return "tea"
  "trial":return "modules"
 return "cargo" if row.hold else "bag"

func icon_ring(c,symbol_:String,centre:Vector2,tone:Color):
 c.draw_circle(centre,36.,INK,true,-1.,true)
 c.draw_arc(centre,35.,0.,TAU,48,tone.darkened(.3),2.,true)
 Icons.draw(c,symbol_,centre,37,tone)

func confirm(c):
 var lines:Array=c.quote.lines
 text(c,75,141,t("These items will be consumed"),24,PAPER,472.)
 if lines.size()>5:text(c,626,141,"%d / %d"%[c.review_page+1,ceili(lines.size()*.2)],18,MUTED,83.,1.)
 for i in range(5*c.review_page,mini(c.review_page*5+5,lines.size())):
  var r:=Rect2(70,171+(i%5)*87,573,78)
  line(c,r,lines[i].row,false,lines[i].quantity,lines[i].stock,true)
 icon_ring(c,"fuel",Vector2(796,187),GOLD)
 text(c,857,175,t("Check the load"),25,PAPER,340.)
 text(c,857,208,t("This cannot be undone"),18,MUTED,335.)
 meter(c)
 var need:int=c.route_need()
 var available:float=c.quote.after
 if need>0:
  var more:float=need-available
  text(c,970,407,t("Route · %d")%need,21,PAPER,435.,.5)
  text(c,970,440,t("Still short by %.1f fuel")%more if more>0 else t("Route includes reserve"),19,GOLD if more>0 else TEAL,435.,.5)
 elif c.reason_for=="jump":text(c,970,427,t("Jump only · Check the approach"),19,GOLD,448.,.5)
 if c.note!="":text(c,970,498,t(c.note),18,GOLD,451.,.5)
 var more_pages:bool=c.review_page*5+5<lines.size()
 key(c,c.APPLY,t("Next page") if more_pages else t("Confirm conversion"),GOLD,true,"next" if more_pages else "fuel")
func guide(c):
 var ship=c.ship
 var a=ship.flight.avionics
 var spare:float=a.TANK-a.fuel
 H.bezel(c,Rect2(117,113,1046,515))
 text(c,640,164,t("Fuel from supplies"),29,PAPER,887.,.5)
 for i in 2:
  var x:=404.+i*470.
  var tone:=Color("98e0fe") if i else GOLD
  var gain:=Sources.output("salvage","ice" if i else "hull_scrap")
  H.plate(c,Rect2(x-222.,205,444,191),18,tone.darkened(.58),INK)
  H.plate(c,Rect2(x-220.,207,440,187),16,Color("213b47"),Color("10252f"))
  text(c,x,238,t("Volatile ice" if i else "Hull scrap"),23,tone,372.,.5)
  var p:=Vector2(x-136.,301.)
  c.draw_circle(p,46.,INK,true,-1.,true)
  c.draw_arc(p,45.,0.,TAU,64,Color(tone,.5),1.3,true)
  if i:
   var left:=p+Vector2(-23,-6)
   var top:=p+Vector2(8,-31)
   var right:=p+Vector2(23,3)
   var low:=p+Vector2(-5,30)
   c.draw_colored_polygon(PackedVector2Array([left,top,right]),tone)
   c.draw_colored_polygon(PackedVector2Array([left,right,low]),tone.darkened(.42))
   c.draw_colored_polygon(PackedVector2Array([top,p+Vector2(-6,-3),low,right]),Color("52adc8"))
   c.draw_polyline(PackedVector2Array([low,left,top,right,low]),Color("cbefff"),2.,true)
   c.draw_line(p+Vector2(-6,-3),top,PAPER,2.,true)
  else:
   for side in [-1.,1.]:
    var base:=p+Vector2(3*side,7*side)
    var sheet:=PackedVector2Array()
    for u in [Vector2(-25,-12),Vector2(24,-13),Vector2(25,8),Vector2(18,13),Vector2(8,10),Vector2(-24,13)]:sheet.append(base+u.rotated(-.38*side))
    c.draw_colored_polygon(sheet,tone.darkened(.28 if side<0 else .08))
    c.draw_polyline(sheet,tone.lightened(.36),2.,true)
    for j in [-1,1]:c.draw_circle(base+Vector2(j*16,0).rotated(-.38*side),2.6,INK)
  for j in 8:
   H.plate(c,Rect2(x-58.+j*20,288,14,27),3,tone if j<gain else Color("315060"),tone.darkened(.35) if j<gain else INK)
  text(c,x+147.,300,"+%d"%gain,32,tone,87.,.5)
  text(c,x,365,t("Also used in the loop radiator" if i else "Two scraps make drive spares"),18,MUTED,406.,.5)
 var target:int=c.route_need()
 var hint:=t("Jump · %d")%a.JUMP_COST+"    ·    "+(t("Route · %d")%target if target>0 else t("No route"))
 text(c,640,436,hint,21,PAPER,842.,.5)
 if ship.store.splitter_trial_used:text(c,640,518,t("Training offcut already used"),20,MUTED,780.,.5)
 elif spare<=0.:text(c,640,518,t("Tank full"),20,MUTED,767.,.5)
 else:key(c,c.GUIDE_ITEM,t("Try offcut · +%.1f")%minf(spare,Sources.output("trial","hull_scrap")),TEAL,true,"fuel")
 text(c,640,588,t("Preview with no cost · The offcut is single-use"),17,MUTED,836.,.5)

func transfer(c):
 text(c,75,141,t("Transferred"),24,TEAL,438.)
 for i in mini(5,c.last_batch.size()):
  var entry:Dictionary=c.last_batch[i]
  line(c,Rect2(70,171+i*87,573,78),entry.row,false,entry.quantity,entry.stock,true)
 var tank:float=c.ship.flight.avionics.fuel
 var progress:=clampf(1.-float(c.delay)/1.45,0.,1.)
 var screen:=Rect2(754,178,432,243)
 text(c,970,147,t("Conversion"),22,TEAL,412.,.5)
 H.plate(c,screen.grow(6),8,Color("4c666d"),INK)
 if c.view!=null:c.draw_texture_rect(c.view,screen,false)
 else:icon_ring(c,"fuel",screen.get_center(),TEAL)
 text(c,970,461,t("Tank   %.1f   →   %.1f / %d")%[c.fuel_before,tank,c.ship.flight.avionics.TANK],24,TEAL,420.,.5)
 H.meter(c,Rect2(756,493,428,22),lerpf(c.fuel_before,tank,smoothstep(.3,.91,progress))/float(c.ship.flight.avionics.TANK),24,TEAL)
 text(c,970,564,c.note,23,GOLD,432.,.5)
