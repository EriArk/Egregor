# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
## One diagram for the cabin computer and yard. Module order and prices come
## from the existing yard catalogue. No buying or fitting happens here.
const Parts=preload("yard_catalog.gd")
const Salvage=preload("salvage_plate.gd")
var pc
var slots:Array[Rect2]=[]
var supplies:Array[Control]=[]
var selected:=""
var installed:=false
var kit:=false

func setup(owner_pc):
 pc=owner_pc
 for i in Parts.KITS.size():
  var r:=Rect2(43 if i<3 else 916,174+(i%3)*91,320,81)
  slots.append(r)
  hit(r,Parts.FITTINGS[Parts.KITS[i]].name,choose_slot.bind(i))
 hide()

func choose_slot(i:int):
 pc.select(i)

func present():
 selected=pc.items[pc.index].id
 installed=selected in pc.ship.flight.avionics.installed
 kit=pc.workshop.units("upgrade",selected)>0
 pc.action.position=Vector2(920,540);pc.action.size=Vector2(302,52)
 pc.parts_button.position=Vector2(920,479);pc.parts_button.size=Vector2(302,50)
 pc.notice.size.x=1188
 for art in supplies:remove_child(art);art.queue_free()
 supplies.clear()
 if not installed and not kit:
  var parts:Dictionary=Parts.FITTINGS[selected].parts
  var step:float=848./parts.size()
  for sku in parts:
   var art:=Salvage.new(sku);add_child(art)
   art.position=Vector2(65+step*supplies.size(),512);art.size=Vector2(68,68)
   supplies.append(art)
 queue_redraw()

func _draw():
 if selected.is_empty() or pc.page!=2:return
 draw_layout(pc.items,pc.index,pc.ship_art.texture)
 var item:Dictionary=Parts.FITTINGS[selected]
 var tint:=S.AQUA if installed else S.GOLD
 var model:String=pc.Ships.Fleet.MODELS[pc.ship.store.model].title
 box(Rect2(43,455,1193,149),Color("102936"),S.LINE,14)
 S.Icons.draw(self,item.icon,Vector2(86,487),26,tint)
 text(Vector2(111,494),item.effect,784,22,S.INK)
 if installed or kit:
  S.Icons.draw(self,"assigned" if installed else "modules",Vector2(86,556),31,S.AQUA)
  text(Vector2(112,563),"Installed on "+model if installed else "Install using one kit from your inventory.",769,22,S.AQUA)
  return
 var step:float=848./item.parts.size()
 var n:=0
 for sku in item.parts:
  var x:=138+step*n
  var have:int=pc.ship.store.drift.stock.get(sku,0)
  var need:int=item.parts[sku]
  text(Vector2(x,541),Parts.NAMES[sku],step-91,19,S.INK)
  text(Vector2(x,570),"%d / %d"%[have,need],64,18,S.AQUA if have>=need else S.GOLD)
  text(Vector2(x+64,570),Parts.source(sku),step-153,16,S.MUTED)
  n+=1

func draw_layout(states:Array,focus:int,hull:Texture2D):
 var c:=Vector2(640,306)
 dots(Rect2(389,180,510,250),ICE)
 for radius in [112,133]:
  draw_arc(c,radius,0,TAU,112,Color(ICE,.13),1,true)
 for i in 48:
  var d:=Vector2.UP.rotated(i*TAU/48.)
  draw_line(c+d*133,c+d*(125 if i%4==0 else 130),Color(ICE,.32),1.3,true)
 var ratio:=minf(392./hull.get_width(),190./hull.get_height())
 var dim:=hull.get_size()*ratio
 draw_texture_rect(hull,Rect2(c-dim*.5,dim),false)
 var model:String=pc.Ships.Fleet.MODELS[pc.ship.store.model].title
 center(Vector2(640,190),model,345,20,S.INK)
 var fitted:=0
 for i in slots.size():
  var r:=slots[i]
  var state:Dictionary=states[i]
  var active:bool=focus==i
  var fitted_here:bool=state.id in pc.ship.flight.avionics.installed
  if fitted_here:fitted+=1
  var tone:=S.GOLD if active else (S.AQUA if fitted_here else ICE)
  var side:=-1 if i<3 else 1
  var dy:=(i%3)-1
  var y:=r.get_center().y
  var path:=PackedVector2Array([Vector2(640+side*277,y),Vector2(640+side*222,y),c+Vector2(175*side,dy*45),c+Vector2((165-absf(dy)*51)*side,dy*45)])
  lead(path,tone if active else S.LINE,active)
  box(r,S.SELECTED if active else FACE,tone if active else S.LINE,13,2 if active else 1)
  var badge:=r.position+Vector2(39,40)
  draw_circle(badge,25,Color(tone,.10))
  S.Icons.draw(self,state.symbol,badge,29,tone)
  text(r.position+Vector2(79,34),state.name,230,21,S.INK)
  if fitted_here:S.Icons.draw(self,"assigned",r.position+Vector2(89,55),19,S.AQUA)
  text(r.position+Vector2(104 if fitted_here else 79,62),state.measure,210,18,S.AQUA if fitted_here else tone)
 center(Vector2(640,433),"%d / %d   fitted"%[fitted,slots.size()],190,17,S.AQUA)
