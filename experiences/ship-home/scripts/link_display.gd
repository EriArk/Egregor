# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Deck=preload("res://addons/avatar/deck_ui.gd")
const AQUA=Deck.AQUA
const GOLD=Deck.GOLD
var heading:=Label.new()
var contacts:=Button.new()
var linked:=false
var active:=false
var empty_text:=""

var routes:=false
var hardware=preload("link_case.gd").new()
var speaking:=false
var mic_on:=false

func _ready():
 add_child(hardware);hardware.size=size
 move_child(hardware,0)
 # The glass sits above the mechanical shell, beneath the actual controls.
 hardware.show_behind_parent=true

func _draw():
 hardware.power(active)
 var ink=AQUA if active else GOLD
 var font:=ThemeDB.fallback_font
 draw_circle(Vector2(80,66),21,Color(ink,.11),true,-1,true)
 Deck.Icons.draw(self,"radio",Vector2(80,66),30,ink)
 for i in 3:
  var h:=5+i*4
  draw_rect(Rect2(239+i*5,73-h,3,h),ink if active else Deck.LINE)
 draw_line(Vector2(60,95),Vector2(921,95),Deck.LINE,1)
 draw_line(Vector2(60,480),Vector2(921,480),Deck.LINE,1)
 var color:=GOLD if mic_on else AQUA if speaking else Deck.LINE
 for i in 11:
  var h:float=[3,5,9,4,13,8,5,10,6,4,3][i] if speaking else (6 if mic_on else 2)
  draw_line(Vector2(861+i*5,500-h),Vector2(861+i*5,500+h),color,2,true)
 if routes:return
 if linked:
  draw_style_box(Deck.frame(Color("06182387"),Color("102833"),0,0,14),Rect2(54,100,279,351))
  draw_string(font,Vector2(68,128),"CONTACTS",HORIZONTAL_ALIGNMENT_LEFT,-1,16,AQUA)
  if empty_text:
   _orbit(Vector2(634,241),.74)
   draw_string(font,Vector2(352,394),empty_text,HORIZONTAL_ALIGNMENT_CENTER,566,19,Deck.INK)
 else:_orbit(Vector2(235,276),1.0)

# Each contact has a stable seal, without a second remote profile lookup.
static func contact(b:Button,key:String,caption:String,detail:String,current:bool,unread:bool,calling:bool,group:bool):
 var tint:Color=Deck.TONES[key.hash()%Deck.TONES.size()]
 if calling:tint=GOLD
 var r:=Rect2(Vector2.ZERO,b.size)
 var fill:=Color("12313e") if not current else Color("214958")
 if b.is_hovered() or b.button_pressed:fill=fill.lightened(.06)
 b.draw_style_box(Deck.frame(fill,GOLD if b.has_focus() else tint if current else Color.TRANSPARENT,0,0,11,2),r.grow(-1))
 var c:=Vector2(29,r.size.y*.5)
 b.draw_circle(c,19,Color(tint,.15),true,-1,true)
 b.draw_arc(c,18.5,.4,5.9,32,Color(tint,.76),1.5,true)
 if group:Deck.Icons.draw(b,"friends",c,23,tint)
 else:b.draw_string(ThemeDB.fallback_font,c+Vector2(-15,7),caption.substr(0,1).to_upper(),HORIZONTAL_ALIGNMENT_CENTER,30,20,tint)
 b.draw_string(ThemeDB.fallback_font,Vector2(57,24),caption,HORIZONTAL_ALIGNMENT_LEFT,r.size.x-89,18,Deck.INK)
 b.draw_string(ThemeDB.fallback_font,Vector2(57,44),detail,HORIZONTAL_ALIGNMENT_LEFT,r.size.x-67,15,tint if calling or unread else Deck.MUTED)
 if calling:Deck.Icons.draw(b,"radio",Vector2(r.size.x-20,21),22,GOLD)
 elif unread:b.draw_circle(Vector2(r.size.x-19,20),5,GOLD)
 elif current:Deck.Icons.draw(b,"next",Vector2(r.size.x-18,21),17,tint)

func _orbit(origin:Vector2,k:float):
 draw_set_transform(origin,-.21,Vector2.ONE*k)
 var rng=RandomNumberGenerator.new();rng.seed=95
 for i in 116:
  var p:=Vector2.from_angle(rng.randf_range(0,TAU))*sqrt(rng.randf())*153
  draw_circle(p,rng.randf_range(.4,1.65),Color(AQUA,rng.randf_range(.24,.82)),true,-1,true)
 for i in 3:draw_arc(Vector2.ZERO,105+i*21,0,TAU,128,Color(AQUA,.16),1.2,true)
 for i in 14:draw_circle(Vector2.ZERO,98-2*i,Color(AQUA,.025))
 draw_circle(Vector2.ZERO,77,Color("184854"),true,-1,true)
 for i in range(-72,74,6):
  var x=sqrt(77*77-i*i)
  draw_line(Vector2(-x,i),Vector2(x,i),Color(AQUA,.12),2,true)
 draw_arc(Vector2.ZERO,77,2.9,6.0,96,AQUA,2,true)
 draw_set_transform(origin,-.21,Vector2(1,.24)*k)
 draw_arc(Vector2.ZERO,136,-.43,3.52,100,GOLD,3,true)
 draw_arc(Vector2.ZERO,143,-.6,3.64,100,Color(GOLD,.65),2,true)
 draw_set_transform(origin,0,Vector2.ONE*k)
 draw_circle(Vector2.ZERO,45,Color("102c38"),true,-1,true)
 Deck.Icons.draw(self,"radio",Vector2.ZERO,56,AQUA)
 for p in [Vector2(90,-88),Vector2(-114,65),Vector2(-66,-128)]:
  draw_circle(p,11,Color(GOLD,.12));draw_circle(p,5,GOLD,true,-1,true)
 draw_set_transform(Vector2.ZERO,0)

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
