# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A two-sided light bar on the receiver rim, legible from either aisle.
## No depth bypass or shared material edits. The glass retracts when idle.
const MINT:=Color("54ffdc")
const AMBER:=Color("ffb536")
const RED:=Color("ff5353")
const BLUE:=Color("8ddaff")
var flight
var lights:=StandardMaterial3D.new()
var labels:Array[Label3D]=[]
var bars:Array[MeshInstance3D]=[]
var state:=""
var echo:=false
var cooldown:=0.

func build(art,vessel):
 flight=vessel
 lights.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 lights.emission_enabled=true
 art.box(self,Vector3(0,-.093,0),Vector3(.72,.048,.109),art.ENAMEL)
 art.box(self,Vector3(0,-.078,0),Vector3(.716,.016,.105),art.COPPER)
 art.box(self,Vector3.ZERO,Vector3(.702,.166,.077),art.BRASS)
 art.box(self,Vector3.ZERO,Vector3(.686,.15,.085),Color("071b21"))
 var cap=art.box(self,Vector3(0,.078,0),Vector3(.635,.021,.06),MINT)
 cap.material_override=lights
 for side in [-1.,1.]:
  var edge=art.box(self,Vector3(side*.338,0,0),Vector3(.031,.137,.09),MINT)
  edge.material_override=lights
  var face:=Node3D.new()
  add_child(face);face.position.z=.045*side
  face.rotation.y=PI if side<0 else 0.
  var label:=Label3D.new()
  label.double_sided=false;label.outline_size=0
  label.pixel_size=.00152;label.font_size=54;label.position.y=.012
  face.add_child(label);labels.append(label)
  art.box(face,Vector3(0,-.049,0),Vector3(.586,.013,.003),art.TRIM)
  var fill=art.box(face,Vector3(0,-.049,.003),Vector3(.586,.013,.003),MINT)
  fill.material_override=lights;bars.append(fill)
 hide()

func tick(dt:float,clock:float):
 cooldown-=dt
 if cooldown>0.:return
 cooldown=.08
 var a=flight.avionics
 var calls=a.world.calls
 var link=calls.download
 var traffic:bool=a.world.devices.online("radio-scanner") and (link!=null or not calls.heard.is_empty())
 visible=traffic or echo
 if not visible:
  state=""
  return
 var ink:=BLUE
 var progress:=1.
 var pulse:=0.
 state="SAVED"
 var caption:="SAVED   %d"%calls.heard.size()
 if not traffic:
  state="ECHO";ink=AMBER;caption="+24 h";pulse=.22
  progress=.66+.18*cos(TAU*.22*clock)
 elif link:
  progress=link.elapsed/link.duration
  if link.retry:state="SAVE";ink=RED;pulse=1.
  elif not calls.connected(a) or link.efficiency()<=0.:state="Ⅱ PAUSE";ink=RED;pulse=1.
  elif link.density>0 and link.warning():state="!  DRIFT";ink=AMBER;pulse=.67
  else:state="RX";ink=MINT
  caption="%s   %d%%"%[state,floori(progress*100.)]
 var strength:=1. if pulse==0. else .55+.45*cos(TAU*pulse*clock)
 lights.albedo_color=Color(ink.r*strength,ink.g*strength,ink.b*strength)
 lights.emission=ink
 lights.emission_energy_multiplier=strength*.85
 for label in labels:
  if label.text!=caption:label.text=caption
  label.modulate=ink
 for bar in bars:
  bar.scale.x=maxf(.004,progress)
  bar.position.x=.293*(bar.scale.x-1.)
