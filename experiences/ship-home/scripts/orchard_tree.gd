# SPDX-License-Identifier: GPL-3.0-or-later
extends "biome_groves.gd"
## A single indexed draw for roots, wood, boughs, and the broken outer sprays.
## In local tree units the crown sits above the existing .56 trunk collider.
func grow(level:=0) -> Mesh:
 material.shader=preload("res://shaders/orchard.gdshader")
 material.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 material.set_shader_parameter("sprays",preload("leaf_spray.gd").texture())
 count=0
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 var bark:=Color("81492e")
 var sap:=Color("9a683f")
 var fork:=Vector3(.034,.51,-.014)
 var top:=Vector3(-.055,1.05,-.063)
 sweep([-U*.22,U*.048,U*.14,Vector3(-.022,.29,.016),fork,U*.74,top],
  [.085,.068,.059,.051,.041,.027,.004],bark,sap,11 if level==0 else 4)
 if level==2:
  for i in 4:
   var p:=fan(i*TAU/4.)*.213+U*(.81+.081*i)
   sweep([p-U*.31,p,p+U*.31],[.02,.33,.025],Color("6d9285"),Color("dced95"),5,0.,1.,true)
  pen.set_material(material)
  return pen.commit()
 for i in 6:
  var d:=fan(i*2.4)
  var e:=d.cross(U)
  if level==0:sweep([U*.21,U*.068+d*.065,d*.156-U*.062,d*.19-U*.17],[.031,.039,.017,.001],bark,bark,5)
  var elbow:=fork+d*(.135+.027*cos(i*4.))+U*(.06+.043*i)
  var end:=elbow+d*(.104+.051*sin(i))+e*.07+U*.15
  if level==1:
   sweep([fork,elbow,end],[.032,.024,.004],bark,sap,4)
   cluster(end,d,.252,i,6)
   continue
  sweep([fork-U*.061,elbow,elbow.lerp(end,.62)+e*.03,end],[.032,.022,.014,.003],bark,sap,6)
  var twig:=elbow+U*.113-e*.115-d*.013
  sweep([elbow,elbow.lerp(twig,.58)-U*.03,twig],[.016,.009,.002],bark,sap,4)
  cluster(end,d,.207+.033*cos(i*1.8),i)
  cluster(twig,d,.143,i+7)
 if level==0:cluster(top,Vector3.RIGHT,.267,17)
 else:cluster(top,Vector3.RIGHT,.267,17,6)
 pen.set_material(material)
 return pen.commit()

func cluster(p:Vector3,d:Vector3,r:float,seed_index:int,layers:=18) -> void:
 var shade:=Color("36606b")
 var high:=Color.WHITE.lerp(Color("e6fc85"),.49+.36*sin(seed_index*4.2))
 for j in layers:
  var axis:=fan(j*2.4+seed_index)
  var lift:=float(j)/layers
  var side:=axis.cross(U)
  var delta:=axis*(1.29-.58*lift)+d*.16+U*(-.5+1.56*lift)
  var span:=(side*(.82 if layers>6 else 1.04)+U*.34*cos(j+seed_index))
  var tip:=Color("87b884").lerp(high,.31+.68*lift)
  spray(p,delta*r,span*r,U*r*.29,axis*.7+U*(.25+.9*lift),shade,tip,1.,true)
