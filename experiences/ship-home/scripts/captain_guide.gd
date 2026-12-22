# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("res://addons/avatar/deck_ui.gd")
const FIELD=4
const CONTEXTS=["Walking","Flight","Combat","Interfaces","Field equipment"]
var context:=0
var alternate:=false
var simple:=true
var prompts

func _draw() -> void:
 # Face positions and labels follow the same SDL slots used by the helm.
 var ink:=Deck.INK
 var soft:=Deck.SELECTED
 var gold:=Deck.GOLD
 var outline:=PackedVector2Array([Vector2(103,61),Vector2(136,42),Vector2(200,52),Vector2(264,42),Vector2(297,61),Vector2(321,140),Vector2(307,157),Vector2(282,147),Vector2(252,124),Vector2(148,124),Vector2(118,147),Vector2(93,157),Vector2(79,140)])
 draw_colored_polygon(outline,soft)
 outline.append(outline[0]);draw_polyline(outline,ink,3,true)
 draw_line(Vector2(104,55),Vector2(139,41),gold if alternate else ink,7,true)
 for p in [Vector2(127,77),Vector2(237,108)]:
  draw_circle(p,13,ink,true,-1,true);draw_circle(p,8,soft,true,-1,true)
 draw_line(Vector2(158,95),Vector2(158,119),ink,7);draw_line(Vector2(146,107),Vector2(170,107),ink,7)
 var marks=[Vector2(270,91),Vector2(285,76),Vector2(255,76),Vector2(270,61)]
 for i in 4:
  var p:Vector2=marks[i]
  draw_circle(p,9,gold,true,-1,true)
  draw_string(ThemeDB.fallback_font,p+Vector2(-8,4),prompts.button_name(i),HORIZONTAL_ALIGNMENT_CENTER,16,12,Deck.BG)
 var rows:Array
 var east:String=prompts.button_name(JOY_BUTTON_B)
 var south:String=prompts.button_name(JOY_BUTTON_A)
 var west:String=prompts.button_name(JOY_BUTTON_X)
 var north:String=prompts.button_name(JOY_BUTTON_Y)
 if prompts.bindings:
  var group:=3 if context in [1,2] else 2
  east=prompts.button_name(prompts.bindings.physical(group,JOY_BUTTON_B))
  south=prompts.button_name(prompts.bindings.physical(group,JOY_BUTTON_A))
  west=prompts.button_name(prompts.bindings.physical(group,JOY_BUTTON_X))
  north=prompts.button_name(prompts.bindings.physical(group,JOY_BUTTON_Y))
 var select:String=prompts.button_name(JOY_BUTTON_BACK)
 match context:
  0,FIELD:
   var lb:String=prompts.button_name(JOY_BUTTON_LEFT_SHOULDER)
   var rb:String=prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER)
   if context==FIELD and alternate:
    rows=[lb+" Tap roll · hold slide    "+lb+" + "+south+" Leap",rb+" + "+west+" Shield     "+rb+" + "+south+" Hold jetpack",rb+" + "+north+" Arc     "+rb+" + "+east+" Frost",east+" in air   Comet    L2 Glide","← →   Select power      "+rb+"   Tap to cast"]
   elif alternate:
    rows=[lb+" Tap roll · hold crouch / slide",lb+" + "+south+"   Bullet jump",rb+" + "+west+"   Shield pulse",rb+" + "+south+"   Hold jetpack","← →   Select power     ↑   Mark / hold to clear"]
   else:
    rows=["LS Move · L3 sprint      RS Look",south+(" Jump ×2    " if context==FIELD else " Jump     ")+west+" Use / reload     "+east+" Melee",north+" Tap swap / hold tools    R3 Heavy" if context==FIELD else north+" Hold tools     ↓ Gear / decorate","L2 Aim   R2 Use   ↓ Gear    ↓ + "+north+" Wand" if context==FIELD else "↑ Mark     "+select+" Stations",select+" Local menu     "+rb+" Powers" if context==FIELD else rb+" Powers     "+lb+" Movement"]
  1:rows=["RS ↔   Yaw","L2   Reverse thrust",select+"   Jump / cancel charge",west+"   Lock target",north+"   Cycle weapon"] if alternate else ["LS   Strafe / lift       RS   Pitch / roll","L2   Thrust      R1   Brake      L3   Boost",east+"   Launch / request / land",south+"   Stabilize · hold to stand",select+" Cruise    R3 Scope    "+west+" Next / hold actions"]
  2:rows=[west+"   Acquire / release lock",north+"   Cycle weapon","RS ↔   Yaw",east+"   Intercept inbound"] if alternate else [north+"   Deploy / stow weapons",west+"   Next target / hold actions","R2   Fire current weapon","SYS → Fire control   Mount / defence"]
  _:rows=["LS / D-pad   Navigate",prompts.menu_key(true)+"   Select / use",prompts.menu_key(false)+"   Back","L1 / R1   Station tabs where available"]
 if simple and context in [1,2]:
  if alternate:rows[0 if context==1 else 2]="RS ↔   Roll"
  elif context==1:
   rows[0]="LS   Strafe / lift       RS   Pitch / yaw"
   rows[2]=east+"   Launch / autopilot / jump / land"
 if alternate and context==3:rows=["No alternate layer in this context"]
 for i in rows.size():
  var hint:String=rows[i].replace("L2",prompts.trigger(true)).replace("R2",prompts.trigger(false))
  if prompts.bindings and context in [1,2]:
   hint=hint.replace("L3",prompts.button_name(prompts.bindings.physical(3,JOY_BUTTON_LEFT_STICK))).replace("R3",prompts.button_name(prompts.bindings.physical(3,JOY_BUTTON_RIGHT_STICK)))
  hint=hint.replace("L1",prompts.button_name(JOY_BUTTON_LEFT_SHOULDER)).replace("R1",prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER))
  var points:=mini(20,floori(20*(size.x-18)/maxf(1,ThemeDB.fallback_font.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)))
  draw_string(ThemeDB.fallback_font,Vector2(9,195+31*i),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,points,ink)
