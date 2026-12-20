# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The directory keeps its own tree selection. Only complete text lines
## scroll inside this card, independently of the action below it.
const L=preload("game_language.gd")
const Symbols=preload("bridge_symbols.gd")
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

static func font()->Font:return L.font_for(L.current())

# Fit captions inside a known column. The same font is used for measuring
# and drawing, including the game's CJK fallback on handhelds.
static func label(c,at:Vector2,text:String,ink:Color,px:int,width:float,align:=HORIZONTAL_ALIGNMENT_LEFT)->void:
 var face:=font()
 while px>13 and face.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:px-=1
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
  var paragraph:=TextParagraph.new()
  paragraph.width=BODY.size.x-inset-space
  paragraph.break_flags=TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
  paragraph.add_string(item.text,face,item.px)
  for i in paragraph.get_line_count():
   var span:=paragraph.get_line_range(i)
   var text:String=item.text.substr(span.x,span.y-span.x).strip_edges()
   var extent:=paragraph.get_line_size(i)
   lines.append({"text":text,"height":ceilf(extent.y)+2.,"ascent":paragraph.get_line_ascent(i),
    "width":paragraph.width,"inset":inset,"ink":item.ink,"px":item.px,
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
  c.draw_rect(Rect2(BODY.end.x+16,BODY.position.y,3,BODY.size.y),c.BORDER)
  c.draw_rect(Rect2(BODY.end.x+16,BODY.position.y+first*step,3,BODY.size.y-limit*step),tint)
