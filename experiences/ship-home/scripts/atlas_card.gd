# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The directory keeps its own tree selection. Only complete text lines
## scroll inside this card, independently of the action below it.
const Paper=preload("res://scripts/world_paper.gd")
const L=preload("game_language.gd")
const Symbols=preload("bridge_symbols.gd")
const Pointer=preload("menu_pointer.gd")
const Keys=preload("link_keys.gd")
const BODY:=Rect2(627,298,467,202)
const SHOW:=Rect2(627,510,467,48)
const INDENT:=30.
const GUTTER:=12.
var first:=0
var limit:=0
var lines:Array[Dictionary]=[]
var _contents:Array[Dictionary]=[]
var _font:Font

static func t(source:String)->String:return L.t(source,"atlas")

static func paper(source:String)->String:return L.t(source,"atlas-paper")

static func font()->Font:return Paper.face(800)

# Civil colours need a darker companion on paper. Original tints remain on the sky.
static func dye(tint:Color)->Color:
 return tint.lerp(Paper.DARK,.67)

static func owns_confirm(active:bool,hover:bool,accepts:=true)->bool:
 return Paper.owns_confirm(active and accepts,hover,Pointer.steering())

static func surface(c:Control,r:Rect2,active:bool,hover:bool,disabled:=false,danger:=false,accepts:=true)->void:
 var ring:=not disabled and owns_confirm(active,hover,accepts)
 c.draw_style_box(Paper.row_skin(active,ring,disabled,danger,mini(18,floori(r.size.y*.5))),r)
 if hover and not disabled and not ring:
  c.draw_style_box(Paper.frame(Color.TRANSPARENT,Paper.SEA,0,0,15,2),r.grow(-3))

static func caption(c:Control,r:Rect2,words:String,colour:Color,px:=19,align:=HORIZONTAL_ALIGNMENT_CENTER)->void:
 var face:=Paper.face()
 while px>14 and face.get_string_size(words,0,-1,px).x>r.size.x:px-=1
 var at:=Vector2(r.position.x,roundf(r.get_center().y+(face.get_ascent(px)-face.get_descent(px))*.5))
 c.draw_string(face,at,words,align,r.size.x,px,colour)

static func tab(c:Control,r:Rect2,words:String,icon:String,active:bool,hover:bool)->void:
 var ink:=Paper.tab_pill(c,r,active,hover,owns_confirm(false,hover))
 Symbols.draw(c,icon,r.position+Vector2(23,r.size.y*.5),21,ink)
 caption(c,r.grow_individual(-41,0,-10,0),words,ink,19,HORIZONTAL_ALIGNMENT_LEFT)

static func command(c:Control,r:Rect2,words:String,icon:String,active:bool,hover:bool,disabled:=false,danger:=false,accepts:=true)->void:
 surface(c,r,active,hover,disabled,danger,accepts)
 var ink:=Paper.MUTED if disabled else (Paper.HEAD if active else Paper.DARK)
 var area:=r.grow_individual(-7,0,-7,0)
 if not icon.is_empty():
  var centre:=r.get_center() if words.is_empty() else Vector2(r.position.x+23,r.get_center().y)
  var tone:=Paper.MUTED if disabled else (Paper.ROSE if danger else Paper.HEAD)
  if active and not disabled:
   c.draw_circle(centre,14,tone,true,-1,true)
   tone=Paper.CREAM
  Symbols.draw(c,icon,centre,20 if active else 22,tone)
  area=area.grow_individual(-35,0,0,0)
 if not words.is_empty():caption(c,area,words,ink,23 if icon.is_empty() else 19,HORIZONTAL_ALIGNMENT_CENTER if icon.is_empty() else HORIZONTAL_ALIGNMENT_LEFT)


# Fit captions inside a known column. The same font is used for measuring
# and drawing, including the game's CJK fallback on handhelds.
static func label(c,at:Vector2,text:String,ink:Color,px:int,width:float,align:=HORIZONTAL_ALIGNMENT_LEFT)->void:
 var face:=font()
 while px>14 and face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
 c.draw_string(face,at,text,align,width,px,ink)

static func entry(text:String,ink:Color,px:=18,icon:="",aside:="")->Dictionary:
 return {"text":text,"ink":ink,"px":px,"icon":icon,"aside":aside}

func arrange(contents:Array[Dictionary])->void:
 var face:=font()
 if _font==face and contents==_contents:return
 _contents=contents;_font=face
 lines.clear()
 for item in contents:
  var inset:=0. if item.icon=="" else INDENT
  var space:=0. if item.aside=="" else GUTTER+face.get_string_size(item.aside,HORIZONTAL_ALIGNMENT_LEFT,-1,item.px).x
  # The live timetable has a separate, right-aligned countdown. Fit a
  # short departure before wrapping, including Linden as the third row.
  var px:int=item.px
  if item.aside!="":
   while px>15 and face.get_string_size(item.text,0,-1,px).x>BODY.size.x-inset-space:px-=1
  var paragraph:=TextParagraph.new()
  paragraph.width=BODY.size.x-inset-space
  paragraph.break_flags=TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
  paragraph.add_string(item.text,face,px)
  for i in paragraph.get_line_count():
   var span:=paragraph.get_line_range(i)
   var text:String=item.text.substr(span.x,span.y-span.x).strip_edges()
   var extent:=paragraph.get_line_size(i)
   lines.append({"text":text,"height":ceilf(extent.y)+1.,"ascent":paragraph.get_line_ascent(i),
    "width":paragraph.width,"inset":inset,"ink":item.ink,"px":px,
    "icon":item.icon if i==0 else "","aside":item.aside if i==0 else ""})
 var space:=BODY.size.y
 limit=lines.size()
 while limit>0 and lines[limit-1].height<=space:
  limit-=1
  space-=lines[limit].height
 first=mini(first,limit)

func scroll(by:int)->void:first=clampi(first+by,0,limit)

func draw(c,tint:Color)->void:
 var y:=BODY.position.y
 for i in range(first,lines.size()):
  var line:=lines[i]
  if y+line.height>BODY.end.y:break
  var base:=Vector2(BODY.position.x,y+line.ascent)
  if line.icon!="":Symbols.draw(c,line.icon,Vector2(base.x+11,y+line.height*.5),19,tint)
  c.draw_string(_font,base+Vector2.RIGHT*line.inset,line.text,HORIZONTAL_ALIGNMENT_LEFT,line.width,line.px,line.ink)
  if line.aside!="":c.draw_string(_font,base,line.aside,HORIZONTAL_ALIGNMENT_RIGHT,BODY.size.x,line.px,tint)
  y+=line.height
 if limit>0:
  var step:=BODY.size.y/lines.size()
  Paper.pill(c,Rect2(BODY.end.x+13,BODY.position.y,5,BODY.size.y),Paper.RULE)
  Paper.pill(c,Rect2(BODY.end.x+13,BODY.position.y+first*step,5,BODY.size.y-limit*step),tint)

# Reuse the book's keyboard and its real LineEdit. The helm has already
# normalised directions and accept. Do not dispatch another viewport event.
class Composer extends Keys:
 const AREA:=Rect2(292,261,568,185)
 var held:=-1
 var source:=Vector2i(-1,-1)
 var origin:=Vector2.ZERO

 func _ready():
  super()
  mouse_filter=MOUSE_FILTER_IGNORE
  for node in get_children():node.mouse_filter=MOUSE_FILTER_IGNORE

 func refresh():
  for i in get_child_count():
   var key:=get_child(i) as Button
   if not key:continue
   if i<33:
    key.text=LETTERS[page][i].to_upper() if shift else LETTERS[page][i]
   elif i==33:key.text=["RU","123","EN"][page]
   else:key.text=L.t(["Shift","Space","Erase","Done"][i-34],"atlas-paper")
   if not key.has_meta("paper_selected"):
    Paper.button(key,"",Paper.HEAD,1)
    key.add_theme_font_size_override("font_size",17)
   Paper.selection(key,cursor==i,Paper.HONEY)

 func place(c)->void:
  scale=Vector2.ONE*c.ui_scale()
  position=c.ui_offset()+AREA.position*c.ui_scale()

 func start(c,entry:LineEdit)->void:
  field=entry
  held=-1;page=0;shift=false
  place(c)
  show_keys()

 func _draw():
  Paper.card(self,Rect2(Vector2.ZERO,size).grow(15),Paper.CREAM,23)

 # Match native typing when the suggested trip name is selected.
 func press(i:int):
  if (i<33 or i==35 or i==36) and field.has_selection():
   var begin:=field.get_selection_from_column()
   var end:=field.get_selection_to_column()
   field.deselect()
   field.delete_text(begin,end)
   field.caret_column=begin
   if i==36:return
  super(i)

 func navigate(dir:String,accept:bool)->void:
  if accept:press(cursor);return
  var action:String={"Chart":"ui_up","Power":"ui_down","Contacts":"ui_left","Ship":"ui_right"}.get(dir,"")
  if action=="":return
  var event:=InputEventAction.new()
  event.action=action;event.pressed=true
  handle(event)

 func at_point(p:Vector2)->int:
  for i in get_child_count():
   var key:=get_child(i) as Button
   if key and key.get_rect().has_point(p-AREA.position):return i
  return -1

 # Back is a key of the same modal editor. A little drift is still a
 # click, a drag, second touch or cancelled release cannot dismiss it.
 func pointer(c,e:InputEvent,back:Rect2)->void:
  var p:Vector2=c.to_ui(e.position)
  var close:=get_child_count()
  var key:=close if back.has_point(p) else at_point(p)
  var finger:=Vector2i(e.device,e.index if e is InputEventScreenTouch or e is InputEventScreenDrag else -1)
  if e is InputEventScreenTouch or e is InputEventMouseButton:
   if e is InputEventMouseButton and e.button_index!=MOUSE_BUTTON_LEFT:return
   if e.pressed:
    if held>=0:held=-1;return
    source=finger;origin=p;held=key
   elif source==finger:
    var same:=held>=0 and held==key and origin.distance_to(p)<14.
    held=-1
    if same and not e.canceled:
     if key==close:c.finish_typing();return
     press(key)
  elif finger==source and origin.distance_to(p)>=14.:held=-1
  if key>=0 and key!=close and key!=cursor:cursor=key;refresh()
