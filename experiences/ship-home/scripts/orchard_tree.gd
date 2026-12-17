# SPDX-License-Identifier: GPL-3.0-or-later
extends "biome_groves.gd"
## A single indexed draw for roots, wood, boughs, and the broken outer sprays.
## In local tree units the crown sits above the existing .56 trunk collider.
func grow(level:=0) -> Mesh:
 material.shader=preload("res://shaders/orchard.gdshader")
 material.set_shader_parameter("eddies",preload("res://scripts/field_noise.gd").texture())
 pen=SurfaceTool.new()
 pen.begin(Mesh.PRIMITIVE_TRIANGLES)
 var bark:=Color("986351")
 var sap:=Color("deb377")
 var fork:=Vector3(.034,.51,-.014)
 var top:=Vector3(-.055,1.05,-.063)
 sweep([-U*.22,U*.048,U*.14,Vector3(-.022,.29,.016),fork,U*.74,top],
  [.085,.068,.059,.051,.041,.027,.004],bark,sap,11 if level==0 else 4)
 if level==2:
  for i in 4:
   var p:=fan(i*TAU/4.)*.213+U*(.81+.081*i)
   sweep([p-U*.31,p,p+U*.31],[.02,.33,.025],Color("6d9285"),Color("dced95"),5,0.,1.,true)
  pen.generate_normals(true)
  pen.set_material(material)
  return pen.commit()
 for i in 6:
  var d:=fan(i*2.4)
  var e:=d.cross(U)
  if level==0:sweep([U*.21,U*.068+d*.065,d*.156-U*.062,d*.19-U*.17],[.031,.039,.017,.001],bark,bark,5)
  var elbow:=fork+d*(.135+.027*cos(i*4.))+U*(.06+.043*i)
  var end:=elbow+d*(.093+.046*sin(i))+e*.044+U*.15
  if level==1:
   sweep([fork,elbow,end],[.032,.024,.004],bark,sap,4)
   sweep([end-U*.19,end,end+U*.21],[.033,.263,.022],Color("6d9285"),Color("dced95"),6,0.,1.,true)
   continue
  sweep([fork-U*.061,elbow,elbow.lerp(end,.62)+e*.03,end],[.032,.022,.014,.003],bark,sap,6)
  var twig:=elbow+U*.113-e*.115
  sweep([elbow,twig],[.016,.003],bark,sap,4)
  cluster(end,d,.207+.033*cos(i*1.8),i)
  cluster(twig,d,.143,i+7)
 if level==0:cluster(top,Vector3.RIGHT,.267,17)
 else:sweep([top-U*.17,top,top+U*.218],[.03,.27,.025],Color("6d9285"),Color("dced95"),6,0.,1.,true)
 pen.generate_normals(true)
 pen.set_material(material)
 return pen.commit()

func cluster(p:Vector3,d:Vector3,r:float,seed_index:int) -> void:
 var side:=d.cross(U)
 var high:=Color.WHITE.lerp(Color("cdea75"),.4+.38*sin(seed_index*4.2))
 sweep([p-U*r*.64,p-U*r*.38,p+d*r*.15,p+U*r*.5,p+U*r*.81],
  [.09*r,.76*r,r,r*.74,r*.12],Color("6d9285"),high,8,0.,1.,true)
 # The small leaves sit across the contour, not inside the canopy.
 for j in 9:
  var axis:=fan(j*2.4+seed_index)
  var mid:=p+r*(axis*.92+U*.28*sin(j*3.7)+side*.09)
  var point:=mid+(axis*.47+U*(.13+.19*cos(j*1.7)))*r
  sweep([mid-axis*r*.38,mid,point],[.002,r*.29,.001],Color("bdd699"),high,3,0.,1.,true)
