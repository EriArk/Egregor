# SPDX-License-Identifier: GPL-3.0-or-later
extends "station_paper.gd"
## Personal papers, public counters and in-world conversations. Keep the same
## ink, fonts and focus across native controls and the drawn pages of the book.
## The instrument theme is deliberately confined to its existing surfaces.
const Icons=Deck.Icons
const BG:=PAPER
const SURFACE:=CREAM
const INK:=DARK
const LINE:=RULE
const HONEY:=Color("efb23d")
const GOLD:=Color("98601e")
const AQUA:=HEAD
const ROSE:=Color("994837")
const SELECTED:=Color("c9eddb")
const FOG:=Color("ebe9db")
const FERN:=Color("e6f2d9")
const TONES:=[HEAD,Color("864f2a"),Color("694979"),Color("295f7b")]
const LIGHTS:=[SOFT,PEACH,LILAC,BLUE]

static func frame(fill:Color,edge:Color,h:=12,v:=4,radius:=14,width:=1)->StyleBoxFlat:
 var skin:=Deck.frame(fill,edge,h,v,radius,width)
 skin.corner_detail=8
 return skin

static func paper(fill:=CREAM,radius:=25,shadow:=true,h:=0,v:=0)->StyleBoxFlat:
 var skin:=frame(fill,Color("fffef4"),h,v,radius,2)
 if shadow:
  skin.shadow_color=Color("132b2540")
  skin.shadow_size=9
  skin.shadow_offset=Vector2(0,5)
 return skin

static func card(c:Control,r:Rect2,tone:=CREAM,radius:=25,shadow:=true):
 if shadow:
  var base:=r
  base.position.y+=4.
  c.draw_style_box(frame(Color("d6c59e"),Color.TRANSPARENT,0,0,radius,0),base)
 c.draw_style_box(paper(tone,radius,shadow),r)

# A remembered selection changes the fill. Only the destination of the
# next confirm gets a ring. Physical hover alone never redirects Enter.
static func owns_confirm(chosen:bool,hot:bool,steering:bool)->bool:
 return hot if steering else chosen

static func row_skin(chosen:bool,focused:bool,disabled:=false,danger:=false,radius:=16)->StyleBoxFlat:
 var fill:=FOG if disabled else (PEACH if danger else SELECTED) if chosen else PAPER
 var edge:=HONEY if focused else (ROSE if danger else RULE)
 return frame(fill,edge,0,0,radius,3 if focused else 1)

static func row(c:Control,r:Rect2,chosen:bool,disabled:=false,danger:=false,radius:=16):
 c.draw_style_box(row_skin(chosen,chosen,disabled,danger,radius),r)

static func panel(node:Control,h:=18,v:=14)->void:
 node.add_theme_stylebox_override("panel",paper(CREAM,24,true,h,v))

static func mark(node:Control,key:String,tone:=AQUA,px:=24.,left:=12.):
 Deck.mark(node,key,tone,px,left)

static func heading(label:Label,key:String,tone:=AQUA,px:=28)->void:
 Deck.heading(label,key,tone,px)
 label.add_theme_font_override("font",face(950))
 label.add_theme_color_override("font_color",INK)

static func button(b:Button,key:="",tone:=AQUA,padding:=11):
 b.set_meta("paper_selected",false)
 b.add_theme_font_override("font",face(900))
 for state in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
  var down:bool=state in ["pressed","hover_pressed"]
  var ring:bool=state=="focus"
  var fill:=Color.TRANSPARENT if ring else FOG if state=="disabled" else SELECTED if down else FERN if state=="hover" else SURFACE
  var edge:=HONEY if ring else tone if down or state=="hover" else LINE
  var skin:=frame(fill,edge,padding,3,16,3 if ring else 2 if down else 1)
  if key!="":skin.content_margin_left=padding+30
  b.add_theme_stylebox_override(state,skin)
  if state!="normal":
   b.add_theme_color_override("font_"+state+"_color",MUTED if state=="disabled" else INK)
 b.add_theme_color_override("font_color",ROSE if tone==ROSE else INK)
 b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 if key!="":mark(b,key,tone,21,padding)

static func selection(b:Button,active:bool,tone:=AQUA)->void:
 if b.has_meta("paper_selected") and active==b.get_meta("paper_selected"):return
 b.set_meta("paper_selected",active)
 var skin:StyleBoxFlat=b.get_theme_stylebox("normal").duplicate()
 skin.bg_color=SELECTED if active else SURFACE
 skin.border_color=tone if active else LINE
 skin.set_border_width_all(2 if active else 1)
 b.add_theme_stylebox_override("normal",skin)

static func meter(bar:ProgressBar,tone:=SEA):
 bar.add_theme_stylebox_override("background",frame(FOG,LINE,0,0,6,1))
 bar.add_theme_stylebox_override("fill",frame(tone,tone,0,0,6,0))
 bar.add_theme_color_override("font_color",INK)

## Bound to one branch of the scene tree, never the viewport's default Theme.
static func stationery(node:Control,px:=20):
 var skin:=Theme.new()
 skin.default_font=face(850)
 skin.default_font_size=px
 for kind in ["Label","Button","LineEdit","TextEdit","RichTextLabel","CheckButton","CheckBox","OptionButton"]:
  for item in ["font_color","font_focus_color","font_hover_color","font_pressed_color","default_color"]:
   skin.set_color(item,kind,INK)
  skin.set_color("font_disabled_color",kind,MUTED)
  skin.set_color("font_placeholder_color",kind,MUTED)
  skin.set_color("caret_color",kind,HEAD)
  skin.set_color("selection_color",kind,SELECTED)
 for kind in ["LineEdit","TextEdit"]:
  skin.set_stylebox("normal",kind,frame(Color("fffef8"),LINE,12,6,15,2))
  skin.set_stylebox("focus",kind,frame(Color.TRANSPARENT,HONEY,12,6,15,3))
 for kind in ["HScrollBar","VScrollBar"]:
  skin.set_stylebox("scroll",kind,frame(FOG,RULE,5,5,6,0))
  for key in ["grabber","grabber_highlight","grabber_pressed"]:
   skin.set_stylebox(key,kind,frame(SEA if key=="grabber" else HEAD,HEAD,5,5,6,0))
 node.theme=skin

## Layout contract shared by the book, native forms and drawn counters.
## Use these rectangles for hit tests too. The action legend lives outside
## the page, and the address, wallet and Back belong to the top strip.
const TAB_GAP:=8.
const TAB_HEIGHT:=46.
const LIST_GAP:=12.
const TITLE_Y:=157.
const LIST_TOP:=198.
const CATALOGUE:=Rect2(SHELF.position.x+INSET,LIST_TOP,SHELF.size.x-2.*INSET,292.)
const DESCRIPTION:=Rect2(CATALOGUE.position.x,506.,CATALOGUE.size.x,88.)
const DECISION:=Rect2(DESCRIPTION.position.x,ACTION.position.y,DESCRIPTION.size.x,ACTION.size.y)
const INSPECTOR:=Rect2(DETAILS.position.x+INSET,DETAILS.position.y+INSET,DETAILS.size.x-2.*INSET,DETAILS.size.y-INSET*2.)
const BACK_HIT:=Rect2(BACK.position-Vector2(0,4),BACK.size+Vector2(0,8))
const TAB_IDLE:=Color("e3efd9")
const MENU_SHADE:=Color("102f2a42")
const KEY_SHADE:=Color("12312ddc")

static func tab_area(origin:Vector2,span:float,count:int,index:int)->Rect2:
 if count<1 or index<0 or index>=count:return Rect2()
 var step:=(span+TAB_GAP)/count
 return Rect2(origin+Vector2(roundf(index*step),0.),Vector2(roundf((index+1)*step)-roundf(index*step)-TAB_GAP,TAB_HEIGHT))

static func tab_skin(active:bool,hot:=false,focus:=false)->StyleBoxFlat:
 var fill:=SEA if active else SELECTED if hot else TAB_IDLE
 return frame(Color.TRANSPARENT if focus else fill,HONEY if focus else SEA if hot else Color.TRANSPARENT,
   8,2,roundi(TAB_HEIGHT*.5),3 if focus else 1 if hot else 0)

static func tab_ink(active:bool)->Color:
 return CREAM if active else INK

static func tab_button(b:Button,active:bool,icon:="",pad:=8)->void:
 if b.get_meta(&"paper_tab",[])==[active,icon,pad]:return
 b.set_meta(&"paper_tab",[active,icon,pad])
 b.add_theme_font_override("font",face(900))
 for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
  var skin:=tab_skin(active,state in ["hover","pressed","hover_pressed"],state=="focus")
  skin.content_margin_left=pad+(30 if icon!="" else 0)
  skin.content_margin_right=pad
  b.add_theme_stylebox_override(state,skin)
  b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",MUTED if state=="disabled" else tab_ink(active))
 if icon!="":mark(b,icon,tab_ink(active),21,pad)
 elif b.has_meta(&"deck_mark"):b.set_meta(&"deck_mark",["",INK,0,0])
 b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
 b.queue_redraw()

# The three leaves have different coordinate systems. The header supplies
# the right edge and centreline, the return control owns the rest.
static func return_button(b:Button,right:float,centre:float,words:String)->void:
 tab_button(b,false,"back",12)
 b.position=Vector2(right-154.,centre-TAB_HEIGHT*.5)
 b.alignment=HORIZONTAL_ALIGNMENT_CENTER
 b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
 b.text=words
 var font:=face(900)
 var px:=19
 while px>14 and font.get_string_size(words,0,-1,px).x>97.:px-=1
 b.add_theme_font_size_override("font_size",px)
 b.size=Vector2(154.,TAB_HEIGHT)
 b.tooltip_text=words if font.get_string_size(words,0,-1,px).x>97. else ""

static func tab_pill(c:Control,r:Rect2,active:bool,hot:=false,focused:=false)->Color:
 var style:=tab_skin(active,hot)
 if focused:
  style.border_color=HONEY
  style.set_border_width_all(3)
 c.draw_style_box(style,r)
 return tab_ink(active)

static func list_area(index:int,count:=3)->Rect2:
 if count<=0 or index<0 or index>=count:return Rect2()
 var h:=(CATALOGUE.size.y+LIST_GAP)/count
 var y:=roundf(index*h)
 return Rect2(CATALOGUE.position+Vector2(0,y),Vector2(CATALOGUE.size.x,roundf((index+1)*h)-y-LIST_GAP))

# Primary describes the action. Only selected has the gold contour.
# A hovering mouse never changes the answer that Enter will send.
static func command_skin(primary:bool,selected:bool,hot:=false,down:=false,caution:=false,disabled:=false)->StyleBoxFlat:
 var base:=ROSE if caution else SEA
 var fill:=base if primary else CREAM
 var edge:=base if primary else RULE
 if disabled:
  fill=FOG;edge=RULE
 elif down:fill=HEAD if primary else SELECTED
 elif hot:fill=base.lightened(.07) if primary else FERN
 return frame(fill,HONEY if selected and not disabled else edge,0,0,32,4 if selected and not disabled else 1)

# In a manually navigated sheet the keyboard selection is independent of
# GUI hover. Draw the same command as a canvas sheet for every native state.
static func command_button(b:Button,primary:bool,selected:bool,caution:=false)->void:
 for state:String in ["normal","pressed","hover","hover_pressed","disabled"]:
  var skin:=command_skin(primary,selected,state=="hover",state in ["pressed","hover_pressed"],caution,state=="disabled")
  skin.set_corner_radius_all(ceili(b.size.y*.5))
  b.add_theme_stylebox_override(state,skin)
  var ink:=MUTED if state=="disabled" else CREAM if primary else ROSE if caution else HEAD
  b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",ink)

static func command(c:Control,r:Rect2,primary:bool,selected:bool,hot:=false,down:=false,caution:=false,disabled:=false)->Color:
 var skin:=command_skin(primary,selected,hot,down,caution,disabled)
 skin.set_corner_radius_all(ceili(r.size.y*.5))
 c.draw_style_box(skin,r)
 return MUTED if disabled else CREAM if primary else HEAD

static func decision_hints(keys,positive:bool,axis:String,aim:=false)->Array:
 const Words=preload("game_language.gd")
 var pad:bool=keys.legend_pad()
 var verb:String=Words.t("Confirm","services-paper") if positive else Words.t("Cancel","notebook")
 if aim:verb=Words.t("Click","notebook")
 return [[keys.menu_key(true) if pad else "Enter",verb,pad],
   [keys.glyph(axis),Words.t("Choose","notebook"),false],
   [keys.menu_key(false) if pad else "Esc",Words.t("Back","notebook"),pad]]

static func spread(c:Control,location:String,wallet:String,back_text:String,selected:bool,hot:bool)->void:
 # Keep the real location visible, in place of a stock backdrop.
 c.draw_rect(Rect2(Vector2.ZERO,CANVAS),MENU_SHADE)
 c.draw_polygon(PackedVector2Array([Vector2(0,543),Vector2(1280,543),CANVAS,Vector2(0,720)]),
   PackedColorArray([Color(KEY_SHADE,0.),Color(KEY_SHADE,0.),KEY_SHADE,KEY_SHADE]))
 panels(c,true)
 var end:=BACK.position.x-12. if wallet.is_empty() else WALLET.position.x-12.
 var w:=minf(end-HEADER.position.x,face().get_string_size(location,0,-1,20).x+76.)
 var tag:=Rect2(HEADER.position,Vector2(w,HEADER.size.y))
 pill(c,tag,HEAD,CREAM,2)
 Icons.draw(c,"pin",tag.position+Vector2(27,24),22,CREAM)
 print_at(c,tag.position+Vector2(51,31),location,w-66.,20,CREAM)
 if not wallet.is_empty():balance(c,wallet)
 var ink:=command(c,BACK,false,selected,hot)
 Icons.draw(c,"back",BACK.position+Vector2(25,24),20,ink)
 print_at(c,BACK.position+Vector2(43,30),back_text,BACK.size.x-54.,20,ink)

static func page_heading(c:Control,area:Rect2,icon:String,title:String,warm:=false)->void:
 var centre:=Vector2(area.position.x+23.,TITLE_Y)
 c.draw_circle(centre,23.,PEACH if warm else SUN,true,-1,true)
 Icons.draw(c,icon,centre,28.,Color("774527"))
 print_at(c,centre+Vector2(34,10),title,area.size.x-58.,29,HEAD,HORIZONTAL_ALIGNMENT_LEFT,1000)

# One strip for the whole spread. Reserve short labels at measured width,
# then divide the remaining space between the longer legends. Back always
# ends on the same right margin, even under a long key binding.
static func face_key(key:String,pad:bool)->bool:
 # Round pad glyphs only have room for a face symbol or short shoulder.
 # Start, Select and combinations use a measured keycap.
 return pad and key.length()<=2

static func legend_cells(items:Array,strip:=FOOTER)->Array:
 var cells:=[]
 var n:=items.size()
 if n==0:return cells
 var gap:=minf(36.,floorf(strip.size.x*.16/n))
 var space:=strip.size.x-gap*(n-1)
 var sizes:=[]
 for action:Array in items:
  var cap:=30. if face_key(action[0],action[2]) else clampf(face().get_string_size(action[0],0,-1,17).x+20.,40.,minf(144.,space/n*.48))
  var width:=ceilf(face(850).get_string_size(action[1],0,-1,18).x)+cap+12.
  sizes.append(width)
  cells.append(Vector2(cap,width))
 sizes.sort()
 var limit:=space
 for i in n:
  limit=floorf(space/(n-i))
  if sizes[i]>=limit:break
  space-=sizes[i]
 var x:=strip.position.x
 for i in n:
  var width:=minf(cells[i].y,limit)
  if i==n-1 and n>1:x=strip.end.x-width
  cells[i]=[Rect2(x,strip.position.y,width,strip.size.y),cells[i].x]
  x+=width+gap
 return cells

static func legend(c:Control,items:Array,strip:=FOOTER)->void:
 var cells:=legend_cells(items,strip)
 var y:=strip.get_center().y
 for i in cells.size():
  var key:String=items[i][0]
  var words:String=items[i][1]
  var area:Rect2=cells[i][0]
  var cap:float=cells[i][1]
  var x:=area.position.x
  if face_key(key,items[i][2]):Icons.pad_button(c,key,Vector2(x+15.,y),CREAM,INK)
  else:
   pill(c,Rect2(x,y-16.,cap,32.),CREAM)
   print_at(c,Vector2(x,y+6.),key,cap,17,HEAD,HORIZONTAL_ALIGNMENT_CENTER)
  var room:=area.grow_individual(-cap-10.,0.,0.,0.)
  if face(850).get_string_size(words,0,-1,14).x>room.size.x:
   lines(c,room,words,16,CREAM,850)
  else:print_at(c,Vector2(room.position.x,y+6.),words,room.size.x,18,CREAM,HORIZONTAL_ALIGNMENT_LEFT,850)
