# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Offline, rendered with the SDK and a real graphics driver. Build this sheet
## after changing the roster or models. One texture serves the whole folio.
const Fauna=preload("res://scripts/field_fauna.gd")
const Animal=preload("res://addons/avatar/fauna/animal.gd")
const Species=Fauna.Species
const SIDE:=224
const COLS:=8
const OUT:="res://assets/fabricator/field_wildlife.res"
class Studio extends Node:
 var art=preload("res://scripts/interior.gd").new()
 var garden=preload("res://scripts/botanical_garden.gd").new()
 func hare()->Node3D:
  var layer:=CanvasLayer.new();add_child(layer)
  add_child(garden);garden.configure(self,layer)
  var rabbit=preload("res://scripts/orchard_hare.gd").new()
  add_child(rabbit);rabbit.configure(self)
  var actor:Node3D=rabbit.animal
  rabbit.remove_child(actor);actor.rotation.y=PI
  return actor

func _initialize():
 bake.call_deferred()

func lamp(port:Viewport,angle:Vector3,power:float,tint:Color):
 var light:=DirectionalLight3D.new()
 port.add_child(light);light.rotation_degrees=angle;light.light_energy=power;light.light_color=tint

func portrait(key:String)->Node3D:
 if key=="reedhare":
  var studio:=Studio.new();root.add_child(studio)
  var bunny:=studio.hare();studio.queue_free()
  return bunny
 var spec:Dictionary
 var model:PackedScene
 if key in Species.KINDS:spec=Species.specimen(key,"")
 else:
  var rig:String=Species.LABELS.find_key(key)
  var colors:Array=Fauna.COLORS[rig]
  spec={"rig":rig,"key":key,"pigment":Color(colors[0]),"light":Color(colors[1])}
  model=load("res://addons/avatar/fauna/models/"+rig+".scn")
 var animal:=Animal.new()
 animal.configure(Fauna.Genome.create(spec,"atlas",1),model)
 animal.ground.hide();animal.animate(.16,0.)
 return animal

func bake():
 var keys:Array=Species.KINDS.keys()+Species.LABELS.values()+["reedhare"]
 var atlas:=Image.create(COLS*SIDE,ceili(keys.size()/float(COLS))*SIDE,false,Image.FORMAT_RGBA8)
 var port:=SubViewport.new();port.own_world_3d=true;port.transparent_bg=true
 port.size=Vector2i(640,640);port.msaa_3d=Viewport.MSAA_4X
 port.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 root.add_child(port)
 var cam:=Camera3D.new();port.add_child(cam)
 cam.projection=Camera3D.PROJECTION_ORTHOGONAL
 cam.environment=Environment.new()
 cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 cam.environment.ambient_light_color=Color("fff5e9")
 cam.environment.ambient_light_energy=.77
 lamp(port,Vector3(-47,-40,0),1.07,Color("fff2e0"))
 lamp(port,Vector3(-21,137,0),1.4,Color("afeaff"))
 var cells:={}
 for i in keys.size():
  var body:=portrait(keys[i]);port.add_child(body)
  var aim:=Vector3.UP*.6
  cam.look_at_from_position(aim+Vector3(-4,1.6,3),aim)
  cam.size=3.9
  await process_frame
  await RenderingServer.frame_post_draw
  var shot:=port.get_texture().get_image()
  var bounds:=shot.get_used_rect()
  if bounds.size.x<10 or bounds.position.x<=0 or bounds.position.y<=0 or bounds.end.x>=640 or bounds.end.y>=640:
   push_error("Check frame for "+keys[i]+" "+str(bounds));quit(1);return
  var cell:=shot.get_region(bounds);cell.convert(Image.FORMAT_RGBA8)
  var s:=float(SIDE-10)/maxi(cell.get_width(),cell.get_height())
  cell.resize(roundi(s*cell.get_width()),roundi(s*cell.get_height()),Image.INTERPOLATE_LANCZOS)
  var corner:=Vector2i(i%COLS,floori(float(i)/COLS))*SIDE
  atlas.blit_rect(cell,Rect2i(Vector2i.ZERO,cell.get_size()),corner+(Vector2i.ONE*SIDE-cell.get_size())/2)
  cells[keys[i]]=Rect2(corner,Vector2.ONE*SIDE)
  port.remove_child(body);body.free()
 atlas.fix_alpha_edges()
 var texture:=PortableCompressedTexture2D.new()
 texture.keep_compressed_buffer=true
 texture.create_from_image(atlas,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
 texture.set_meta("plates",cells)
 if ResourceSaver.save(texture,OUT)!=OK:quit(1);return
 print("PASS baked ",cells.size()," field guide portraits")
 quit()
