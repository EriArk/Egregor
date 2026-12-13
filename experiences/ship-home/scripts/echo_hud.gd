# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("res://addons/avatar/deck_ui.gd")
const FX=preload("res://scripts/echo_fx.gd")
const EDGE:=Color("07162bec")
var home
var rift
var camera:Camera3D
var last_view:=Transform3D.IDENTITY
var idle:=false

func configure(scene,layer:CanvasLayer) -> void:
 home=scene;rift=home.echoes;camera=home.walker.camera
 mouse_filter=MOUSE_FILTER_IGNORE
 layer.add_child(self);set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 hide()

func refresh() -> void:
 visible=home.kit.available() and (rift.gate!=null or rift.hurt_flash>0 or rift.moves.chain>0)
 if not visible:
  idle=false;return
 var still:bool=not rift.started and rift.hurt_flash<=0 and rift.moves.chain==0 and rift.rest<=0 and not home.foot.visible and home.kit.slot not in [1,2]
 if still and idle and last_view==camera.global_transform:return
 idle=still;last_view=camera.global_transform
 queue_redraw()

func label(at:Vector2,msg:String,tone:Color,px:=18) -> void:
 var font:=ThemeDB.fallback_font
 var point:=at-Vector2(ceilf(font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x/2.),0)
 draw_string_outline(font,point,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px,4,EDGE)
 draw_string(font,point,msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

func mark(at:Vector2,tone:Color) -> void:
 var path:=PackedVector2Array([at+Vector2(0,-9),at+Vector2(7,0),at+Vector2(0,9),at+Vector2(-7,0),at+Vector2(0,-9)])
 draw_polyline(path,EDGE,5,true);draw_polyline(path,tone,2.4,true)

func point_to(world:Vector3,color:Color) -> Vector2:
 var p:=camera.to_local(world)
 var center:=size*.5
 var view:=Rect2(Vector2(68,110),size-Vector2(136,228))
 var point:=camera.unproject_position(world) if p.z<-.05 else Vector2.INF
 if view.has_point(point):return point
 var dir:=Vector2(p.x,-p.y) if p.z<0 else Vector2(-1 if p.x<0 else 1,0)
 dir=dir.normalized()
 var edge:=center+dir*minf(view.size.x*.5/maxf(.001,absf(dir.x)),view.size.y*.5/maxf(.001,absf(dir.y)))
 var arrow:=PackedVector2Array([edge-dir.rotated(.72)*13,edge,edge-dir.rotated(-.72)*13])
 draw_polyline(arrow,EDGE,6,true);draw_polyline(arrow,color,3,true)
 return Vector2.INF

func _draw() -> void:
 var center:=size*.5
 if rift.hurt_flash>0:
  for side in [-1,1]:
   draw_arc(center,82.,side*PI*.5-.63,side*PI*.5+.63,26,Color(FX.HOT,rift.hurt_flash*3.4),5,true)
 if rift.hit_flash>0:
  for i in 4:
   var direction:=Vector2.UP.rotated(i*PI/2+PI/4)
   draw_line(center+direction*17,center+direction*25,FX.GOLD,3,true)
 if rift.moves.chain>0:label(center+Vector2(-65,6),"×%d"%rift.moves.chain,FX.GOLD,23)
 if not rift.gate:return
 if not rift.started:
  if rift.rest>0 or home.kit.slot in [1,2] or home.foot.visible:return
  var distance:float=home.walker.global_position.distance_to(rift.global_position)
  if distance<3.6 or distance>68:return
  var here:=point_to(rift.global_position+Vector3.UP*2.63,FX.VIOLET)
  if here.is_finite():
   mark(here,FX.VIOLET);label(here-Vector2(0,16),"Echo rift  %d m"%roundi(distance),FX.VIOLET,16)
  return
 var corner:=Vector2(115,115)
 mark(corner-Vector2(80,6),FX.VIOLET)
 label(corner,"Echo rift   %d / 2"%rift.wave,Deck.INK,19)
 if rift.intermission>0:
  label(Vector2(center.x,115),"Warden incoming",FX.GOLD,21)
 if not home.foot.visible:
  if home.prompts.gamepad:
   Deck.Icons.pad_button(self,home.prompts.button_name(JOY_BUTTON_B),corner+Vector2(-76,25),FX.GOLD,EDGE)
   label(corner+Vector2(-27,31),"Strike",Deck.INK,16)
   var ability:int=home.foot.ability
   var spell:String=home.foot.POWERS[ability]
   var wait:float=rift.moves.cooldowns.get(&"arc" if ability==2 else &"frost",0.) if ability>=2 else 0.
   if wait>0:spell+="  %.1f"%wait
   label(corner+Vector2(85,31),home.prompts.button_name(JOY_BUTTON_RIGHT_SHOULDER)+"  "+spell,FX.ICE,16)
  else:label(corner+Vector2(35,29),"B  Strike    3  Arc    4  Frost",FX.ICE,16)
 var threat:=INF
 for foe in rift.foes:
  if foe.warning_left>0:
   var delta:Vector3=home.walker.global_position-foe.warning.global_position
   if Vector2(delta.x,delta.z).length()<rift.BLAST and delta.y<.66:
    threat=minf(threat,foe.warning_left)
  var tone:Color=FX.ICE if foe.state.frozen>0 else (FX.VIOLET if foe.state.marked>0 else FX.HOT)
  var at:=point_to(foe.visual.global_position+Vector3.UP*(1.1 if foe.elder else .83),tone)
  if not at.is_finite():continue
  var strength:float=foe.pools.health/foe.pools.max_health
  draw_rect(Rect2(at-Vector2(42,3),Vector2(84,8)),EDGE)
  draw_rect(Rect2(at-Vector2(40,1),Vector2(80*strength,4)),tone)
  if foe.pools.shield>0:draw_rect(Rect2(at-Vector2(40,4),Vector2(80*foe.pools.shield/foe.pools.max_shield,3)),FX.ICE)
  if foe.warning_left>0:
   draw_arc(at+Vector2(58,0),9,-PI*.5,TAU*(1.-foe.warning_left/rift.WARNING_TIME)-PI*.5,22,FX.GOLD,3,true)
  var text:="Frozen" if foe.state.frozen>0 else ("Resonant" if foe.state.marked>0 else ("Warden" if foe.elder else "Wisp"))
  label(at-Vector2(0,9),text,Deck.INK,16)
  if foe.hurt>0:label(at+Vector2(50,-28-(.54-foe.hurt)*54),str(foe.amount),FX.GOLD,22)
 if is_finite(threat):
  var time:float=threat/rift.WARNING_TIME
  var at:=center+Vector2(0,86)
  label(at,"Evade",FX.HOT,20)
  draw_line(at+Vector2(-44,9),at+Vector2(44,9),EDGE,6,true)
  draw_line(at+Vector2(-43*time,9),at+Vector2(43*time,9),FX.HOT,3,true)
