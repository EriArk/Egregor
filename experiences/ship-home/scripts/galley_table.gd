# SPDX-License-Identifier: GPL-3.0-or-later
## All hit boxes are in the same logical coordinates as Galley's pointer.
extends RefCounted
const D=preload("res://scripts/world_paper.gd")
const UI=preload("activity_paper.gd")
const PLATES=preload("res://assets/mise/plates.png")
const INK=D.INK
const FOAM=D.AQUA
const LIGHT=D.MUTED
const SUN=D.GOLD
const MODES:=Rect2(596,13,339,D.TAB_HEIGHT)
const DISH:=Rect2(64,81,447,251)
const TRAY=Rect2(22,378,916,76)
const PREV=Rect2(25,181,38,75)
const NEXT=Rect2(512,181,38,75)
const PRIMARY:=Rect2(23,469,760,51)
const BACK:=Rect2(794,469,141,51)
const KEEP:=Rect2(250,263,241,58)
const LEAVE:=Rect2(497,263,220,58)
const WORKTOP:=Rect2(0,66,611,395)
enum Hit { NONE=-1, PRIMARY, BACK, DISH, PREV, NEXT, COOKBOOK, RATIONS, KEEP, LEAVE, WORK, MEAL }
const TOOLS={"chop":"tool/knife","season":"spice/salt","boil":"pot","fry":"pan","crack":"egg","plate":"plate"}
const FOOD={"egg":"egg","garlic":"cut/garlic","onion":"cut/onion","steak":"cut/steak","game":"cut/steak","tomato":"cut/tomato","scallion":"cut/scallion","cucumber":"cut/cucumber","lettuce":"garnish/lettuce","greens":"garnish/lettuce","milk":"pour/milk","rice":"garnish/rice_mound","soy":"pour/soy","noodles":"garnish/noodles","tofu":"garnish/tofu_cubes","dashi":"pour/dashi","stock":"pour/stock","salt":"spice/salt","pepper":"spice/pepper","broth":"pour/broth"}
var g
var hover:=Vector2(-1,-1)

func button(r:Rect2,chosen:=false,danger:=false):
 var hot:bool=(not g.leaving or r==KEEP or r==LEAVE) and r.has_point(hover)
 D.row(g,r,chosen or hot,false,danger,15)

func recipes()->Array:
 var result:=[]
 for k in g.BOOK.data.recipes.size()+(g.Life.MEALS.size() if g.rations else g.local_dishes.size()):
  if g.rations and not has_portion(k):continue
  result.append(k)
 return result

func has_portion(k:int)->bool:
 if k>=g.BOOK.data.recipes.size():return g.life.meals.get(g.Life.MEALS[k-g.BOOK.data.recipes.size()][0],0)>0
 return g.workshop.inventory.get("galley",{}).get("portions",{}).has(g.BOOK.data.recipes[k].id)

func cell(i:int,count:int)->Rect2:
 var pitch:=minf(108.,TRAY.size.x/count)
 return Rect2(480+(i-count*.5)*pitch+2,TRAY.position.y,pitch-4,TRAY.size.y)

func pick(at:Vector2)->int:
 var choices:=recipes()
 for i in choices.size():
  if cell(i,choices.size()).has_point(at):return choices[i]
 return -1

static func tab(i:int)->Rect2:
 return D.tab_area(MODES.position,MODES.size.x,2,i)

func target(at:Vector2)->int:
 if g.leaving:
  if KEEP.has_point(at):return Hit.KEEP
  if LEAVE.has_point(at):return Hit.LEAVE
  return Hit.NONE
 if BACK.has_point(at):return Hit.BACK
 if PRIMARY.has_point(at):return Hit.PRIMARY
 if g.step==g.Step.RESULT:return Hit.NONE
 if g.step!=g.Step.MENU:return Hit.WORK if WORKTOP.has_point(at) else Hit.NONE
 if not g.field_only:
  if tab(0).has_point(at):return Hit.COOKBOOK
  if tab(1).has_point(at):return Hit.RATIONS
 if TRAY.has_point(at):
  var k:=pick(at)
  return Hit.MEAL+k if k>=0 else Hit.NONE
 if DISH.has_point(at):return Hit.DISH if not g.rations or not g.portion.is_empty() else Hit.NONE
 if PREV.has_point(at) or NEXT.has_point(at):
  if recipes().size()>1:return Hit.PREV if PREV.has_point(at) else Hit.NEXT
 return Hit.NONE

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
 D.pill(g,Rect2(26,17,40,40),D.SUN)
 icon("bag" if g.rations else "tea",Vector2(46,37),27,INK)
 g.text(Vector2(76,45),"Field rations" if g.rations else "Ship galley",221,26,INK)
 if menu:
  if not g.field_only:
   if not g.ship.prompts.touch:
    if g.ship.prompts.gamepad:g.hint_line(Vector2(556,42),g.hint("pick_item"),17)
    else:g.text(Vector2(519,42),g.hint("pick_item"),62,16,FOAM,HORIZONTAL_ALIGNMENT_RIGHT)
   for i in 2:
    var r:=tab(i)
    var ink:=D.tab_pill(g,r,g.rations==(i==1),r.has_point(hover))
    icon("list" if i==0 else "bag",r.position+Vector2(25,23),22,ink)
    g.text(r.position+Vector2(44,29),"Cookbook" if i==0 else "Rations",r.size.x-56,18,ink)
  if not g.rations or not g.portion.is_empty():
   D.pill(g,Rect2(306,17,207,39),D.SOFT)
   g.center(Vector2(409,43),"Ship stores" if g.local else "Pantry",191,18,FOAM)
 else:
  g.text(Vector2(315,43),g.recipe.name,362,21,INK)
  var tag:="Practice" if g.practice else ("Ship stores" if g.local else "Pantry")
  g.text(Vector2(695,42),tag,232,17,SUN,HORIZONTAL_ALIGNMENT_RIGHT)
 if menu:g.draw_dashed_line(Vector2(24,66),Vector2(936,66),D.LINE,2.,6.)

func plate(index:int,point:Vector2,width:float):
 var rect:=Vector2(width,width*.625)
 if g.takeaway(index):
  g.draw_texture_rect(preload("bakehouse/bread_art.gd").plate(),Rect2(point-rect*.5,rect),false);return
 draw_plate(g,index,point,width)

static func draw_plate(canvas:Control,index:int,point:Vector2,width:float):
 var rect:=Vector2(width,width*.625)
 canvas.draw_texture_rect_region(PLATES,Rect2(point-rect*.5,rect),Rect2((index%4)*512,(index/4)*320,512,320))

func courses():
 var options:=recipes()
 if options.is_empty():
  icon("bag",Vector2(480,180),86,LIGHT)
  g.center(Vector2(480,278),"No meals packed yet",772,30,INK)
  g.center(Vector2(480,318),"Cook a dish in the galley and pack it before you head out.",830,18,LIGHT)
  return
 var current:int=options.find(g.selected)
 D.card(g,DISH,D.FERN,23,false)
 if DISH.has_point(hover):g.draw_style_box(D.frame(Color.TRANSPARENT,D.HONEY,0,0,23,3),DISH)
 g.dots(Rect2(78,137,422,155),FOAM,18)
 var name:String=g.recipe.name
 g.center(Vector2(289,118),name,417,28,INK)
 var p:=Vector2(289,217)
 g.tech.oval(p+Vector2(0,26),Vector2(174,80),Color(D.HEAD,.09))
 plate(g.selected,p,311)
 if options.size()>1:
  for b:Rect2 in [PREV,NEXT]:
   button(b)
   icon("back" if b==PREV else "next",b.get_center(),23,FOAM)
 if g.rations:vitals()
 else:provisions()
 g.text(Vector2(26,363),"Packed meals" if g.rations else "Cookbook",161,18,INK)
 g.text(Vector2(190,363),"%02d / %02d"%[current+1,options.size()],100,16,SUN)
 var extra:String=g.workshop.notice
 if extra.is_empty() and not g.ship.prompts.touch:extra=UI.t(g.hint("activity_select"))+"    "+UI.t("Browse meals" if g.rations else "Browse recipes")
 g.text(Vector2(289,363),extra,645,16,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
 for i in options.size():
  var k:int=options[i]
  var r:=cell(i,options.size())
  var active:bool=k==g.selected
  var idx:int=k-g.BOOK.data.recipes.size()
  button(r,active)
  plate(k,r.get_center(),minf(77.,r.size.x-4))
  if idx>=0:g.draw_circle(r.position+Vector2(11,11),3.5,FOAM)
  if active:g.draw_line(r.position+Vector2(16,70),r.end-Vector2(16,6),D.SEA,3,true)
  if has_portion(k) and not g.rations:icon("bag",r.end-Vector2(13,63),14,SUN)

func effects()->Dictionary:
 return g.special[3] if g.local else g.portion.get("effects",g.workshop.inventory.get("galley",{}).get("effects",{}).get(g.recipe.id,{}))

func pool_name(key:String)->String:
 return UI.t(key.capitalize(),"notebook")

func provisions():
 g.text(Vector2(575,102),"Ingredients",202,20,INK)
 g.text(Vector2(790,102),"Held / Need",142,15,LIGHT,HORIZONTAL_ALIGNMENT_RIGHT)
 var need:Dictionary=g.ingredients()
 if g.local:need={g.special[0]:1}
 var j:=0
 var pitch:=mini(44,178/maxi(1,need.size()))
 for sku in need:
  var n:int=g.life.pantry.get(sku,0) if g.local else g.workshop.units("ingredient",sku)
  var ink:=FOAM if n>=need[sku] else D.ROSE
  var y:=113+j*pitch
  var mid:=y+(pitch-4)*.5
  g.box(Rect2(572,y,363,pitch-4),D.PAPER if n>=need[sku] else D.PEACH,D.LINE,12)
  graphic(FOOD.get(sku,sku),Vector2(611,mid),minf(.16,pitch*.004))
  var word:String={"fillet":"Reserved fillet","milk":"Milk","game":"Game meat","greens":"Fresh greens"}.get(sku,str(sku).capitalize())
  g.text(Vector2(648,mid+6),word,172,17,INK)
  g.text(Vector2(821,mid+6),"%d / %d"%[n,need[sku]],95,18,ink,HORIZONTAL_ALIGNMENT_RIGHT)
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
 D.pill(g,Rect2(572,296,363,38),D.SELECTED)
 icon("charge",Vector2(595,315),20,FOAM)
 g.text(Vector2(616,322),status,302,17,FOAM)

func vitals():
 var n:int=g.life.meals.get(g.special[0],0) if g.local else g.workshop.units("food",g.recipe.id)
 g.text(Vector2(577,105),UI.t("Portions   × %d")%n,348,22,INK)
 var y:=117
 var pitch:=mini(73,177/maxi(1,effects().size()))
 var suit=g.ship.walker.vitals
 for k in effects():
  var before:float=suit.get(k)
  var limit:float=suit.get("max_"+k)
  var after:=minf(limit,before+effects()[k])
  g.box(Rect2(572,y,363,pitch-4),D.FERN,D.LINE)
  g.text(Vector2(588,y+21),pool_name(k),130,18,INK)
  g.text(Vector2(728,y+21),"%d → %d / %d"%[before,after,limit],188,17,FOAM,HORIZONTAL_ALIGNMENT_RIGHT)
  g.box(Rect2(588,y+pitch-18,330,8),D.LINE,D.LINE,4)
  for amount in [after,before]:
   if amount>0:
    var c:=FOAM if amount>before else Color("6595ba")
    g.box(Rect2(588,y+pitch-18,maxf(6,330*amount/limit),8),c,c,4)
  y+=pitch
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
  D.row(g,Rect2(624,y,309,38),current,false,false,12)
  tool(stage,Vector2(652,y+19),.138)
  D.print_at(g,Vector2(674,y+25),UI.t(stage.label),191 if completed else 246,17,INK if current else LIGHT)
  if completed:g.text(Vector2(865,y+25),"%d%%"%roundi(g.score[i]*100),56,15,ink,HORIZONTAL_ALIGNMENT_RIGHT)
 var note:String=g.workshop.notice if end else ""
 if g.served:
  note=UI.t("Field ration packed" if g.local else "Added to inventory")
  if g.field_fee:note+="   ·   +"+UI.t("%d cr","passage")%g.field_fee
 elif end and g.practice:note="Practice complete"
 if note!="":g.text(Vector2(627,146+41*g.recipe.steps.size()),note,303,16,SUN)

func shortcut(key:String)->String:
 return "" if g.ship.prompts.touch else g.hint(key)+"   "

func footer():
 button(PRIMARY,not g.leaving and not BACK.has_point(hover))
 g.hint_line(PRIMARY.position+Vector2(17,32),g.instruction(),19,PRIMARY.size.x-34)
 button(BACK)
 g.hint_line(BACK.position+Vector2(10,32),shortcut("cancel_ship")+UI.t("Back","devices"),17,BACK.size.x-20)

func leave_dialog():
 D.card(g,Rect2(225,193,517,150))
 g.center(Vector2(483,241),"Leave this dish unfinished?",468,26,INK)
 button(KEEP,not LEAVE.has_point(hover))
 button(LEAVE,false,true)
 g.hint_line(KEEP.position+Vector2(13,36),shortcut("interact")+UI.t("Keep cooking"),19,KEEP.size.x-26)
 g.hint_line(LEAVE.position+Vector2(18,36),shortcut("cancel_ship")+UI.t("Leave","payday"),19,LEAVE.size.x-36)
