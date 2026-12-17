# SPDX-License-Identifier: GPL-3.0-or-later
extends "captain_strip.gd"
## Letters and their replies share the same envelope and a local postmark.
const PAPER=Color("f3e6c6")
const PEN=Color("233840")
const SEAL=Color("aa4b39")
const POST=preload("personal_post.gd")
const TINT=[Color("9cddcf"),Color("f4cc87"),Color("a6cff4"),Color("c8c4ed"),Color("ebb6a4")]
var sender:=""
var origin:=""
var target:=""
var part:=-1
var keepsake:=""

func present():
 var row:Dictionary=pc.items[pc.index]
 arrange(91,118)
 pc.detail.hide()
 sender="";origin="";target="";part=-1;keepsake=""
 var key:String=row.key if pc.page==pc.LETTERS else pc.letter_key
 var book=pc.ship.flight.avionics.world.record
 if key=="" or pc.ship.crew.bridge.guest or not POST.ready(book,key):return
 var tale:=POST.story(book.post,key)
 var state:Dictionary=book.post.get(key,{})
 sender=tale[1];origin=POST.place(tale[2]);target=POST.place(POST.destination(tale,state))
 part=state.get("step",0)
 if row.choice>=0:target=POST.place(tale[6+int(row.choice)][2])
 elif part==0 and row.letter=="answer":target=POST.place(tale[4])
 if part>=3:keepsake=tale[6+int(state.path)][4]

func fold(p:Vector2,ink:Color):
 box(Rect2(p-Vector2(26,17),Vector2(52,35)),ink,ink,4)
 for dy in [-16,16]:
  draw_polyline(PackedVector2Array([p+Vector2(-25,dy),p,p+Vector2(25,dy)]),WELL,2.,true)
 draw_circle(p,6,SEAL,true,-1,true)

func _draw():
 if not visible or pc.page not in [pc.LETTERS,pc.REPLY] or pc.items.is_empty():return
 chrome()
 var inbox:bool=pc.page==pc.LETTERS
 for i in buttons.size():
  if not buttons[i].visible:continue
  var r:=buttons[i].get_rect()
  var item:Dictionary=pc.items[first+i]
  var active:bool=pc.index==first+i
  var tone:Color=TINT[item.get("rank",0)] if inbox else (S.GOLD if item.choice>=0 else ICE)
  var p:=r.position
  box(r,FACE.lerp(tone,.17 if active else .012),tone if active else S.LINE,12,2 if active else 1)
  if inbox:fold(p+Vector2(47,42),tone)
  else:badge(p+Vector2(47,42),"chat" if item.choice<0 else "course",tone)
  var label:String=item.name.get_slice("  ·  ",1) if inbox and item.has("rank") else item.name
  var state:String=item.name.get_slice("  ·  ",0) if inbox else ("Reply "+str(item.choice+1) if item.choice>=0 else ("Archive" if item.letter=="" else "Letter"))
  text(p+Vector2(91,34),state.to_upper(),r.size.x-103,16,tone)
  strong(p+Vector2(91,63),label,r.size.x-103,22,S.INK)
  text(p+Vector2(22,99),item.measure,r.size.x-38,18,S.MUTED)
  if active:box(Rect2(r.get_center().x-40,r.end.y-5,80,5),tone,tone,2)
 var row:Dictionary=pc.items[pc.index]
 var face:=Rect2(48,236,846,349)
 box(face.grow(4),Color("8f775b"),WELL,12)
 box(face,PAPER,Color("fff5e2"),10,2)
 for i in 20:
  var x:=64+i*41
  draw_line(Vector2(x,244),Vector2(x+22,244),SEAL if i%2==0 else Color("467481"),5.)
 var title:String=row.name.get_slice("  ·  ",1) if inbox and row.has("rank") else row.name
 strong(Vector2(82,300),title,659,30,PEN)
 text(Vector2(83,334),row.measure,662,21,SEAL)
 draw_line(Vector2(81,357),Vector2(852,357),Color(PEN,.23),1.5)
 var stamp:=Vector2(815,301)
 for r in [33,38]:draw_circle(stamp,r,SEAL,false,1.7,true)
 S.Icons.draw(self,"ship" if part<4 else "assigned",stamp,39,SEAL)
 for j in 3:draw_line(stamp+Vector2(-60,5+j*5),stamp+Vector2(-26,2+j*5),SEAL,1.3,true)
 prose(Rect2(82,376,766,179),row.body,23,PEN)
 box(Rect2(917,232,318,357),FACE,S.LINE,16)
 if part<0:
  center(Vector2(1076,419),"Private correspondence",280,21,S.MUTED);return
 var seal:=Vector2(1076,302)
 for n in 21:draw_circle(seal+Vector2.from_angle(n*TAU/21)*40,7,SEAL)
 draw_circle(seal,41,SEAL)
 draw_circle(seal,37,PAPER,false,1.4,true)
 center(seal+Vector2(0,12),sender.left(1),65,35,PAPER)
 center(Vector2(1076,386),sender,289,24,S.INK)
 center(Vector2(1076,417),origin,281,18,S.MUTED)
 for i in 4:
  var x:=959+i*61
  box(Rect2(x,443,52,6),S.AQUA if i<part else S.LINE,Color.TRANSPARENT,3,0)
 center(Vector2(1076,497),"KEEPSAKE" if keepsake!="" else "NEXT PORT",274,16,S.GOLD)
 center(Vector2(1076,540),keepsake if keepsake!="" else target,275,24,S.INK)
