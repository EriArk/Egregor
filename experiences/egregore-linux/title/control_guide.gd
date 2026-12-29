# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Draw from the live binding table, including swapped keys and stick clicks.
const L=preload("res://scripts/game_language.gd")
const Paper=preload("res://scripts/world_paper.gd")
const INK=Paper.DARK
const MUTED=Paper.MUTED
const SEA=Paper.HEAD
const EDGE=Paper.RULE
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
 position=Vector2(709,27);size=Vector2(517,664)
 caps=[Paper.frame(Paper.PAPER,EDGE,0,0,8),Paper.frame(Paper.SELECTED,Paper.SEA,0,0,8),
       Paper.frame(Paper.SUN,Paper.HONEY,0,0,9,2),Paper.frame(SEA,SEA,0,0,9,2)]
 hide()

func present(table,section:int,row:int,assisted:bool) -> void:
 if section!=group or row!=index:timer=0.
 mapping=table;group=section;index=row;simple=assisted
 active=mapping.slots[group][index]
 show();queue_redraw()

func flash(code:int) -> void:
 # MenuPad already translated these two navigation keys. The diagram
 # describes the physical switch that was pressed, as in the binding table.
 if group>=2 and code in [JOY_BUTTON_A,JOY_BUTTON_B] and get_node("/root/GameDisplay").south_accept(get_parent().pad_id):
  code=1-code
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
 var fit:=maxi(13,mini(px,floori(px*w/maxf(width,1))))
 draw_string(font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT,w,fit,tint)

func _key(x:float,y:float,w:float,symbol:String,code:int) -> void:
 var state:=0
 if code==active:state=3 if timer>0 else 2
 elif code in mapping.slots[group]:state=1
 draw_style_box(caps[state],Rect2(x,y,w,30))
 _text(symbol,x+2,y+21,16,Paper.CREAM if state==3 else (INK if state else MUTED),w-4,true)

func _keyboard() -> void:
 for row in KEYS.size():
  for col in KEYS[row].size():
   var label:String=KEYS[row][col]
   _key(24+row*9+col*29,105+row*36,26,label,label.unicode_at(0))
 _key(24,249,55,"Ctrl",KEY_CTRL)
 _key(83,249,59,"Shift",KEY_SHIFT)
 _key(146,249,112,_t("Space"),KEY_SPACE)
 _key(262,249,43,"Tab",KEY_TAB)
 _key(309,249,51,"Enter",KEY_ENTER)
 for i in 4:
  _key(367+i*31,269,28,["←","↑","↓","→"][i],[KEY_LEFT,KEY_UP,KEY_DOWN,KEY_RIGHT][i])
 draw_style_box(Paper.frame(Paper.SOFT,SEA,0,0,40,2),Rect2(398,112,91,148))
 _key(406,137,31,"L",-101);_key(450,137,31,"R",-102)
 _key(431,171,26,"M",-103)
 _key(390,201,25,"4",-108);_key(390,233,25,"5",-109)
 draw_arc(Vector2(444,227),9,0,TAU,20,SEA,2,true)
 draw_line(Vector2(429,227),Vector2(459,227),SEA)
 draw_line(Vector2(444,212),Vector2(444,242),SEA)

func _family() -> String:
 return get_node("/root/GameDisplay").pad_family(get_parent().pad_id)

func _pad_key(code:int) -> String:
 var family:=_family()
 if code==JOY_BUTTON_LEFT_STICK:return "L3"
 if code==JOY_BUTTON_RIGHT_STICK:return "R3"
 if family=="nintendo":return ["B","A","Y","X"][code]
 if family=="playstation":return ["×","○","□","△"][code]
 return ["A","B","X","Y"][code]

func _pad() -> void:
 var hull:=PackedVector2Array([Vector2(108,146),Vector2(154,113),Vector2(222,126),Vector2(295,126),
  Vector2(363,113),Vector2(409,146),Vector2(440,250),Vector2(427,277),Vector2(397,285),Vector2(342,239),
  Vector2(175,239),Vector2(120,285),Vector2(90,277),Vector2(77,250)])
 draw_colored_polygon(hull,Paper.SOFT)
 hull.append(hull[0]);draw_polyline(hull,SEA,2,true)
 for x in [133,329]:
  draw_line(Vector2(x,110),Vector2(x+55,110),SEA,5,true)
 for item in [[146,165,7],[309,209,8],[368,191,0],[397,164,1],[339,164,2],[368,137,3]]:
  var center:=Vector2(item[0],item[1])
  var selected:bool=active==item[2]
  var radius:=20 if item[2]>3 else 14
  draw_circle(center,radius,(SEA if timer>0 else Paper.SUN) if selected else Paper.CREAM)
  draw_circle(center,radius,Paper.HONEY if selected else SEA,false,2,true)
  _text(_pad_key(item[2]),center.x-13,center.y+6,16,Paper.CREAM if selected and timer>0 else INK,26,true)
 draw_line(Vector2(193,213),Vector2(229,213),MUTED,10)
 draw_line(Vector2(211,195),Vector2(211,231),MUTED,10)
 _text("−     +",231,167,20,SEA,56,true)

func _draw() -> void:
 if not mapping:return
 font=Paper.face(850)
 Paper.card(self,Rect2(Vector2.ZERO,size))
 var flight:=group%2==1
 Paper.pill(self,Rect2(23,13,220,34),Paper.BLUE if flight else Paper.SOFT)
 _text(_t("AT THE HELM") if flight else _t("ON FOOT"),31,36,16,SEA,204,true)
 var picked:int=mapping.slots[group].find(active)
 if picked<0:return
 _text(_t(mapping.MAP[group][picked][0]),25,80,26,INK,319)
 var active_ink:=Paper.CREAM if timer>0 else INK
 draw_style_box(caps[3 if timer>0 else 2],Rect2(359,45,131,43))
 if group>=2 and active<4:faces(self,Vector2(424,66),active,active_ink)
 else:_text(k(picked),364,73,19,active_ink,121,true)
 if group<2:_keyboard()
 else:_pad()
 draw_dashed_line(Vector2(26,316),Vector2(491,316),EDGE,2,5)
 _text(_t("QUICK REFERENCE"),26,352,18,SEA)
 var family:=_family() if group>=2 else ""
 var lb:="L1" if family=="playstation" else "L" if family=="nintendo" else "LB"
 var rb:="R1" if family=="playstation" else "R" if family=="nintendo" else "RB"
 var lt:="L2" if family=="playstation" else "ZL" if family=="nintendo" else "LT"
 var rt:="R2" if family=="playstation" else "ZR" if family=="nintendo" else "RT"
 var view:="Share" if family=="playstation" else "−" if family=="nintendo" else "View"
 var rows:Array
 if (group==0 and picked==5) or (group==2 and picked==0):
  var jump:=k(picked)
  var down:=k(7) if group==0 else lb
  rows=[[jump,_t("Jump near a rail to vault")],[_t("Hold"),_t("Catch an edge or run on a wall")],
        [jump,_t("Press again to climb up")],[down,_t("Let go of the ledge")],
        [jump,_t("Kick off a wall · hold to transfer")],[down+" + "+jump,_t("Bullet jump from ground or grip")]]
 elif (group==0 and picked==4) or (group==2 and picked==4):
  var sprint:=k(4)
  var crouch:=k(7) if group==0 else lb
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
  rows=[["LS  /  RS",_t("Move / look around")],[lb+" + "+k(0),_t("Slide into a bullet jump")],[rb+" + "+k(0),_t("Hold for jetpack")],[lt+"  /  "+rt,_t("Aim / use tool")],[k(3),_t("Hold tools · LS or RS")],[view,_t("Stations or local menu")]]
 else:
  var jump_hint:=_t("Cruise · LB + View to jump").replace("LB + View",lb+" + "+view)
  rows=[["LS",_t("Strafe and lift")],["RS",_t("Pitch and yaw") if simple else _t("Pitch and roll")],[lb+" + RS",_t("Roll") if simple else _t("Yaw")],[lt+"  /  "+rb,_t("Thrust / brake")],[view,jump_hint],[k(2),_t("Next target · hold for actions")]]
 for i in rows.size():
  var y:=370+i*46
  Paper.pill(self,Rect2(24,y+2,143,36),Paper.PAPER)
  _text(rows[i][0],30,y+26,17,SEA,131,true)
  var words:String=rows[i][1]
  if font.get_string_size(words,0,-1,17).x<=312:_text(words,181,y+26,17,INK,312)
  else:Paper.lines(self,Rect2(181,y-1,312,44),words,17,INK,850)

func k(slot:int) -> String:
 if group>=2:return _pad_key(mapping.slots[group][slot])
 return _t(mapping.caption(group,slot))

# Keep face symbols legible even with a minimal Windows font set.
static func faces(canvas:CanvasItem,center:Vector2,code:int,tint:Color) -> void:
 if canvas.is_inside_tree() and canvas.get_node("/root/GameDisplay").pad_family()=="nintendo":
  canvas.draw_circle(center,13,tint,false,1.8,true)
  canvas.draw_string(Paper.face(),center+Vector2(-10,6),["B","A","Y","X"][code],HORIZONTAL_ALIGNMENT_CENTER,20,17,tint)
  return
 var p:=center+Vector2(20,0)
 var left:=center+Vector2(-20,0)
 canvas.draw_circle(left,12,tint,false,1.5,true)
 canvas.draw_string(Paper.face(),left+Vector2(-10,5),["A","B","X","Y"][code],HORIZONTAL_ALIGNMENT_CENTER,20,15,tint)
 canvas.draw_line(center-Vector2(0,8),center+Vector2(0,8),Color(tint,.45),1,true)
 match code:
  0:
   canvas.draw_line(p-Vector2(7,7),p+Vector2(7,7),tint,2,true)
   canvas.draw_line(p-Vector2(-7,7),p+Vector2(-7,7),tint,2,true)
  1:canvas.draw_circle(p,8,tint,false,2,true)
  2:canvas.draw_rect(Rect2(p-Vector2(7,7),Vector2(14,14)),tint,false,2,true)
  3:canvas.draw_polyline(PackedVector2Array([p+Vector2(0,-9),p+Vector2(-9,7),p+Vector2(9,7),p+Vector2(0,-9)]),tint,2,true)
