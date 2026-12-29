# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The side hoop of a home machine leads to a separate gravity chamber.
## Atlas graphs have no such branch. Seat a readable circuit inside the
## hoop, with a lamp on each of the original machine's switched meshes.
const Machine=preload("../relic_machine.gd")
const Form=preload("res://addons/avatar/lumi/form.gd")
const POINT:=preload("../fold_space.gd").APERTURE
const X:=Vector3.RIGHT
const U:=Vector3.UP
const Z:=Vector3.BACK
const RIM:=Color("b78453")
const FACE:=Color("14263d")
const LIGHT:=Color("abf4ff")
const LIVE:=Color("ffc676")

static func _part(parent:Node3D,mesh:Mesh,at:Vector3)->void:
 var piece:=MeshInstance3D.new()
 piece.mesh=mesh;piece.position=at
 piece.visibility_range_end=68.
 piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 parent.add_child(piece)

static func build(m:Machine)->void:
 var g:=Form.new()
 var hub:=POINT+Vector3(1.5,2.06,0)
 for step in [[.22,1.3,RIM],[.09,1.67,RIM],[.02,1.6,FACE],[0.,.01,FACE]]:
  g.ring(X*step[0],Z*step[1],U*step[1],step[2],48,.05,.36)
  if g.pos.size()>48:g.join(48)
 g.hoop(Vector3.ZERO,Z*1.45,U*1.45,.023,RIM,.34,.48,48)
 for i in 36:
  var v:=Z.rotated(X,i*TAU/36.)
  g.pipe([v*1.29,v*(1.4 if i%3==0 else 1.34)],.015,LIGHT,.31)
 var ring:=Form.new()
 ring.hoop(Vector3.ZERO,Z*.156,U*.156,.016,LIVE,1.5)
 var lamp:=ring.bake()
 var spacing:=minf(.48,1.80/(m.decks-1))
 for k in m.circuit.size():
  var n:=m.nodes[m.circuit[k]]
  var row:Vector3=U*(((m.decks-1)*.5-n.deck)*spacing+.14)-X*.042
  var p:=row if k==0 else row+Z*(-.43 if k%2 else .43)
  if n.glyph==1:g.hoop(p,Z*.111,U*.111,.019,LIGHT,.81,.2,18)
  else:g.pipe([p+U*.133,p+Z*.099,p-U*.133,p-Z*.099],.018,LIGHT,.84,.2,6,true)
  if k%2==1:
   g.pipe([row-Z*.14,row+Z*.13],.015,RIM,.39)
   g.pipe([row+U*.066,row+Z*.13,row-U*.066],.018,LIVE,.65)
  _part(m.lights[k],lamp,hub+p-X*.013)
 _part(m.frame,g.bake(),hub)
