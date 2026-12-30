# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("res://addons/avatar/deck_ui.gd")
const FX=preload("res://scripts/echo_fx.gd")
const Lang=preload("res://scripts/game_language.gd")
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

# Leave the compass and tally on the left and the suit gauges on the
# right. Move the actual touch target with the ribbon on narrow screens.
func ribbon_origin(normal:Vector2,screen:Vector2,extent:Vector2)->Vector2:
 if screen.x>=extent.x+688.:
  return Vector2((screen.x-extent.x)*.5,normal.y)
 return Vector2(normal.x,maxf(normal.y,screen.y-extent.y-76.))

func refresh() -> void:
 var trail=home.region_session.shore.campus.guide(home.island_trail())
 var guiding:bool=trail!=null and trail.destination>=0
 var team=home.crew.bridge.field.active()
 visible=home.kit.available() and (team or guiding or rift.on_crown() or rift.gate!=null or rift.hurt_flash>0 or rift.moves.chain>0)
 if not visible:
  idle=false;return
 var still:bool=not team and not guiding and not rift.on_crown() and not rift.started and rift.hurt_flash<=0 and rift.moves.chain==0 and rift.rest<=0 and not home.foot.visible and home.kit.slot not in [1,2]
 if still and idle and last_view==camera.global_transform:return
 idle=still;last_view=camera.global_transform
 queue_redraw()

func label(at:Vector2,msg:String,tone:Color,px:=18) -> void:
 var font:=Lang.font_for(Lang.current())
 # Keep the marker in world space. Only the text moves at the frame edge.
 var width:=ceilf(font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
 var x:=clampf(at.x-ceilf(width*.5),12.,maxf(12.,size.x-12.-width))
 var point:=Vector2(x,clampf(at.y,px+6.,maxf(px+6.,size.y-9.)))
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
 home.crew.bridge.field.draw(self)
 var center:=size*.5
 if rift.hurt_flash>0:
  for side in [-1,1]:
   draw_arc(center,82.,side*PI*.5-.63,side*PI*.5+.63,26,Color(FX.HOT,rift.hurt_flash*3.4),5,true)
 if rift.hit_flash>0:
  for i in 4:
   var direction:=Vector2.UP.rotated(i*PI/2+PI/4)
   draw_line(center+direction*17,center+direction*25,FX.GOLD,3,true)
 if rift.moves.chain>0:label(center+Vector2(-65,6),"×%d"%rift.moves.chain,FX.GOLD,23)
 if rift.on_crown():
  draw_crown()
  threats(center)
  return
 var trail=home.region_session.shore.campus.guide(home.island_trail())
 if trail and trail.destination>=0 and trail.next_step.is_finite() and not (home.kit.slot==1 and home.kit.held):
  var at:=point_to(trail.frame.to_global(trail.next_step+Vector3.UP*.57),FX.GOLD)
  if at.is_finite():
   mark(at,FX.GOLD)
   # The course already has a verb and landmark in its own ribbon.
   # A building label here can hide the actual handle or face.
   if not trail.guiding_course():
    label(at-Vector2(0,17),Lang.t("%s  %d m","crown-watch")%[trail.nodes[trail.destination].name,ceili(trail.remaining)],FX.GOLD,16)
 if not rift.gate:return
 if rift.watch.draw(self,rift):
  threats(center)
  return
 if not rift.started:
  if rift.rest>0 or home.kit.slot in [1,2] or home.foot.visible:return
  var distance:float=home.walker.global_position.distance_to(rift.global_position)
  if home.flight.market and home.flight.market.on_foot and distance>14:return
  if distance<3.6 or distance>68:return
  var here:=point_to(rift.global_position+Vector3.UP*2.63,FX.VIOLET)
  if here.is_finite():
   mark(here,FX.VIOLET);label(here-Vector2(0,16),Lang.t("%s  %d m","crown-watch")%[Lang.t("Echo rift","crown-watch"),roundi(distance)],FX.VIOLET,16)
  return
 var corner:=Vector2(115,115)
 mark(corner-Vector2(80,6),FX.VIOLET)
 var together:bool=rift.shared() and rift.link().actors.size()>1
 var title:=Lang.t("Co-op rift" if together else "Echo rift","crown-watch")+"   %d / 2"%rift.wave
 label(corner,title,Deck.INK,19)
 if rift.intermission>0:
  label(Vector2(center.x,115),Lang.t("Warden incoming","crown-watch"),FX.GOLD,21)
 if not home.foot.visible:
  var spells:bool=home.foot.can_cast()
  var strike:=Lang.t("Strike","school-range")
  var mapping=home.desktop_input
  if home.prompts.gamepad:
   var attack:int=mapping.physical(2,JOY_BUTTON_B) if mapping else JOY_BUTTON_B
   Deck.Icons.pad_button(self,home.prompts.button_name(attack),corner+Vector2(-76,25),FX.GOLD,EDGE)
   label(corner+Vector2(-27,31),strike,Deck.INK,16)
   var ability:int=home.foot.ability
   if ability>=2 and not spells:ability=0
   var spell:String=Lang.t(home.foot.POWERS[ability],"school-range") if ability>=2 else Lang.t("Shield","controls")
   var wait:float=rift.moves.cooldowns.get(&"arc" if ability==2 else &"frost",0.) if ability>=2 else 0.
   if wait>0:spell+="  %.1f"%wait
   var shoulder:int=mapping.physical(2,JOY_BUTTON_RIGHT_SHOULDER) if mapping else JOY_BUTTON_RIGHT_SHOULDER
   label(corner+Vector2(85,31),home.prompts.button_name(shoulder)+"  "+spell,FX.ICE,16)
  elif not home.prompts.touch:
   var line:String=(mapping.caption(0,18) if mapping else "B")+"  "+strike
   if spells:
    line+="    "+(mapping.caption(0,21) if mapping else "3")+"  "+Lang.t("Arc","school-range")
    line+="    "+(mapping.caption(0,22) if mapping else "4")+"  "+Lang.t("Frost","school-range")
   label(corner+Vector2(35,29),line,FX.ICE,16)
 threats(center)

func threats(center:Vector2) -> void:
 var threat:=INF
 for foe in rift.foes:
  if rift.on_crown():
   var distance:float=foe.visual.global_position.distance_to(home.walker.global_position)
   if distance>30. or (foe.bud and distance>10.):continue
   if camera.is_position_behind(foe.visual.global_position):continue
  if foe.warning_left>0:
   var delta:Vector3=home.walker.global_position-foe.warning.global_position
   if Vector2(delta.x,delta.z).length()<rift.BLAST and delta.y<.66:
    threat=minf(threat,foe.warning_left)
  var tone:Color=FX.ICE if foe.state.frozen>0 else (FX.VIOLET if foe.state.marked>0 else FX.HOT)
  if foe.bud:tone=FX.GOLD
  var at:=point_to(foe.visual.global_position+Vector3.UP*(2.5 if foe.bud else (1.1 if foe.elder else .83)),tone)
  if not at.is_finite():continue
  # Keep the sight, contact, and reticle in world space. Skip a floating
  # tag behind the radar or yield tally. Incoming attacks are still timed.
  if rift.on_crown() and at.x<403. and at.y<(252. if home.store.bloom_pack.max()>0 and at.x<280. else 207.):continue
  var strength:float=foe.pools.health/foe.pools.max_health
  draw_rect(Rect2(at-Vector2(42,3),Vector2(84,8)),EDGE)
  draw_rect(Rect2(at-Vector2(40,1),Vector2(80*strength,4)),tone)
  if foe.pools.shield>0:draw_rect(Rect2(at-Vector2(40,4),Vector2(80*foe.pools.shield/foe.pools.max_shield,3)),FX.ICE)
  if foe.warning_left>0:
   draw_arc(at+Vector2(58,0),9,-PI*.5,TAU*(1.-foe.warning_left/rift.WARNING_TIME)-PI*.5,22,FX.GOLD,3,true)
  var text:="Frozen" if foe.state.frozen>0 else ("Resonant" if foe.state.marked>0 else ("Warden" if foe.elder else "Wisp"))
  if foe.bud:text="Crack the shell"
  elif rift.on_crown() and text=="Wisp":text="Silkmoth"
  label(at-Vector2(0,9),Lang.t(text,"crown-watch"),Deck.INK,16)
  if foe.hurt>0:label(at+Vector2(50,-28-(.54-foe.hurt)*54),str(foe.amount),FX.GOLD,22)
 if is_finite(threat):
  var time:float=threat/rift.WARNING_TIME
  var at:=center+Vector2(0,86)
  label(at,Lang.t("Evade","helm"),FX.HOT,20)
  draw_line(at+Vector2(-44,9),at+Vector2(44,9),EDGE,6,true)
  draw_line(at+Vector2(-43*time,9),at+Vector2(43*time,9),FX.HOT,3,true)

func rosette(at:Vector2,radius:float,tone:=Color("ff94b2")) -> void:
 draw_circle(at,radius+1.8,EDGE)
 for i in 5:
  var dir:=Vector2.UP.rotated(i*TAU/5.)
  draw_circle(at+dir*radius*.55,radius*.42,tone)
 draw_circle(at,radius*.37,FX.GOLD)

func draw_crown() -> void:
 var g=home.region_session.garden
 var pos:Vector3=rift.to_local(home.walker.global_position)
 var origin:=Vector2(84,86)
 var flat:=Vector2(pos.x,pos.z)
 var view:Vector3=-camera.global_basis.z
 var facing:=Vector2(view.x,view.z).normalized()
 var angle:=Vector2.UP.angle_to(facing)
 var tint:=FX.GOLD
 var nearest:=INF
 var next:=Vector3.ZERO
 draw_circle(origin,61,Color("071932cb"))
 draw_arc(origin,61,0,TAU,72,Color("86e5e7ad"),1.5,true)
 draw_arc(origin,33,0,TAU,44,Color("86e5e75a"),1.,true)
 for i in 12:
  var dir:=Vector2.UP.rotated(i*TAU/12.)
  draw_line(origin+dir*54,origin+dir*59,FX.ICE if i%3==0 else Color("77a4bc"),1.4)
 var pad:Vector2=(g.PAD-flat).limit_length(50.)
 draw_polyline([origin+pad+Vector2(-6,4),origin+pad+Vector2(0,-6),origin+pad+Vector2(6,4),origin+pad],FX.ICE,2.,true)
 for peer in home.region_session.visitors:
  var local:Vector3=rift.to_local(home.region_session.visitors[peer].node.global_position)
  var p:Vector2=g.xz(local)-flat
  mark(origin+p.limit_length(50.),FX.ICE)
 for key in g.entities:
  var item:Dictionary=g.entities[key]
  var offset:Vector2=g.xz(item.p)-flat
  if item.kind==2:
   var color:Color=g.COLORS[g.primary(key)]
   rosette(origin+offset.limit_length(51.),6.,color)
   if key==rift.tracked:draw_arc(origin+offset.limit_length(51.),9,0,TAU,16,FX.GOLD,2.)
   if (rift.tracked==0 or key==rift.tracked) and pos.distance_to(item.p)<nearest:
    next=item.p;nearest=pos.distance_to(item.p);tint=color
  elif offset.length()<56:
   var pt:=origin+offset
   draw_circle(pt,5.,EDGE)
   draw_circle(pt,3.5,FX.GOLD if item.kind==1 else FX.HOT)
 draw_colored_polygon([origin+Vector2.UP.rotated(angle)*10,origin+Vector2(6,6).rotated(angle),origin,origin+Vector2(-6,6).rotated(angle)],Color.WHITE)
 var title:=Vector2(222,46)
 label(title,"Crown Isle",FX.ICE,19)
 for i in g.GOAL:
  var at:=title+Vector2((i-2)*22,19)
  var filled:bool=i<g.kills%g.GOAL
  draw_circle(at,7.,EDGE)
  draw_circle(at,4.5,FX.GOLD if filled else Color("546e81"))
 label(title+Vector2(0,47),Lang.t("Moths %d/%d","crown-watch")%[g.kills%g.GOAL,g.GOAL],Deck.INK,15)
 if g.buds>0:
  rosette(title+Vector2(-43,68),8.)
  label(title+Vector2(10,74),Lang.t("Buds %d","crown-watch")%g.buds,FX.GOLD,16)
 if g.safe(flat):label(origin+Vector2(66,82),Lang.t("Safe harbour · Hunt inland","crown-watch"),FX.ICE,15)
 elif g.buds==0 and g.kills==0:label(origin+Vector2(64,87),Lang.t("Defeat 5 moths to grow a bud","crown-watch"),Deck.INK,16)
 var label_text:=Lang.t("Bud","crown-watch")
 if rift.tracked<0:
  var goal:=Vector3(g.PAD.x,0,g.PAD.y)
  label_text=Lang.t("Pad","crown-watch")
  if g.Lodge.STOPS.has(rift.tracked):
   label_text=Lang.t(g.Lodge.STOPS[rift.tracked][0],"crown-watch")
   goal=g.Lodge.STOPS[rift.tracked][1]
  next=home.flight.lodge.trail.guide_to(pos,rift.tracked)
  nearest=pos.distance_to(goal)
 if nearest>(2.2 if rift.tracked<0 else 10.) and nearest<INF:
  var locate:=point_to(rift.to_global(next+Vector3.UP*(1.41 if rift.tracked<0 else 2.9)),FX.GOLD)
  if locate.is_finite():
   if rift.tracked<0:mark(locate,FX.ICE)
   else:rosette(locate,10.,tint)
   var rise:float=next.y-pos.y-g.TIP
   var level:="  ↑" if rise>4. else ("  ↓" if rise< -4. else "")
   label(locate-Vector2(0,17),Lang.t("%s  %d m","crown-watch")%[label_text,roundi(nearest)]+level,FX.GOLD,16)
 if home.store.bloom_pack.max()>0:
  for i in 3:
   var at:=Vector2(44+i*59,203)
   var color:Color=rift.Flora.SAP[i]
   mark(at-Vector2(9,5),color)
   label(at+Vector2(12,0),str(home.store.bloom_pack[i]),color,16)
