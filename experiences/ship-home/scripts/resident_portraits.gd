# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One contact sheet per set of new faces. Only the textures survive the
## photograph. Opening a panel never borrows or modifies a live NPC.
const Citizen=preload("res://addons/avatar/chubriki/citizen.gd")
const TILE:=256
# Leave room for both ear tips inside the circular crop and keep each
# resident within one cell of the shared portrait sheet.
const SPAN:=.675
const BATCH:=8
const LIMIT:=32
static var _circle:=_aperture()
static var _prints:Dictionary={}
static var _requests:Dictionary={}
static var _busy:=false

# The label, job counters and seat number can change during the same trip.
# The four inputs used by Citizen.build are the complete identity of a print.
static func key(person:Dictionary)->Array:
 return [person.id,person.model,person.get("uniform",Color.TRANSPARENT),person.get("role","")]

# The seat map has square photos. The other three counters use round
# medallions. Keep the same print and crop only the drawing, not the layout.
static func _aperture()->PackedVector2Array:
 var uv:=PackedVector2Array()
 for i in 64:uv.append(Vector2(.5,.5)+Vector2.from_angle(TAU*i/64.)*.499)
 return uv

static func draw(panel:CanvasItem,rect:Rect2,person:Dictionary,medallion:=true)->void:
 if DisplayServer.get_name()=="headless" or not panel.is_inside_tree():return
 var face:=key(person)
 if _prints.has(face):
  var photos:Array=_prints[face]
  _prints.erase(face)
  _prints[face]=photos
  var width:=rect.size.x*panel.get_screen_transform().x.length()
  var texture:Texture2D=photos[1 if width<=80. else 0]
  if medallion:
   var crop:=Transform2D(Vector2(rect.size.x,0),Vector2(0,rect.size.y),rect.position)
   panel.draw_colored_polygon(crop*_circle,Color.WHITE,_circle,texture)
  else:panel.draw_texture_rect(texture,rect,false)
  return
 # A worker can appear in the list, the detail card and a flight at once.
 # Store instance IDs only, so a closed or replaced menu cannot be retained.
 if not _requests.has(face):_requests[face]={}
 _requests[face][panel.get_instance_id()]=true
 if not _busy:
  _busy=true
  panel.get_tree().process_frame.connect(_expose,CONNECT_ONE_SHOT)

static func _expose()->void:
 var group:Array=[]
 var tree:SceneTree
 for face:Array in _requests.keys():
  var needed:=false
  for id:int in _requests[face]:
   var panel:=instance_from_id(id) as CanvasItem
   if panel and panel.is_visible_in_tree():
    tree=panel.get_tree()
    needed=true
    group.append(face)
    break
  if not needed:_requests.erase(face)
  if group.size()==BATCH:break
 if group.is_empty():
  _busy=false
  return
 var view:=SubViewport.new()
 view.name="ResidentPortraits"
 view.size=Vector2i(TILE*group.size(),TILE)
 view.transparent_bg=true
 view.own_world_3d=true
 view.gui_disable_input=true
 view.msaa_3d=Viewport.MSAA_4X
 view.render_target_update_mode=SubViewport.UPDATE_ONCE
 tree.root.add_child(view)
 _studio(view)
 for i in group.size():
  var face:Array=group[i]
  var actor:=Citizen.new()
  actor.process_mode=Node.PROCESS_MODE_DISABLED
  view.add_child(actor)
  actor.build(face[0],face[1],face[2],1.,face[3],true)
  actor.player.pause()
  actor.head.still(actor.look.joy)
  actor.rotation.y=.23
  actor.position.x=(i-.5*(group.size()-1))*SPAN
 RenderingServer.frame_post_draw.connect(_develop.bind(view,group),CONNECT_ONE_SHOT)

static func _studio(view:SubViewport)->void:
 var camera:=Camera3D.new()
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 camera.size=SPAN
 camera.position=Vector3(0,.779,1.65)
 var sky:=Environment.new()
 sky.background_mode=Environment.BG_COLOR
 sky.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 sky.ambient_light_color=Color("cad9f2")
 sky.ambient_light_energy=.56
 sky.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 sky.tonemap_exposure=1.19
 sky.tonemap_white=5.1
 camera.environment=sky
 view.add_child(camera)
 for spec in [[Vector3(-38,-38,0),Color("ffe7cc"),1.45],
    [Vector3(-15,59,0),Color("cbdcff"),.44],
    [Vector3(-21,145,0),Color("ffdaad"),1.95]]:
  var lamp:=DirectionalLight3D.new()
  lamp.rotation_degrees=spec[0]
  lamp.light_color=spec[1]
  lamp.light_energy=spec[2]
  view.add_child(lamp)

static func _develop(view:SubViewport,group:Array)->void:
 var tree:=view.get_tree()
 var sheet:=view.get_texture().get_image()
 view.queue_free()
 for i in group.size():
  var face:Array=group[i]
  var waiting:Dictionary=_requests[face]
  _requests.erase(face)
  if not sheet or sheet.is_empty():continue
  var photo:=sheet.get_region(Rect2i(i*TILE,0,TILE,TILE))
  photo.fix_alpha_edges()
  var full:=ImageTexture.create_from_image(photo)
  photo.shrink_x2()
  photo.shrink_x2()
  _prints[face]=[full,ImageTexture.create_from_image(photo)]
  if _prints.size()>LIMIT:_prints.erase(_prints.keys().front())
  for id:int in waiting:
   var panel:=instance_from_id(id) as CanvasItem
   if panel:panel.queue_redraw()
 _busy=not _requests.is_empty()
 if _busy:tree.process_frame.connect(_expose,CONNECT_ONE_SHOT)
