# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## The chart comes from ArtelDesk, the same object that quotes and executes
## work. Shortcuts are selectors, including when the business has no staff.
const SHORTCUTS:=["hand","pilot","cap","history"]
var links:Array[Button]=[]
var indices:Array[int]=[]

func setup(computer):
 super.setup(computer)
 for i in SHORTCUTS.size():
  links.append(hit(Rect2(42+i*302,88,288,89),SHORTCUTS[i],jump.bind(i)))

func jump(i:int):
 if indices[i]>=0:pc.select(indices[i])

func present():
 display(493,97,Vector2(596,334))
 indices.clear()
 for i in links.size():
  var j:int=pc.items.find_custom(func(r):return r.id==SHORTCUTS[i])
  indices.append(j)
  links[i].visible=j>=0
  if j>=0:links[i].accessibility_name=pc.items[j].name

func section(id:String)->int:
 if id in ["hand","pilot"]:return 1
 if id in ["Deposit","Withdraw","cap","history"]:return 2
 return 0

func cycle(direction:int):
 var group:=section(pc.items[pc.index].id)
 for i in range(1,4):
  var target:=posmod(group+i*direction,3)
  var slot:int=pc.items.find_custom(func(r):return section(r.id)==target)
  if slot>=0:pc.select(slot);return

func card(row:Dictionary)->Array:
 var tint:Color=[S.AQUA,S.LILAC,S.GOLD][section(row.id)]
 var label:String=row.name
 var detail:String=row.measure
 var key:String=row.id.get_slice("/",0)
 if row.data.has("mark"):tint=pc.Business.TONES[row.data.mark]
 if key in ["self","staff","supply"]:
  label=pc.Business.name_at(row.data.dest)
  detail={"self":"Self","staff":"Staff","supply":"Repeat"}[key]+"   ·   %d cr"%row.data.pay
  if key=="supply":detail="Repeat   ·   %d cr net"%(row.data.pay-row.data.ceiling)
 elif key in ["Deposit","Withdraw","cap"]:detail="Company funds"
 return [row.symbol,tint,label,detail]

func _draw():
 if not visible or pc.page!=pc.COMPANY or pc.items.is_empty():return
 ribbon()
 var row:Dictionary=pc.items[pc.index]
 var w=pc.ship.flight.avionics.world
 var b:Dictionary=w.company.book
 var ink:Color=card(row)[1]
 if b.is_empty():
  label_box(Rect2(42,88,375,89),"island","Port",pc.latest_label.text,ICE)
  label_box(Rect2(430,88,416,89),"market","Registration","One permanent name",S.GOLD)
  label_box(Rect2(858,88,378,89),"bag","Local wallet","%d credits"%w.captain_credits,S.AQUA)
 else:
  for i in links.size():
   if not links[i].visible:continue
   var r:=links[i].get_rect()
   var selected:bool=pc.index==indices[i]
   var tone:Color=S.LILAC if i<2 else S.GOLD
   box(r,FACE.lerp(tone,.12 if selected else 0.),tone if selected else S.LINE,14,2 if selected else 1)
   var caption:String
   var bottom:String
   if i<2:
    var p:Dictionary=w.company.person(SHORTCUTS[i])
    draw_circle(r.position+Vector2(45,44),34,Color(tone,.16))
    draw_texture_rect(pc.Business.PORTRAITS[p.portrait],Rect2(r.position+Vector2(12,11),Vector2(66,66)),false)
    caption=p.name+"   ·   "+("Packer" if i==0 else "Pilot")
    bottom=("Hired" if b[SHORTCUTS[i]] else "Available to hire")
   else:
    badge(r.position+Vector2(45,44),"tune" if i==2 else "list",tone)
    caption="Order limit" if i==2 else "Business log"
    bottom="%d cr"%b.limit if i==2 else "%d units delivered"%b.sold
   strong(r.position+Vector2(88,39),caption,188,21,S.INK)
   text(r.position+Vector2(88,65),bottom,188,18,tone)
 box(Rect2(42,193,1194,284),WELL,S.LINE,18)
 var width:=490 if has_chart else 1095
 text(Vector2(77,235),["ORDERS","CREW","ACCOUNTS"][section(row.id)] if not b.is_empty() else "WORKROOM CHARTER",width,17,ink)
 strong(Vector2(77,277),row.name,width,29,S.INK)
 text(Vector2(77,313),row.measure,width,21,ink)
 prose(Rect2(77,338,width,120),row.body,20,S.INK)
