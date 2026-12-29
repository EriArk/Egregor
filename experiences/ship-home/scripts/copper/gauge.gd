# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Analogue repeater for the drive. The fixed graduations count from one at
## the top. Different values for needle and brake make movement readable.
const Lever=preload("transmission.gd")
const L=preload("ledger.gd")
const Paper=preload("res://scripts/world_paper.gd")
const Sheet=preload("../fares/choice_sheet.gd")
const FACE:=Vector2(178,535)
const RADIUS:=92.
# Negative panel IDs do not collide with reply rows or the dialogue plaque.
const HIT:=-20
const HIT_RADIUS:=34.
const CHIP:=Rect2(24.,398.,700.,277.)
const IRIS:=Color("203f4b")
const DANGER:=Color("ffac89")
const MOSS:=Color("132939")

static func ruled(net:L.Net)->String:
 return L.t("From %d, move %d clockwise")%[net.datum+1,net.depth] if net.turn==1 else L.t("From %d, move %d counterclockwise")%[net.datum+1,net.depth]

static func heading(value:float)->Vector2:
 return Vector2.UP.rotated(TAU*value/8.)

static func button(at:Vector2)->int:
 if not at.is_finite():return -1
 for i in 8:
  if at.distance_squared_to(FACE+heading(i)*RADIUS)<=HIT_RADIUS*HIT_RADIUS:return HIT-i
 return -1

static func draw(p,rig:Lever,net:L.Net,destination:=-1)->void:
 if rig.state==Lever.IDLE:return
 var warning:=rig.feedback>0.
 var ink:Color=DANGER if warning else p.GOLD
 # The physical scale keeps its luminous graduations and brake colours.
 # Only the surrounding book and its instructions use daylight ink.
 Paper.card(p,CHIP)
 p.draw_circle(FACE,RADIUS+35.,Paper.RULE,true,-1.,true)
 p.draw_circle(FACE,RADIUS+32.,Paper.SUN,true,-1.,true)
 p.draw_circle(FACE,RADIUS+30.,IRIS,true)
 p.draw_arc(FACE,RADIUS+29.,-PI,PI,72,ink,2.,true)
 p.draw_circle(FACE,RADIUS-24.,MOSS,true)
 for i in 32:
  var ray:=heading(i*.25)
  p.draw_line(FACE+ray*58.,FACE+ray*(69. if i%4==0 else 63.),ink if i%4==0 else p.ICE,1.7,true)
 for i in 8:
  var c:=FACE+heading(i)*RADIUS
  var selected:=i==rig.notch and rig.state!=Lever.TURNING
  if rig.state==Lever.READY and p.hover==HIT-i:
   p.draw_circle(c,27.,p.IVORY,false,3.5 if p.held==HIT-i else 1.8,true)
  if destination==i:p.draw_arc(c,24.,0.,TAU,48,p.GOLD,2.4,true)
  if selected:p.draw_circle(c,18.,ink,true)
  elif i==net.datum:p.draw_circle(c,18.,p.ICE,false,2.4,true)
  Sheet.words(p,Rect2(c-Vector2(16.,16.),Vector2(32.,32.)),str(i+1),23,Paper.DARK if selected else Paper.CREAM,900,HORIZONTAL_ALIGNMENT_CENTER)
 var arm:=heading(rig.wheel)
 p.draw_colored_polygon(PackedVector2Array([FACE+arm*71.,FACE+arm.orthogonal()*6.,FACE-arm*17.,FACE-arm.orthogonal()*6.]),ink)
 p.draw_circle(FACE,10.,ink,true)
 p.draw_circle(FACE,5.,MOSS,true)
 p.draw_dashed_line(Vector2(320.,424.),Vector2(320.,649.),Paper.RULE,1.5,5.)
 Sheet.words(p,Rect2(340.,412.,360.,42.),L.t("Water level book"),22,Paper.HEAD)
 Sheet.words(p,Rect2(340.,455.,360.,70.),ruled(net),23,Paper.DARK)
 var copy:=L.t("Notch %d")%(rig.notch+1)
 if warning:copy=L.t("The pins do not line up.")
 elif rig.state==Lever.COASTING:copy=L.t("Braking")
 elif rig.state==Lever.TURNING:copy=L.t("Turning")
 elif rig.state==Lever.CANCELLING:copy=L.t("Resetting")
 elif rig.state==Lever.RELEASING:copy=L.t("Opening the intake")
 var status:=Rect2(338.,534.,366.,58.)
 Paper.pill(p,status,Paper.PEACH if warning else Paper.SOFT)
 Sheet.words(p,status.grow_individual(-14.,0.,-14.,0.),copy,23,Paper.DARK if warning else Paper.HEAD,900,HORIZONTAL_ALIGNMENT_CENTER)
 Sheet.words(p,Rect2(340.,601.,360.,58.),L.t("One turn has eight notches."),20,Paper.DARK,800)
