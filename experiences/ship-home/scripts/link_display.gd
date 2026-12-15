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

func shape(rect:Rect2,fill:Color,edge:Color,r:int,w:=2):
 draw_style_box(Deck.frame(fill,edge,0,0,r,w),rect)

func _draw():
 var rim=Rect2(4,7,974,541)
 var case:StyleBoxFlat=Deck.frame(Color("27464c"),Color("0e2026"),0,0,42,5)
 case.shadow_size=22;case.shadow_color=Color("00000099");case.shadow_offset=Vector2(2,13)
 draw_style_box(case,rim)
 shape(rim.grow(-8),Color("142b34"),Color("94aca0"),35)
 shape(rim.grow(-13),Color("182c35"),Color("0c1d26"),32,3)
 shape(rim.grow(-23),Color("0c202d"),Color("386164"),24)
 for x in [20,962]:
  for y in [53,503]:
   var p=Vector2(x,y)
   draw_circle(p,5,Color("0c1d23"));draw_circle(p,3.6,Color("9b9b85"))
   draw_line(p+Vector2(-2,2),p+Vector2(2,-2),Color("364349"),1.4,true)
  for i in 12:draw_line(Vector2(x-3,210+i*12),Vector2(x+3,210+i*12),Color("091c27"),4,true)
 for i in 3:
  draw_line(Vector2(97+i*7,16),Vector2(110+i*7,16),GOLD,3,true)
 for x in [855,872,889]:
  draw_circle(Vector2(x,537),3,AQUA if x==855 else Color("5e7678"))
 var ink=AQUA if active else GOLD
 for r in range(12,3,-2):draw_circle(Vector2(496,65),r,Color(ink,.05))
 draw_circle(Vector2(496,65),4,ink)
 Deck.Icons.draw(self,"radio",Vector2(73,66),32,AQUA)
 draw_line(Vector2(59,95),Vector2(920,95),Deck.LINE,1)
 draw_line(Vector2(59,482),Vector2(920,482),Deck.LINE,1)
 if linked:
  draw_line(Vector2(337,109),Vector2(337,439),Deck.LINE,1)
  draw_string(ThemeDB.fallback_font,Vector2(69,129),"CONTACTS",HORIZONTAL_ALIGNMENT_LEFT,-1,17,AQUA)
  if empty_text:
   _orbit(Vector2(634,241),.74)
   draw_string(ThemeDB.fallback_font,Vector2(352,394),empty_text,HORIZONTAL_ALIGNMENT_CENTER,566,19,Deck.INK)
 else:_orbit(Vector2(235,276),1.0)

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
 var shell=Node3D.new();socket.add_child(shell);shell.position=Vector3(0,-.045,0)
 var scale_hint=socket.global_basis.get_scale().abs().x
 shell.scale=Vector3.ONE/maxf(scale_hint,.001)
 for part in [[Vector3(.095,.058,.083),Vector3.ZERO,"193740"],[Vector3(.111,.071,.021),Vector3(0,0,.044),"c49e6d"],[Vector3(.099,.062,.024),Vector3(0,0,.049),"0b222d"],[Vector3(.081,.046,.004),Vector3(0,0,.062),"55e6d0"],[Vector3(.008,.016,.01),Vector3(.054,0,.049),"fdc06c"]]:
  var model=MeshInstance3D.new();var mesh=BoxMesh.new();mesh.size=part[0]
  var material=StandardMaterial3D.new();material.albedo_color=Color(part[2]);material.metallic=.38
  if part[2]=="55e6d0":material.emission_enabled=true;material.emission=Deck.AQUA
  mesh.material=material;model.mesh=mesh;model.position=part[1];shell.add_child(model)
