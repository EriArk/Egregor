# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## Personal travel has a separate ticket and return leg. Its route strip
## comes directly from the transit desk, including changes of ferry.
var has_map:=false

func present():
 arrange(89,97)
 pc.title.hide();pc.figures.hide();pc.description.hide()
 pc.reference_slide.hide();pc.slide_caption.hide()
 has_map=pc.previews.visible and pc.previews.get_child_count()>0
 pc.detail.visible=has_map
 if has_map:
  pc.detail.position=Vector2(180,319);pc.detail.size=Vector2(598,98)

func symbol(row:Dictionary)->String:
 if row.id=="refund":return "back"
 if row.id=="recall":return "ship"
 if row.has("field_op"):return "scan"
 return row.get("symbol","ticket")

func _draw():
 if not visible or pc.page!=pc.PASSAGE or pc.items.is_empty():return
 chrome()
 for i in buttons.size():
  if not buttons[i].visible:continue
  var r:=buttons[i].get_rect()
  var item:Dictionary=pc.items[first+i]
  var active:bool=first+i==pc.index
  var colour:=S.ROSE if item.id=="refund" else (S.GOLD if item.id=="ticket" else ICE)
  box(r,S.BG.lerp(colour,.18 if active else .05),colour if active else S.LINE,14,2 if active else 1)
  badge(r.position+Vector2(36,48),symbol(item),colour,21)
  strong(r.position+Vector2(69,39),item.name.get_slice("  ·  ",0),r.size.x-78,21,S.INK)
  var status:String=item.measure
  if item.has("fare"):status="%d cr  ·  "%item.fare+status
  text(r.position+Vector2(69,70),status,r.size.x-78,18,colour)
 var row:Dictionary=pc.items[pc.index]
 var tint:=S.ROSE if row.id=="refund" else (S.GOLD if row.id=="ticket" else ICE)
 box(Rect2(42,205,1194,389),WELL,tint,22)
 box(Rect2(923,205,313,389),WELL.lerp(tint,.15),tint,22)
 draw_dashed_line(Vector2(923,229),Vector2(923,570),tint,2,7)
 for y in [205,594]:draw_circle(Vector2(923,y),14,S.BG)
 badge(Vector2(104,265),symbol(row),tint,29)
 strong(Vector2(155,260),row.name,724,30,S.INK)
 text(Vector2(155,292),row.measure,724,21,tint)
 if has_map:
  box(Rect2(75,309,812,112),FACE,S.LINE,14)
 var start:=443 if has_map else 328
 prose(Rect2(82,start,800,571-start),row.body,21,S.INK)
 if row.has("pier"):
  center(Vector2(1079,273),row.vessel,253,25,S.INK)
  center(Vector2(1079,324),"PIER",254,18,tint)
  center(Vector2(1079,402),row.pier,254,75,S.INK)
  draw_dashed_line(Vector2(950,438),Vector2(1207,438),S.LINE,2.,6.)
  center(Vector2(1079,490),"RETURN FARE" if row.has("fare") else "WINDOW SEAT",262,17,tint)
  center(Vector2(1079,545),"%d cr"%row.fare if row.has("fare") else "01",260,36,S.INK)
 else:
  dots(Rect2(955,240,254,321),tint,17)
  draw_circle(Vector2(1080,393),91,WELL)
  draw_circle(Vector2(1080,393),93,tint,false,2.,true)
  S.Icons.draw(self,symbol(row),Vector2(1080,393),91,tint)
