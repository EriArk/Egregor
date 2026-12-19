# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Draw from the live binding table, including swapped keys and stick clicks.
const L=preload("res://scripts/game_language.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
const INK=Deck.INK
const MUTED=Deck.MUTED
const GOLD=Deck.GOLD
const SEA=Deck.AQUA
const BASE=Deck.BG
const FILL=Deck.SELECTED
const EDGE=Deck.LINE
const KEYS:=[
 ["1","2","3","4","5","6","7","8","9","0","-","="],
 ["Q","W","E","R","T","Y","U","I","O","P","[","]"],
 ["A","S","D","F","G","H","J","K","L",";","'"],
 ["Z","X","C","V","B","N","M",",",".","/"]]
var mapping
var group:=0
var index:=0
var simple:=true
var active:=0
var timer:=0.0
var caps:Array[StyleBoxFlat]=[]
var font:Font

func _ready() -> void:
 mouse_filter=MOUSE_FILTER_IGNORE
 position=Vector2(709,42);size=Vector2(517,626)
 caps=[Deck.frame(Color("122e3d"),EDGE,0,0,6),Deck.frame(FILL,SEA,0,0,6),
       Deck.frame(GOLD,GOLD,0,0,6),Deck.frame(SEA,SEA,0,0,6)]
 hide()

func present(table,section:int,row:int,assisted:bool) -> void:
 mapping=table;group=section;index=row;simple=assisted
 active=mapping.slots[group][index]
 show();queue_redraw()

func flash(code:int) -> void:
 if not visible or not code in mapping.slots[group]:return
 active=code;timer=.38;queue_redraw()

func _process(dt:float) -> void:
 if not is_visible_in_tree() or timer<=0:return
 timer-=dt
 if timer<=0:
  active=mapping.slots[group][index]
  queue_redraw()

func _t(source:String) -> String:
 return L.t(source,"controls")

func _text(text:String,x:float,y:float,px:int,tint:Color=INK,w:float=460,center:=false) -> void:
 var width:=font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
 var fit:=mini(px,floori(px*w/maxf(width,1)))
 draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w,fit,tint)

func _key(x:float,y:float,w:float,symbol:String,code:int) -> void:
 var state:=0
 if code==active:state=3 if timer>0 else 2
 elif code in mapping.slots[group]:state=1
 draw_style_box(caps[state],Rect2(x,y,w,30))
 _text(symbol,x+2,y+21,14,BASE if state>1 else (INK if state else MUTED),w-4,true)

func _keyboard() -> void:
 for row in KEYS.size():
  for col in KEYS[row].size():
   var label:String=KEYS[row][col]
   _key(24+row*9+col*29,105+row*36,26,label,label.unicode_at(0))
 _key(24,249,55,"Ctrl",KEY_CTRL)
 _key(83,249,59,"Shift",KEY_SHIFT)
 _key(146,249,112,_t("Space"),KEY_SPACE)
 _key(262,249,43,"Tab",KEY_TAB)
 _key(309,249,59,"Enter",KEY_ENTER)
 for i in 4:
  _key(365+i*29,269,26,["←","↑","↓","→"][i],[KEY_LEFT,KEY_UP,KEY_DOWN,KEY_RIGHT][i])
 draw_style_box(Deck.frame(Color("102d3b"),MUTED,0,0,40,2),Rect2(398,112,91,148))
 _key(406,137,31,"L",-101);_key(450,137,31,"R",-102)
 _key(431,171,26,"M",-103)
 _key(390,201,25,"4",-108);_key(390,233,25,"5",-109)
 draw_arc(Vector2(444,227),9,0,TAU,20,SEA,2,true)
 draw_line(Vector2(429,227),Vector2(459,227),SEA)
 draw_line(Vector2(444,212),Vector2(444,242),SEA)

func _pad() -> void:
 var hull:=PackedVector2Array([Vector2(108,146),Vector2(154,113),Vector2(222,126),Vector2(295,126),
  Vector2(363,113),Vector2(409,146),Vector2(440,250),Vector2(427,277),Vector2(397,285),Vector2(342,239),
  Vector2(175,239),Vector2(120,285),Vector2(90,277),Vector2(77,250)])
 draw_colored_polygon(hull,Color("133746"))
 hull.append(hull[0]);draw_polyline(hull,MUTED,2,true)
 for x in [133,329]:
  draw_line(Vector2(x,110),Vector2(x+55,110),SEA,5,true)
 for item in [[146,165,7,"L3"],[309,209,8,"R3"],[368,191,0,"A"],[397,164,1,"B"],[339,164,2,"X"],[368,137,3,"Y"]]:
  var center:=Vector2(item[0],item[1])
  var selected:bool=active==item[2]
  var radius:=20 if item[2]>3 else 14
  draw_circle(center,radius,(SEA if timer>0 else GOLD) if selected else BASE)
  draw_circle(center,radius,GOLD if selected else SEA,false,1.8,true)
  _text(item[3],center.x-13,center.y+5,14,BASE if selected else INK,26,true)
 draw_line(Vector2(193,213),Vector2(229,213),MUTED,10)
 draw_line(Vector2(211,195),Vector2(211,231),MUTED,10)
 _text("−     +",231,167,20,SEA,56,true)

func _draw() -> void:
 if not mapping:return
 font=get_theme_default_font()
 draw_style_box(Deck.frame(Color("081c29f6"),Color("32616a"),0,0,22,2),Rect2(Vector2.ZERO,size))
 var flight:=group%2==1
 _text(_t("AT THE HELM") if flight else _t("ON FOOT"),26,39,14,SEA)
 var picked:int=mapping.slots[group].find(active)
 _text(_t(mapping.MAP[group][picked][0]),25,76,26,INK,319)
 draw_style_box(caps[3 if timer>0 else 2],Rect2(359,44,131,39))
 if group>=2 and active<4:faces(self,Vector2(424,63),active,BASE)
 else:_text(k(picked),364,70,18,BASE,121,true)
 if group<2:_keyboard()
 else:_pad()
 draw_line(Vector2(26,307),Vector2(491,307),EDGE,1)
 _text(_t("QUICK REFERENCE"),26,342,14,SEA)
 var rows:Array
 if (group==0 and picked==5) or (group==2 and picked==0):
  var jump:=k(picked)
  var down:=k(7) if group==0 else "LB / L1"
  rows=[[jump,_t("Jump near a rail to vault")],[_t("Hold"),_t("Catch an edge or run on a wall")],
        [jump,_t("Press again to climb up")],[down,_t("Let go of the ledge")],
        [jump,_t("Kick off a wall · hold to transfer")],[down+" + "+jump,_t("Bullet jump from ground or grip")]]
 elif (group==0 and picked==4) or (group==2 and picked==4):
  var sprint:=k(4)
  var crouch:=k(7) if group==0 else "LB / L1"
  rows=[[sprint,_t("Hold to sprint") if group==0 else _t("Toggle sprint on the ground")],
        [sprint,_t("Tap in the air to dash once")],[_t("Move"),_t("Steer before the dash")],
        [crouch,_t("Hold on landing to slide")],[_t("Move"),_t("Steer the slide")],
        [k(5) if group==0 else k(0),_t("Jump again for an air step")]]
 elif group==0:
  rows=[[_t("Mouse"),_t("Look around")],[k(4),_t("Sprint while moving")],[k(7)+" + "+k(5),_t("Slide into a bullet jump")],
        [k(6),_t("Interact at the prompt")],[_t("Wheel · %s / %s")%[k(12),k(13)],_t("Cycle tools")],[k(16),_t("Stations or local menu")]]
 elif group==1:
  rows=[[_t("Mouse"),_t("Steer · hold %s to look around")%k(19)],[k(12)+" / "+k(13),_t("Thrust / brake")],
        [k(15),_t("Launch, request docking or land")],[k(26),_t("Atlas and route planning")],[k(16)+" / "+k(17),_t("Cruise / regional jump")],[k(6)+" / "+k(7)+" · "+k(8)+" / "+k(9),_t("Strafe · rise / descend")]]
 elif group==2:
  rows=[["LS  /  RS",_t("Move / look around")],["LB + "+k(0),_t("Slide into a bullet jump")],["RB + "+k(0),_t("Hold for jetpack")],["LT  /  RT",_t("Aim / use tool")],[k(3),_t("Hold tools · LS or RS")],["View",_t("Stations or local menu")]]
 else:
  rows=[["LS",_t("Strafe and lift")],["RS",_t("Pitch and yaw") if simple else _t("Pitch and roll")],["LB + RS",_t("Roll") if simple else _t("Yaw")],["LT  /  RB",_t("Thrust / brake")],["View",_t("Cruise · LB + View to jump")],[k(2),_t("Next target · hold for actions")]]
 for i in rows.size():
  var y:=376+i*40
  draw_style_box(caps[0],Rect2(26,y-21,149,31))
  _text(rows[i][0],32,y,16,SEA,137,true)
  _text(rows[i][1],193,y,17,INK,299)

func k(slot:int) -> String:
 return _t(mapping.caption(group,slot))

# Keep face symbols legible even with a minimal Windows font set.
static func faces(canvas:CanvasItem,center:Vector2,code:int,tint:Color) -> void:
 var p:=center+Vector2(20,0)
 var left:=center+Vector2(-20,0)
 canvas.draw_circle(left,12,tint,false,1.5,true)
 canvas.draw_string(ThemeDB.fallback_font,left+Vector2(-10,5),["A","B","X","Y"][code],HORIZONTAL_ALIGNMENT_CENTER,20,14,tint)
 canvas.draw_line(center-Vector2(0,8),center+Vector2(0,8),Color(tint,.45),1,true)
 match code:
  0:
   canvas.draw_line(p-Vector2(7,7),p+Vector2(7,7),tint,2,true)
   canvas.draw_line(p-Vector2(-7,7),p+Vector2(-7,7),tint,2,true)
  1:canvas.draw_circle(p,8,tint,false,2,true)
  2:canvas.draw_rect(Rect2(p-Vector2(7,7),Vector2(14,14)),tint,false,2,true)
  3:canvas.draw_polyline(PackedVector2Array([p+Vector2(0,-9),p+Vector2(-9,7),p+Vector2(9,7),p+Vector2(0,-9)]),tint,2,true)
