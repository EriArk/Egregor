# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Pause owns the commands. The notebook lays out the same controls in two groups.
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Icons=Deck.Icons
const COVER=Color("25554b")
const PAPER=Color("fff5da")
const INK=Color("244b43")
const RUST=Color("a74631")
const Paper=preload("res://scripts/world_paper.gd")
const HONEY=Paper.HONEY
const TABS={"Start":Color("276081"),"Inventory":Color("266f60"),"Journal":Color("725282"),"Encyclopedia":Color("486985")}
const SKY=preload("res://assets/academy/cradle.webp")
const CABIN=preload("res://assets/academy/plates/cabin.jpg")
const CANAL=preload("res://assets/academy/plates/canal.jpg")
const MARKET=preload("res://assets/academy/plates/market.jpg")
const SHIP=preload("res://assets/ship/saucer.webp")
const BASE=Vector2(1280,720)
var menu
var strip_only:=false
var tabs:Array[Button]=[]
var commands:Array[Button]=[]
var heavy:=FontVariation.new()

func _init():
 size=BASE
 heavy.base_font=ThemeDB.fallback_font
 heavy.variation_embolden=.65
 mouse_filter=MOUSE_FILTER_IGNORE

func fit(area:Vector2):
 scale=Vector2.ONE*minf(area.x/BASE.x,area.y/BASE.y)
 position=(area-size*scale)*.5

func reset():
 tabs.clear();commands.clear()
 for node in get_children():
  remove_child(node)
  if node not in [menu.ship.save_problem,menu.ship.discard_exit]:node.queue_free()
 hide()

static func words(key:String)->String:
 return preload("game_language.gd").t(key,"notebook")

static func title_of(b:Control)->String:
 return str(b.get_meta("notebook_key",""))

func place(button:Button,symbol:String):
 var key:=button.text
 button.set_meta("notebook_key",key)
 var tab:=TABS.has(key)
 var main:=key=="Continue"
 var unsafe:bool=button==menu.ship.discard_exit
 if not unsafe:button.text=words(key)
 var fill:Color=TABS.get(key,Color("21816d") if main else Color("fffaf0"))
 var ink:=PAPER if tab or main else (RUST if unsafe or symbol=="exit" else INK)
 # The current chapter projects above its neighbours. The gold outline
 # belongs only to the control that currently owns keyboard/pad focus.
 for state:String in ["normal","hover","pressed","hover_pressed","focus"]:
  var focused:=state=="focus"
  var tone:=fill.lightened(.08) if state=="hover" else fill.darkened(.08) if state in ["pressed","hover_pressed"] else fill
  var box:=Paper.frame(Color.TRANSPARENT if focused else tone,HONEY if focused else fill.darkened(.12),17,3,13,4 if focused else 1)
  if tab:box.corner_radius_bottom_left=3;box.corner_radius_bottom_right=3
  if state=="normal":
   box.shadow_size=2;box.shadow_color=Color("603e232b");box.shadow_offset=Vector2(0,2)
  box.content_margin_left=43 if tab else 55
  button.add_theme_stylebox_override(state,box)
 for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color","font_hover_pressed_color"]:
  button.add_theme_color_override(state,ink)
 button.add_theme_font_override("font",heavy)
 button.add_theme_font_size_override("font_size",20 if tab else 22)
 button.custom_minimum_size=Vector2.ZERO
 button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 button.alignment=HORIZONTAL_ALIGNMENT_LEFT
 button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 Deck.mark(button,symbol,ink,23 if tab else 25,11 if tab else 16)
 add_child(button)
 if tab:tabs.append(button)
 else:commands.append(button)

func arrange():
 tabs.sort_custom(func(a,b):return TABS.keys().find(title_of(a))<TABS.keys().find(title_of(b)))
 for j in tabs.size():
  var active:bool=menu.section_name()==title_of(tabs[j])
  var y:=10 if strip_only else 30
  var width:=minf(228,996./tabs.size())
  tabs[j].position=Vector2(640+(j-tabs.size()*.5)*(width+6)+3,y+(0 if active else 6))
  var label:=tabs[j].text
  var px:=20
  while px>15 and heavy.get_string_size(label,0,-1,px).x>width-64:px-=1
  tabs[j].add_theme_font_size_override("font_size",px)
  tabs[j].size=Vector2(width,59 if active else 53)
 if strip_only:queue_redraw();return
 var n:=commands.size()
 var step:=minf(73,431./maxi(n,1))
 for j in n:
  var b:=commands[j]
  b.position=Vector2(704,189+j*step)
  b.size=Vector2(420,step-10)
 var alert:Label=menu.ship.save_problem
 if alert.get_parent()==self:
  alert.add_theme_color_override("font_color",RUST)
  alert.add_theme_font_size_override("font_size",18)
  alert.position=Vector2(153,489);alert.size=Vector2(405,108)
  alert.max_lines_visible=4;alert.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
  alert.tooltip_text=alert.text
 queue_redraw()

func navigate(e:InputEvent)->bool:
 var current:Control=menu.items[menu.highlighted]
 var col:=tabs.find(current)
 var row:=commands.find(current)
 var prev:=e.is_action_pressed("previous_item")
 var next:=e.is_action_pressed("next_item")
 var up:=e.is_action_pressed("ui_up",true)
 var down:=e.is_action_pressed("ui_down",true)
 var left:=e.is_action_pressed("ui_left",true)
 var right:=e.is_action_pressed("ui_right",true)
 if tabs.size()>0 and (prev or next or left or right):
  var delta:=-1 if prev or left else 1
  tabs[posmod(col+delta if col>=0 else 1,tabs.size())].grab_focus()
 elif up or down:
  if col>=0:commands[-1 if up else 0].grab_focus()
  elif row==0 and up and not tabs.is_empty():tabs[0].grab_focus()
  else:commands[posmod(row+(-1 if up else 1),commands.size())].grab_focus()
 else:return false
 return true

func box(at:Rect2,fill:Color,radius:=10,edge:=Color.TRANSPARENT,width:=0):
 draw_style_box(Deck.frame(fill,edge,0,0,radius,width),at)

func text(at:Vector2,words:String,px:int,tint:Color,width:float,align:=HORIZONTAL_ALIGNMENT_LEFT):
 while px>14 and heavy.get_string_size(words,align,-1,px).x>width:px-=1
 draw_string(heavy,at,words,align,width,px,tint)

func pool(at:Vector2,title:String,value:float,limit:float,tone:Color):
 text(at,words(title),17,INK,114)
 text(at+Vector2(112,0),str(ceili(value)),18,INK,73,HORIZONTAL_ALIGNMENT_RIGHT)
 box(Rect2(at+Vector2(0,10),Vector2(186,9)),Color("dfd7bb"),5)
 if value>0 and limit>0:
  box(Rect2(at+Vector2(0,10),Vector2(186*clampf(value/limit,0,1),9)),tone,5)

func _draw():
 if not visible or not menu:return
 if not tabs.is_empty():
  var prompts=menu.ship.prompts
  for j in 2:
   var label:String=prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER if j else JOY_BUTTON_LEFT_SHOULDER) if prompts.gamepad else ("]" if j else "[")
   var y:=41 if strip_only else 61
   box(Rect2(1171 if j else 41,y-17,68,34),PAPER,10)
   text(Vector2(1171 if j else 41,y+7),label,19,INK,68,HORIZONTAL_ALIGNMENT_CENTER)
  if strip_only:box(Rect2(120,65,1040,4),COVER,2)
 if strip_only:return
 draw_binding()
 draw_home()

func draw_binding():
 box(Rect2(86,92,1108,570),Color("172a27aa"),26)
 box(Rect2(86,83,1108,566),COVER,24,Color("629679"),3)
 box(Rect2(94,91,1092,551),COVER,19,Color("dac18e"),1)
 for x in [105,640]:
  for layer in [9,6,3,0]:
   box(Rect2(x,99+layer,535,525),PAPER if layer==0 else Color("dfd1ab"),12,Color("bfab84"),1)
 for y in range(125,607,32):draw_line(Vector2(663,y),Vector2(1154,y),Color("75562f16"),1)
 for j in 27:
  draw_line(Vector2(640-j,110),Vector2(640-j,617),Color(.33,.18,.03,.16*(1-j/27.)),1)
  draw_line(Vector2(641+j,110),Vector2(641+j,617),Color(.33,.18,.03,.12*(1-j/27.)),1)
 for j in 8:
  var y:=142+j*62
  for x in [621,659]:draw_circle(Vector2(x,y),9,Color("654931"))
  box(Rect2(619,y-5,42,12),Color("664429"),6)
  box(Rect2(619,y-5,42,9),Color("c69446"),5)
  box(Rect2(620,y-3,40,3),Color("ffe8a3"),2)

func draw_home():
 var ship=menu.ship
 Icons.draw(self,"course",Vector2(164,145),35,RUST)
 text(Vector2(195,158),words("Seeker’s notebook"),32,INK,388)
 text(Vector2(703,158),words("Paused"),34,INK,369)
 draw_colored_polygon(PackedVector2Array([Vector2(1075,99),Vector2(1121,99),Vector2(1121,172),Vector2(1098,158),Vector2(1075,172)]),RUST)
 Icons.draw(self,"pin",Vector2(1098,128),25,PAPER)
 var flying:bool=ship.flight.mode!=ship.flight.Mode.BERTH
 var place:=words("In flight" if flying else "Aboard ship")
 var art:Texture2D=SKY if flying else CABIN
 var berth:int=ship.visit_berth()
 if not flying and berth>=0 and berth<ship.flight.NAMES.size():
  place=ship.flight.NAMES[berth]
  if ship.outside:
   art=SKY
   if "Bazaar" in place:art=MARKET
   elif "Atoll" in place:art=CANAL
 draw_set_transform(Vector2(146,201),-.045)
 box(Rect2(-2,4,450,260),Color("6e452943"),5)
 box(Rect2(0,0,447,255),Color("fffef6"),3)
 # Clip the HUD from the academy plate and preserve its aspect ratio.
 var src:=Vector2(art.get_size())
 var height:=minf(src.y*.74,src.x*200./427.)
 var region:=Vector2(height*427./200.,height)
 draw_texture_rect_region(art,Rect2(10,9,427,200),Rect2((src-region)/2,region))
 if art==SKY:draw_texture_rect(SHIP,Rect2(85,7,268,200),false)
 Icons.draw(self,"pin" if not flying else "ship",Vector2(31,231),23,RUST)
 text(Vector2(53,239),place,20,INK,369)
 draw_set_transform(Vector2(284,184),.045)
 draw_rect(Rect2(0,0,138,32),Color("d4bc83cc"))
 draw_set_transform(Vector2.ZERO)
 if not ship.save_problem.visible:
  var v=ship.walker.vitals
  pool(Vector2(161,488),"Health",v.health,v.max_health,Color("c5624b"))
  pool(Vector2(388,488),"Shield",v.shield,v.max_shield,Color("4d81a1"))
  pool(Vector2(161,548),"Energy",v.energy,v.max_energy,Color("30957a"))
  pool(Vector2(388,548),"Mana",v.mana,v.max_mana,Color("9378ac"))
 var keys=ship.prompts
 var pad:bool=keys.gamepad
 var accept:String=keys.menu_key(true) if pad else "Enter"
 var cancel:String=keys.menu_key(false) if pad else "Esc"
 var offset:=keycap(self,Vector2(112,685),accept,words("Choose"),pad,heavy)
 offset=keycap(self,Vector2(offset,685),cancel,words("Back"),pad,heavy)
 keycap(self,Vector2(offset,685),keys.glyph("tab_pair"),words("Tabs"),false,heavy)
 var account=ship.computer.wallet
 var lang=preload("game_language.gd")
 var wallet:String=lang.t(account.PENDING,"ferries") if account.pending() else lang.t("%d credits","ferries")%account.total()
 if ship.sample_player()!="" and ship.avatar_client.inventory.has("sparks"):
  wallet+="     ·     %d Sparks"%ship.avatar_client.inventory.sparks
 text(Vector2(646,692),wallet,19,PAPER,515,HORIZONTAL_ALIGNMENT_RIGHT)

static func keycap(canvas:Control,at:Vector2,key:String,label:String,pad:bool,font:Font=ThemeDB.fallback_font)->float:
 var width:=26. if pad else maxf(36.,font.get_string_size(key,0,-1,16).x+19)
 if pad:Icons.pad_button(canvas,key,at+Vector2(13,0),PAPER,COVER)
 else:
  canvas.draw_style_box(Deck.frame(PAPER,PAPER,0,0,9,0),Rect2(at-Vector2(0,14),Vector2(width,28)))
  canvas.draw_string(font,at+Vector2(0,6),key,HORIZONTAL_ALIGNMENT_CENTER,width,16,COVER)
 canvas.draw_string(font,at+Vector2(width+9,7),label,0,-1,19,PAPER)
 return at.x+width+font.get_string_size(label,0,-1,19).x+39
