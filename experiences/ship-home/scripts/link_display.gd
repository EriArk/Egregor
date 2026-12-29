# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## Online is a page of the personal book. Only the prop below goes on the rig.
const Paper=preload("res://scripts/world_paper.gd")
const Language=preload("game_language.gd")
const Case=preload("link_case.gd")
const SignalStrip=preload("field_signal.gd")
const PAGE:=Vector2(982,556)
const BODY:=Rect2(40,83,902,373)
var heading:=Label.new()
var contacts:=Button.new()
var linked:=false
var active:=false
var empty_text:=""
var routes:=false
var speaking:=false
var mic_on:=false
var voice:=false
var hardware:=ScrollKeys.new()

static func t(words:String)->String:
 return Language.t(words,"online")

# Retain both pairs of touch rockers and their original hold/release timing.
class ScrollKeys extends Case:
 func _ready():
  super()
  for i in 4:
   var b:=get_child(i) as Button
   b.position=Vector2(-7 if i<2 else 943,205+74*(i%2))
   b.size=Vector2(46,68)
   b.tooltip_text=Language.t("Scroll up" if i%2==0 else "Scroll down","online")

 func _draw():
  pass

 func rocker(b:Button,n:int):
  var fill:=Paper.SUN if b.button_pressed else Paper.SOFT if b.is_hovered() else Paper.CREAM
  var box:=Rect2(2,3 if b.button_pressed else 0,42,64)
  Paper.card(b,box,fill,18,false)
  var p:=box.get_center()
  var d:=1. if n%2 else -1.
  b.draw_polyline(PackedVector2Array([p+Vector2(-9,-d*4),p+Vector2(0,d*4),p+Vector2(9,-d*4)]),Paper.HEAD,3,true)

func _ready():
 mouse_filter=MOUSE_FILTER_IGNORE
 add_child(hardware);hardware.size=size
 move_child(hardware,0)

func _draw():
 Paper.card(self,Rect2(40,11,902,61),Paper.CREAM,28)
 var icon:=Vector2(73,42)
 draw_circle(icon,23,Paper.SOFT if active else Paper.SUN,true,-1,true)
 Paper.Icons.draw(self,"radio",icon,30,Paper.HEAD)
 draw_circle(icon+Vector2(16,15),7,Paper.CREAM,true,-1,true)
 draw_circle(icon+Vector2(16,15),5,Paper.SEA if active else Paper.GOLD,true,-1,true)
 Paper.card(self,Rect2(40,467,902,76),Paper.CREAM,24)
 if voice:
  var p:=Vector2(872,487)
  Paper.pill(self,Rect2(853,472,78,31),Paper.SOFT if mic_on else Paper.PEACH)
  Paper.Icons.draw(self,"mic" if mic_on else "mic_off",p,20,Paper.HEAD if mic_on else Paper.ROSE)
  for i in 7:
   var h:float=[3,6,10,4,8,5,2][i] if speaking else (4 if mic_on else 1.5)
   var a:=p+Vector2(16+i*5,0)
   draw_line(a-Vector2(0,h),a+Vector2(0,h),Paper.SEA if speaking else Paper.MUTED,2.5,true)
 if routes:
  Paper.card(self,BODY)
 elif linked:
  Paper.card(self,Rect2(40,83,297,373),Paper.CREAM)
  Paper.card(self,Rect2(347,83,595,373),Paper.CREAM)
  Paper.print_at(self,Vector2(56,127),t("Contacts"),119,21,Paper.HEAD)
  if empty_text:
   _orbit(Vector2(644,219),.80)
   Paper.lines(self,Rect2(385,355,518,75),empty_text,23,Paper.HEAD,900,HORIZONTAL_ALIGNMENT_CENTER)
 else:
  Paper.card(self,BODY)
  _orbit(Vector2(233,267),1.15)
  draw_dashed_line(Vector2(413,129),Vector2(413,409),Paper.RULE,2,6)

# A stable seal identifies a conversation without another remote profile lookup.
static func contact(b:Button,key:String,caption:String,detail:String,current:bool,unread:bool,calling:bool,group:bool):
 var index:=posmod(key.hash(),Paper.TONES.size())
 var tone:Color=Paper.TONES[index]
 var r:=Rect2(Vector2.ZERO,b.size).grow(-1)
 Paper.row(b,r,b.has_focus())
 if current and not b.has_focus():
  b.draw_style_box(Paper.frame(Paper.SELECTED,Paper.SEA,0,0,16,2),r)
 elif b.is_hovered() and not b.has_focus():
  b.draw_style_box(Paper.frame(Paper.FERN,Paper.SEA,0,0,16,1),r)
 var c:=Vector2(28,r.get_center().y)
 b.draw_circle(c,19,Paper.SUN if calling else Paper.LIGHTS[index],true,-1,true)
 if group:Paper.Icons.draw(b,"friends",c,23,tone)
 else:Paper.print_at(b,c+Vector2(-15,7),caption.left(1).to_upper(),30,21,tone,HORIZONTAL_ALIGNMENT_CENTER)
 Paper.print_at(b,Vector2(54,24),caption,b.size.x-84,18,Paper.DARK)
 Paper.print_at(b,Vector2(54,45),detail,b.size.x-63,16,Paper.HEAD if calling or unread else Paper.MUTED,HORIZONTAL_ALIGNMENT_LEFT,800)
 var at:=Vector2(b.size.x-17,19)
 if calling:Paper.Icons.draw(b,"radio",at,21,Paper.GOLD)
 elif unread:b.draw_circle(at,6,Paper.SEA,true,-1,true)
 elif current:Paper.Icons.draw(b,"next",at,17,Paper.HEAD)

func _orbit(at:Vector2,k:float):
 draw_set_transform(at,-.18,Vector2.ONE*k)
 draw_circle(Vector2.ZERO,126,Paper.FERN,true,-1,true)
 for radius in [96,127]:
  draw_arc(Vector2.ZERO,radius,.3,5.8,96,Paper.RULE,2,true)
 draw_circle(Vector2.ZERO,78,Paper.SELECTED,true,-1,true)
 draw_circle(Vector2.ZERO,66,Paper.SEA,true,-1,true)
 Paper.Icons.draw(self,"chat",Vector2.ZERO,78,Paper.CREAM)
 draw_set_transform(at,0,Vector2.ONE*k)
 for part in [[Vector2(-108,-52),"friends",Paper.PEACH],[Vector2(100,46),"pin",Paper.SUN],[Vector2(68,-94),"radio",Paper.BLUE]]:
  var p:Vector2=part[0]
  draw_circle(p,30,Paper.CREAM,true,-1,true)
  draw_circle(p,26,part[2],true,-1,true)
  Paper.Icons.draw(self,part[1],p,31,Paper.HEAD)
 for p in [Vector2(4,-116),Vector2(-76,83),Vector2(28,107)]:
  draw_circle(p,7,Paper.SUN,true,-1,true)
 draw_set_transform(Vector2.ZERO,0)

# Keep the live strip's speaker selection, hit area and update path in one place.
class VoiceBar extends SignalStrip:
 func update_call(link,state:String,key:=""):
  super(link,state,key)
  channel=Language.t(channel,"online")
  if not talking and key and muted and link.can_speak():
   caption=Language.t("Hold %s to talk","online")%key
  tooltip_text=channel+"  ·  "+caption+"  ·  "+Language.t("Mic off" if muted else "Mic live","online")
  var w:=clampf(Paper.face().get_string_size(caption,0,-1,16).x+209,286,490)
  offset_left=-w*.5;offset_right=w*.5

 func _draw():
  var y:=size.y*.5
  Paper.pill(self,Rect2(Vector2.ZERO,size),Paper.FERN if is_hovered() else Paper.CREAM,Paper.HONEY if talking else Paper.RULE,2)
  if talking:
   for i in 5:
    var h:float=[3,6,10,5,3][i]
    var p:=Vector2(15+i*4,y)
    draw_line(p-Vector2(0,h),p+Vector2(0,h),Paper.SEA,2.5,true)
  else:Paper.Icons.draw(self,"radio",Vector2(23,y),21,Paper.HEAD)
  Paper.print_at(self,Vector2(42,y+6),channel,85,16,Paper.HEAD)
  draw_line(Vector2(130,9),Vector2(130,size.y-9),Paper.RULE,2)
  Paper.print_at(self,Vector2(141,y+6),caption,size.x-184,16,Paper.DARK)
  Paper.Icons.draw(self,"mic_off" if muted else "mic",Vector2(size.x-23,y),22,Paper.ROSE if muted else Paper.HEAD)

static func wrist(socket:Node3D):
 var shell=Node3D.new();socket.add_child(shell)
 var rig:=socket.get_parent() as Skeleton3D
 var scale_hint:=maxf(rig.global_basis.get_scale().abs().x,.001)
 # Fit the band along the forearm instead of turning it with the fingers.
 var hand:=rig.find_bone("hand.L")
 var axis:=Vector3.UP
 if rig.find_bone("forearm.L")==socket.bone_idx:
  var tip:Vector3=rig.get_bone_global_rest(socket.bone_idx).affine_inverse()*rig.get_bone_global_rest(hand).origin
  if tip.length()>.0001:
   axis=tip.normalized()
   shell.position=tip-axis*minf(.047/scale_hint,tip.length()*.32)
 else:shell.position=Vector3(0,-.042,0)/scale_hint
 shell.quaternion=Quaternion(Vector3.UP,axis)
 shell.scale=Vector3.ONE/scale_hint
 for y in [-.023,.023]:
  var strap:=CylinderMesh.new()
  strap.top_radius=.049;strap.bottom_radius=.049;strap.height=.021;strap.radial_segments=16
  fit(shell,strap,Vector3(0,y,0),Color("293e43"))
 for part in [[.129,.082,.021,0,0,.046,"254552"],[.121,.074,.014,0,0,.059,"daab73"],[.112,.068,.009,0,0,.069,"081c24"],[.089,.048,.003,0,0,.075,"268997"],[.011,.024,.014,.065,.005,.055,"d48d49"],[.051,.004,.002,-.011,.013,.078,"82f3df"],[.032,.004,.002,-.02,.003,.078,"82f3df"]]:
  var mesh:=BoxMesh.new();mesh.size=Vector3(part[0],part[1],part[2])
  fit(shell,mesh,Vector3(part[3],part[4],part[5]),Color(part[6]),part[5]>=.075)

static func fit(parent:Node3D,mesh:PrimitiveMesh,at:Vector3,tone:Color,lit:=false):
 var part:=MeshInstance3D.new()
 var mat:=StandardMaterial3D.new();mat.albedo_color=tone;mat.metallic=.38
 if lit:mat.emission_enabled=true;mat.emission=tone
 mesh.material=mat;part.mesh=mesh;part.position=at
 parent.add_child(part)
