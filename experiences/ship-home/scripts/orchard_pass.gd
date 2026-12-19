# SPDX-License-Identifier: GPL-3.0-or-later
extends "office_strip.gd"
## Sella's passage, travel choices and the clues already found by the pilot.
func present():
 display(497,94,Vector2(85,276))

func card(row:Dictionary)->Array:
 var tone:Color=S.GOLD if row.get("goal",-1)>=0 else LEAF
 return [row.symbol,tone,row.name,row.measure]

func _draw():
 if not visible or pc.page!=pc.THROUGH or pc.items.is_empty():return
 ribbon()
 var r:Dictionary=pc.items[pc.index]
 var mem:Dictionary=pc.ship.flight.avionics.world.Ticket.journey(pc.ship.flight.avionics.world)
 box(Rect2(42,96,1194,376),WELL,S.LINE,18)
 box(Rect2(727,96,509,376),FACE,S.LINE,18)
 for y in [96,472]:draw_circle(Vector2(727,y),14,S.BG)
 draw_dashed_line(Vector2(727,116),Vector2(727,452),S.MUTED,2.,7.)
 badge(Vector2(111,160),r.symbol,LEAF,32)
 strong(Vector2(168,153),r.name,515,29,S.INK)
 text(Vector2(169,188),r.measure,514,20,S.GOLD)
 var start:=340 if has_chart else 235
 prose(Rect2(86,start,592,450-start),r.body,21,S.INK)
 text(Vector2(763,146),"PASSAGE   /   ECHO ORCHARD",420,18,LEAF)
 var milestones:=[["met","Meet Sella","chat"],["boarded","Cross to Glass Atoll","ship"],["arrived","Deliver the saplings","island"]]
 for i in 3:
  var m:Array=milestones[i]
  var complete:bool=m[0] in mem or (i==1 and "arranged" in mem)
  var p:=Vector2(790,207+i*63)
  if i<2:draw_line(p,p+Vector2(0,63),S.LINE,3.)
  badge(p,"assigned" if complete else m[2],LEAF if complete else S.MUTED,21)
  text(p+Vector2(42,7),"Travel by courier" if i==1 and "arranged" in mem else m[1],321,21,LEAF if complete else S.INK)
 text(Vector2(768,416),"CLUES",100,16,S.MUTED)
 var i:=0
 for key in pc.PassageDesk.T.CLUES:
  var c:=Vector2(895+i*85,409)
  badge(c,"assigned" if key in mem else "search",S.GOLD if key in mem else S.MUTED,20)
  i+=1
