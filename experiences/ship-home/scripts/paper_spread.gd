# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A single illustrated page facing a reading page. Both share the normal
## book frame, gutter and insets. Shape the actual translation once on open.
const P=preload("world_paper.gd")
const Flow=preload("conversations/flow.gd")
const Language=preload("game_language.gd")
const WIDE:=640.
var shelf:=P.SHELF
var details:=P.DETAILS
var action:=P.ACTION
var status:Rect2
var prose:Rect2
var paragraph:TextParagraph
var footnote:TextParagraph
var px:=27

func _init(words:String,note:=""):
 # Exchange the page widths first. Give longer prose more space before
 # reducing its type. The very same paragraph is measured and drawn.
 var width:=P.SHELF.size.x-2.*P.INSET
 var bottom:=action.position.y-P.LIST_GAP
 var top:=P.INSPECTOR.position.y+122.
 var font:=P.face(750)
 var locale:=Language.current()
 # A separate instruction should not force the prose down to caption size.
 if not note.is_empty() and words.ends_with("\n\n"+note):
  words=words.trim_suffix("\n\n"+note)
  footnote=Flow.shape(note,P.face(800),19,locale,width)
 while true:
  if footnote:footnote.width=width
  paragraph=Flow.shape(words,font,px,locale,width)
  var height:=paragraph.get_size().y
  if footnote:height+=P.LIST_GAP+footnote.get_size().y
  if height<=bottom-top or px<=14:break
  if width<WIDE:width=WIDE
  else:px-=1
 var shift:=width-P.INSPECTOR.size.x
 shelf.size.x-=shift
 details.position.x-=shift
 details.size.x+=shift
 if footnote:bottom-=P.LIST_GAP+footnote.get_size().y
 prose=Rect2(details.position.x+P.INSET,top,width,bottom-top)
 action.size.x=roundf(width*.45)
 action.position.x=prose.end.x-action.size.x
 status=Rect2(prose.position.x,action.position.y,width-action.size.x-P.LIST_GAP,action.size.y)

func draw_text(c:Control,ink:Color):
 paragraph.draw(c.get_canvas_item(),prose.position,ink)
 if footnote:
  footnote.draw(c.get_canvas_item(),Vector2(prose.position.x,prose.end.y+P.LIST_GAP),ink)

# Short labels can use a second line, including unspaced CJK place names.
static func label(c:Control,r:Rect2,words:String,label_px:int,ink:Color,weight:=900,align:=HORIZONTAL_ALIGNMENT_CENTER):
 var font:=P.face(weight)
 var locale:=Language.current()
 var text:=Flow.shape(words,font,label_px,locale,r.size.x)
 while text.get_size().y>r.size.y and label_px>14:
  label_px-=1
  text=Flow.shape(words,font,label_px,locale,r.size.x)
 text.alignment=align
 text.draw(c.get_canvas_item(),Vector2(r.position.x,r.get_center().y-text.get_size().y*.5).round(),ink)
