# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Flush boarding plate on the inside of the aperture. The three heads
## echo the signalling desk. No extra solid or headroom under the awning.
const Form=preload("../lumi_vessels.gd").Form
const CENTRE:=Vector3(14.95,0.,-1.45)
const REACH:=1.48
const U:=Vector3.UP
const INK:=Color("152832")
const EDGE:=Color("d18c4b")
const IVORY:=Color("ffedbe")
const LIGHT:=[Color("ff765b"),Color("ffd775"),Color("57e4d3")]
const FAMILY:={"prism":Color("376993"),"cinder":Color("913c31"),"sounding":Color("246164")}

static func install(shore,family:String)->MeshInstance3D:
 var g:=Form.new()
 var facing:=Vector3(shore.spawn-CENTRE)
 facing.y=0.;facing=facing.normalized()
 var across:=U.cross(facing)
 var rot:=Basis(across,U,facing)
 var at:=CENTRE+U*.048
 var coat:Color=FAMILY[family]
 g.hoop(at,across*1.12,facing*1.12,.034,INK,.06,.6,48)
 g.hoop(at+U*.006,across*1.064,facing*1.064,.026,EDGE,.28,.69,48)
 g.hoop(at,across*.904,facing*.904,.03,coat,.22,.35,48)
 for i in 18:
  var frame:=rot*Basis(U,TAU*i/18.)
  var head:=at+frame.z*.983
  if i%3==0:
   g.box(head,Vector3(.077,.011,.032),EDGE,.51,frame)
   g.pipe(PackedVector3Array([head+U*.015-frame.x*.056,head+U*.015+frame.x*.056]),.014,IVORY,.68)
  else:g.box(head,Vector3(.016,.012,.036),INK,.51,frame)
 # Two lamp arms, an upper mast and a shallow hull, readable at eye height.
 for i in 3:
  var hub:=at+across*(i-1)*.453-facing*(.384 if i==1 else .058)
  var foot:=hub+facing*(.568 if i==1 else .242)
  g.pipe(PackedVector3Array([hub,foot]),.04,INK,.04)
  g.pipe(PackedVector3Array([hub+U*.027,foot+U*.027]),.021,EDGE,.38)
  g.hoop(hub+U*.01,across*.144,facing*.144,.026,INK,.2,.45,20)
  g.hoop(hub+U*.024,across*.118,facing*.118,.014,IVORY,.26,.46,20)
  g.oval(hub+U*.034,Vector3(.106,.023,.106),LIGHT[i],1.08,.08,rot,10)
 g.box(at+facing*.201,Vector3(.55,.01,.043),coat,.32,rot)
 var keel:=PackedVector3Array()
 for point in [Vector2(-.62,.295),Vector2(-.385,.524),Vector2(.385,.524),Vector2(.62,.295)]:
  keel.append(at+across*point.x+facing*point.y)
 g.pipe(keel,.05,EDGE,.25,.34)
 for j in keel.size():keel[j]+=U*.035
 g.pipe(keel,.028,IVORY,.86)
 var root:MeshInstance3D=shore.mesh(g,"SignalLift")
 root.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 return root

