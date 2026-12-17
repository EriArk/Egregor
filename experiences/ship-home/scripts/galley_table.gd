# SPDX-License-Identifier: GPL-3.0-or-later
## All hit boxes are in the same logical coordinates as Galley's pointer.
extends RefCounted
const D=preload("terminal_style.gd")
const PLATES=preload("res://assets/mise/plates.png")
const WELL=Color("0a1924")
const INK=D.INK
const FOAM=D.AQUA
const LIGHT=D.MUTED
const SUN=D.GOLD
const MODE=Rect2(713,16,222,40)
const TRAY=Rect2(22,378,916,76)
const PREV=Rect2(25,181,38,75)
const NEXT=Rect2(512,181,38,75)
const TOOLS={"chop":"tool/knife","season":"spice/salt","boil":"pot","fry":"pan","crack":"egg","plate":"plate"}
const FOOD={"egg":"egg","garlic":"cut/garlic","onion":"cut/onion","steak":"cut/steak","game":"cut/steak","tomato":"cut/tomato","scallion":"cut/scallion","cucumber":"cut/cucumber","lettuce":"garnish/lettuce","greens":"garnish/lettuce","milk":"pour/milk","rice":"garnish/rice_mound","soy":"pour/soy","noodles":"garnish/noodles","tofu":"garnish/tofu_cubes","dashi":"pour/dashi","stock":"pour/stock","salt":"spice/salt","pepper":"spice/pepper","broth":"pour/broth"}
var g

func recipes()->Array:
 var result:=[]
 for k in g.BOOK.data.recipes.size()+g.local_dishes.size():
  if g.rations and not has_portion(k):continue
  result.append(k)
 return result

func has_portion(k:int)->bool:
 if k>=g.BOOK.data.recipes.size():return g.life.meals.get(g.Life.MENU[k-g.BOOK.data.recipes.size()][0],0)>0
 return g.workshop.inventory.get("galley",{}).get("portions",{}).has(g.BOOK.data.recipes[k].id)

func cell(i:int,count:int)->Rect2:
 var pitch:=minf(108.,TRAY.size.x/count)
 return Rect2(480+(i-count*.5)*pitch+2,TRAY.position.y,pitch-4,TRAY.size.y)

func pick(at:Vector2)->int:
 var choices:=recipes()
 for i in choices.size():
  if cell(i,choices.size()).has_point(at):return choices[i]
 return -1

func icon(key:String,p:Vector2,px:float,tone:Color):
 D.Icons.draw(g,key,p,px,tone)

func tool(step:Dictionary,p:Vector2,z:float):
 var kind:String=step.type
 var key:String=TOOLS.get(kind,"")
 if kind=="stir":key="tool/"+step.tool
 if kind=="pour":key="pour/"+step.liquid
 if kind=="season":key="spice/"+step.spice
 graphic(key,p,z)

func graphic(key:String,p:Vector2,z:float):
 match key:
  "egg":g.sprite(1,p,z*1.35)
  "plate":g.sprite(14,p,z)
  "pan":g.sprite(6,p,z)
  "tool/knife":g.sprite(8,p,z)
  "fillet":g.draw_fillet(p,z*1.62,0.)
  "miso","flour":g.sprite(0,p,z)
  _:
   if key in g.BOOK.data.tiles:g.tile(key,p,z)
   else:icon("tea",p,23.,SUN)

func header():
 var menu:bool=g.step==g.Step.MENU
 icon("bag" if g.rations else "tea",Vector2(42,36),32,FOAM)
 g.text(Vector2(69,45),"Field rations" if g.rations else "Ship galley",221,26,INK)
 if menu:
  if not g.field_only:
   g.box(MODE,D.SURFACE,D.LINE,14)
   icon("list" if g.rations else "bag",Vector2(737,36),23,FOAM)
   g.text(Vector2(758,42),"Cookbook" if g.rations else "Rations",93,17,INK)
   if g.ship.prompts.gamepad:g.hint_line(Vector2(887,42),g.hint("pick_item"),17)
   else:g.text(Vector2(844,41),"RMB / R",77,15,SUN,HORIZONTAL_ALIGNMENT_RIGHT)
  if not g.rations or not g.portion.is_empty():
   g.center(Vector2(477,42),"Ship stores" if g.local else "Pantry",220,18,SUN)
 else:
  g.text(Vector2(315,43),g.recipe.name,362,21,INK)
  var tag:="Practice" if g.practice else ("Ship stores" if g.local else "Pantry")
  g.text(Vector2(695,42),tag,232,17,SUN,HORIZONTAL_ALIGNMENT_RIGHT)
 g.draw_line(Vector2(24,66),Vector2(936,66),D.LINE,1.4)

func plate(index:int,point:Vector2,width:float):
 var rect:=Vector2(width,width*.625)
 g.draw_texture_rect_region(PLATES,Rect2(point-rect*.5,rect),Rect2((index%4)*512,(index/4)*320,512,320))

func courses():
 var options:=recipes()
 if options.is_empty():
  icon("bag",Vector2(480,180),86,LIGHT)
  g.center(Vector2(480,278),"No meals packed yet",772,30,INK)
  g.center(Vector2(480,318),"Cook a dish in the galley and pack it before you head out.",830,18,LIGHT)
  return
 var current:int=options.find(g.selected)
 g.box(Rect2(23,80,531,254),WELL,D.LINE,21)
 g.dots(Rect2(78,137,422,155),FOAM,18)
 var name:String=g.recipe.name
 g.center(Vector2(289,118),name,417,28,INK)
 var p:=Vector2(289,217)
 for j in 3:g.tech.oval(p+Vector2(0,20+j*5),Vector2(189-j*8,81-j*5),Color("173540") if j==0 else Color("12303a"))
 plate(g.selected,p,311)
 if options.size()>1:
  for b:Rect2 in [PREV,NEXT]:
   g.box(b,D.SURFACE,D.LINE,13)
   icon("back" if b==PREV else "next",b.get_center(),23,FOAM)
 if g.rations:vitals()
 else:provisions()
 g.text(Vector2(26,363),"Packed meals" if g.rations else "Cookbook",173,18,INK)
 g.text(Vector2(190,363),"%02d / %02d"%[current+1,options.size()],100,16,SUN)
 var extra:String=g.workshop.notice
 if extra.is_empty():extra="←  →   Browse" if g.ship.prompts.gamepad else "A   D    /    Wheel    ·    Browse"
 g.text(Vector2(289,363),extra,645,16,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in options.size():
  var k:int=options[i]
  var r:=cell(i,options.size())
  var active:bool=k==g.selected
  var idx:int=k-g.BOOK.data.recipes.size()
  g.box(r,D.SELECTED if active else D.SURFACE,SUN if active else D.LINE,13,2 if active else 1)
  plate(k,r.get_center(),65)
  if idx>=0:g.draw_circle(r.position+Vector2(11,11),3.5,FOAM)
  if active:g.draw_line(r.position+Vector2(16,70),r.end-Vector2(16,6),SUN,3,true)
  if has_portion(k) and not g.rations:icon("bag",r.end-Vector2(13,63),14,SUN)

func effects()->Dictionary:
 return g.special[3] if g.local else g.portion.get("effects",g.workshop.inventory.get("galley",{}).get("effects",{}).get(g.recipe.id,{}))

func pool_name(key:String)->String:
 return "HP" if key=="health" else key.capitalize()

func provisions():
 g.text(Vector2(575,102),"Ingredients",202,20,INK)
 g.text(Vector2(790,102),"Held / Need",142,15,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
 var need:Dictionary=g.ingredients()
 if g.local:need={g.special[0]:1}
 var j:=0
 for sku in need:
  var n:int=g.life.pantry.get(sku,0) if g.local else g.workshop.units("ingredient",sku)
  var ink:=FOAM if n>=need[sku] else SUN
  var y:=113+j*44
  g.box(Rect2(572,y,363,40),D.SURFACE,D.LINE,11)
  graphic(FOOD.get(sku,sku),Vector2(611,y+20),.17)
  var word:String={"fillet":"Reserved fillet","milk":"Milk","game":"Game meat","greens":"Fresh greens"}.get(sku,str(sku).capitalize())
  g.text(Vector2(653,y+26),word,174,17,INK)
  g.text(Vector2(821,y+26),"%d / %d"%[n,need[sku]],95,18,ink,HORIZONTAL_ALIGNMENT_RIGHT)
  j+=1
 if need.is_empty():
  g.text(Vector2(576,161),"Practice with the ship’s supplies.",355,18,LIGHT)
  g.text(Vector2(576,191),"Practice dishes cannot be packed.",355,17,LIGHT)
 elif g.local:g.text(Vector2(577,182),g.special[4],351,17,LIGHT)
 if j<=2:
  g.text(Vector2(577,234),"Preparation",320,16,LIGHT)
  for i in g.recipe.steps.size():tool(g.recipe.steps[i],Vector2(594+i*51,261),.135)
 var words:=PackedStringArray()
 var benefit:=effects()
 for key in benefit:words.append("+%d %s"%[benefit[key],pool_name(key)])
 var status:="   ·   ".join(words)
 if status.is_empty():status="Offline practice" if not g.connected() else "Practice"
 g.box(Rect2(572,296,363,38),Color("163b3d"),Color("316163"),11)
 icon("charge",Vector2(595,315),20,FOAM)
 g.text(Vector2(616,322),status,302,17,FOAM)

func vitals():
 var n:int=g.life.meals.get(g.special[0],0) if g.local else g.workshop.units("food",g.recipe.id)
 g.text(Vector2(577,105),"Portions   × %d"%n,348,22,INK)
 var y:=122
 var suit=g.ship.walker.vitals
 for k in effects():
  var before:float=suit.get(k)
  var limit:float=suit.get("max_"+k)
  var after:=minf(limit,before+effects()[k])
  g.box(Rect2(572,y,363,66),D.SURFACE,D.LINE)
  g.text(Vector2(588,y+26),pool_name(k),130,18,INK)
  g.text(Vector2(728,y+26),"%d → %d / %d"%[before,after,limit],188,17,FOAM,HORIZONTAL_ALIGNMENT_RIGHT)
  g.box(Rect2(588,y+40,330,10),WELL,WELL,4)
  for amount in [after,before]:
   if amount>0:
    var c:=FOAM if amount>before else Color("6595ba")
    g.box(Rect2(588,y+40,maxf(6,330*amount/limit),10),c,c,4)
  y+=73
 g.text(Vector2(577,319),"One portion per use",340,17,LIGHT)

func steps():
 var end:bool=g.step==g.Step.RESULT
 g.text(Vector2(634,105),"Technique" if end else "Preparation",212,21,INK)
 var report:="%d / 100"%roundi(g.average(g.score)*100) if end else "%d / %d"%[g.index+1,g.recipe.steps.size()]
 g.text(Vector2(805,106),report,119,18,SUN,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in g.recipe.steps.size():
  var y:int=119+i*41
  var current:bool=i==g.index and not end
  var completed:bool=i<g.score.size()
  var stage:Dictionary=g.recipe.steps[i]
  var ink:=SUN if current else (FOAM if completed else LIGHT)
  g.box(Rect2(624,y,309,38),D.SELECTED if current else D.SURFACE,ink if current else D.LINE,10)
  tool(stage,Vector2(652,y+19),.138)
  g.text(Vector2(685,y+25),stage.label,184 if completed else 237,16,INK if current else LIGHT)
  if completed:g.text(Vector2(865,y+25),"%d%%"%roundi(g.score[i]*100),56,15,ink,HORIZONTAL_ALIGNMENT_RIGHT)
 var note:String=g.workshop.notice if end else ""
 if g.served:
  note="Field ration packed" if g.local else "Added to inventory"
  if g.field_fee:note+="   ·   +%d cr"%g.field_fee
 elif end and g.practice:note="Practice complete"
 if note!="":g.text(Vector2(627,146+41*g.recipe.steps.size()),note,303,16,SUN)

func footer():
 var hint:String=g.instruction()
 var px:=19
 while px>14 and ThemeDB.fallback_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>715:px-=1
 g.box(Rect2(23,469,760,51),D.SELECTED,FOAM,15)
 g.hint_line(Vector2(40,501),hint,px)
 g.box(Rect2(794,469,141,51),D.SURFACE,D.LINE,15)
 g.hint_line(Vector2(811,501),g.hint("cancel_ship")+"   Back",17)
