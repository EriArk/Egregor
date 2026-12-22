# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Project the same escape direction that the flight solver scores.
const FROST:=Color("83eaff")
const MINT:=Color("76ffce")
const RED:=Color("ff718f")
const WHITE:=Color("eaffff")
const INK:=Color("071427")
var helm
var elapsed:=0.
var last:=0.
var units:=1.
var centre:=Vector2.ZERO
var camera:Camera3D

func setup(owner_helm):
 helm=owner_helm
 mouse_filter=MOUSE_FILTER_IGNORE;set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 hide()

func tick(dt:float,live:bool):
 var a=helm.a
 visible=live and (a.raid.pulling or a.raid.cooldown>0. or a.raid.pending>0. or (a.hostile_id>=0 and a.disabled_time<=0. and a.range_to(a.hostile_id)<710. and (a.raid.active(a) or a.deployed or a.incoming>0.)))
 if not visible:return
 elapsed+=dt
 if elapsed-last<.026:return
 last=elapsed;queue_redraw()

func tag(at:Vector2,text:String,color:Color,px:=16):
 var font:=ThemeDB.fallback_font
 var start:=(at-Vector2(font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5,0.)).round()
 draw_string_outline(font,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,5,Color(INK,.82))
 draw_string(font,start,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func glow(start:Vector2,end:Vector2,c:Color,w:=2.):
 draw_line(start,end,Color(c,.13),w*3.3,true)
 draw_line(start,end,c,w,true)

func bow(at:Vector2,r:float,p:float,q:float,c:Color,w:=2.):
 draw_arc(at,r,p,q,34,Color(c,.12),w*3.4,true)
 draw_arc(at,r,p,q,34,c,w,true)

func project(ray:Vector3)->Vector2:
 var point:Vector3=helm.f.to_global(helm.f.location+ray)
 var dest:=camera.unproject_position(point)
 var p:=(dest-size*.5)/units
 if camera.is_position_behind(point):
  var local:=camera.global_basis.inverse()*(point-camera.global_position)
  var v:=Vector2(local.x,-local.y)
  return (Vector2.DOWN if v.is_zero_approx() else v.normalized())*2000.
 return p

func bounded(p:Vector2,color:Color)->Vector2:
 var box:=Rect2(-365,-206,730,246)
 var edge:=Vector2(clampf(p.x,box.position.x,box.end.x),clampf(p.y,box.position.y,box.end.y))
 if not p.is_equal_approx(edge):
  var v:=(p-edge).normalized()
  var tip:=edge+v*49.
  for side in [-1.,1.]:glow(tip,tip-v*12.+v.orthogonal()*9.*side,color,3.)
 return edge

func escape(a):
 var raid=a.raid
 var raw:=project(raid.vector()*500.)
 var goal:=bounded(raw,MINT)
 var close:bool=raid.vector().angle_to(-helm.f.attitude.z)<.135
 var ink:=MINT if close else FROST
 # Faint curved shear streamers flow towards the escape aperture.
 for i in 62:
  var angle:=i*2.4
  var t:=fposmod(i*.618-raid.clock*.46,1.)
  var tone:=FROST if i%3 else RED
  var from:=goal
  for j in 5:
   var ratio:=t+.028*j
   var p:=goal+Vector2.RIGHT.rotated(angle+ratio*.64+raid.clock*.18)*(54.+ratio*ratio*680.)
   if j and p.y<76.:
    var alpha:=maxf(0.,sin(PI*t))*(.24 if j==1 else .085)
    draw_line(from,p,Color(tone,alpha*helm.effect_gain),1.5,true)
   from=p
 for i in 3:
  var angle:float=i*TAU/3.-raid.clock*.51
  bow(goal,42.,angle,angle+1.73,ink,2.3)
  bow(goal,49.,angle+.28,angle+.76,Color(ink,.7),1.6)
  var ray:=Vector2.RIGHT.rotated(angle+.86)
  glow(goal+ray*29.,goal+ray*37.,ink)
 draw_circle(goal,4.,ink)
 if not close:
  for i in 5:
   var progress:=fposmod(raid.clock*1.1+i*.2,1.)
   var v:=goal-centre
   if v.length()<85.:break
   var p:=centre+v.normalized()*(20.+(v.length()-72.)*progress)
   draw_circle(p,1.6,Color(MINT,.85))
 for i in 4:
  var dir:=Vector2.RIGHT.rotated(i*PI/2.)
  glow(centre+dir*8.,centre+dir*18.,WHITE)
 var victory:float=(raid.grip+1.)*.5
 var title:="PIRATE INTERDICTION" if raid.clock<raid.WARN else ("HOLD VECTOR" if close else "FOLLOW VECTOR")
 tag(Vector2(0,-277),title,RED if raid.clock<raid.WARN else ink,21)
 for i in 36:
  var x:=float(i*10-179)
  var c:=MINT if i<roundi(victory*36.) else RED
  glow(Vector2(x,-258),Vector2(x+6.,-258),c,3.)
 tag(Vector2(-231,-253),"ESCAPE",MINT,14)
 tag(Vector2(231,-253),"PULL",RED,14)
 var brake:String=helm.prompts.glyph("kite_brake")
 tag(Vector2(0,59),"Hold  "+brake+"   ·   Controlled drop",WHITE,17)
 if raid.brake_time>0.:glow(Vector2(-110,69),Vector2(-110.+220.*raid.brake_time/raid.HOLD,69),RED,3.)

func combat(a):
 var id:int=a.hostile_id
 if id>=0 and a.disabled_time<=0. and a.range_to(id)<710.:
  var v:Vector3=a.position_of(id)-helm.f.location
  var p:=bounded(project(v),RED)
  var r:=clampf(3880./maxf(1.,v.length()),26.,97.)
  var selected:bool=id==a.lock_id
  for i in 4:
   var angle:=i*PI/2.+.78
   bow(p,r,angle-.245,angle+.245,MINT if selected else RED)
  var side:=-1. if p.x>130 else 1.
  var panel:=p+Vector2(side*(r+112.),-45.)
  var elbow:=p+Vector2(side*(r+30.),-35.)
  draw_line(p+Vector2(side*r,-8.),elbow,Color(RED,.74),1.5,true)
  draw_line(elbow,elbow+Vector2(139*side,0),Color(RED,.74),1.5,true)
  tag(panel,a.CATALOG[id].name.to_upper()+"   "+str(roundi(v.length()))+" m",WHITE,15)
  for j in 2:
   var value:float=a.npc_shield if j==0 else (a.raid.hull if a.raid.active(a) else -1.)
   if value<0.:continue
   var base:=panel+Vector2(-68,20.+j*14.)
   var centre_icon:=base+Vector2(-13,0)
   var outline:=PackedVector2Array([Vector2(-4,-4),Vector2(4,-4),Vector2(4,1),Vector2(0,5),Vector2(-4,1),Vector2(-4,-4)] if j==0 else [Vector2(-4,3),Vector2(-4,-2),Vector2(0,-5),Vector2(4,-2),Vector2(4,3),Vector2(-4,3)])
   for n in outline.size():outline[n]+=centre_icon
   draw_polyline(outline,FROST if not j else RED,1.5,true)
   var ink:=FROST if not j else RED
   for i in 12:
    var at:=base+Vector2(i*11.5,0)
    draw_line(at,at+Vector2(9,0),INK,7.)
    draw_line(at,at+Vector2(9,0),ink if i*100.<value*12 else Color(ink,.2),4.)
  var cue:=""
  if a.incoming>0.:cue=helm.next_action()
  elif a.raid.active(a) and a.raid.aim.is_finite():cue="‹‹    STRAFE    ››"
  elif not a.deployed:cue=helm.shortcut("arms")+"   Deploy"
  elif id!=a.target:cue="Face the contact   ·   "+helm.shortcut("target")+"  Target"
  elif not selected:cue=helm.shortcut("lock")+"   Lock"
  else:cue=helm.shortcut("group")+"   Switch   ·   "+("Break shield" if a.npc_shield>0. else "Hull exposed")
  tag(Vector2(0,-272),cue,RED if a.incoming>0. or a.raid.aim.is_finite() else MINT,17)
 if a.raid.cooldown>0.:
  tag(Vector2(0,-244),a.raid.block(),FROST,15)

func _draw():
 if not visible or size.y<=0.:return
 units=minf(size.y/720.,size.x/1120.)
 camera=helm.pilot.pilot_camera
 draw_set_transform(size*.5,0,Vector2.ONE*units)
 centre=project(-helm.f.attitude.z*500.)
 if helm.a.raid.pulling:escape(helm.a)
 else:combat(helm.a)
