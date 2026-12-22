# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Run headless for geometry, or with a renderer for the two sky quality paths.
const Field:=preload("res://scripts/field_sky.gd")
const R:=Field.R
var errors:Array[String]=[]

func check(ok:bool,why:String) -> void:
 if not ok:errors.append(why)

func _initialize() -> void:
 run.call_deferred()

func exposure(ink:ShaderMaterial,time:float) -> Image:
 ink.set_shader_parameter("field_time",time)
 await process_frame
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 image.resize(96,54,Image.INTERPOLATE_BILINEAR)
 return image

func coverage(a:Image,b:Image) -> int:
 var changed:=0
 for y in a.get_height():
  for x in a.get_width():
   if absf(a.get_pixel(x,y).get_luminance()-b.get_pixel(x,y).get_luminance())>.035:changed+=1
 return changed

# Only change the background batch. Keep the belt, streams and sky clock fixed.
func check_backdrop(stars:MultiMesh) -> void:
 var count:=stars.visible_instance_count
 stars.visible_instance_count=0
 await process_frame
 await RenderingServer.frame_post_draw
 var empty:=root.get_texture().get_image()
 stars.visible_instance_count=count
 await process_frame
 await RenderingServer.frame_post_draw
 var lit:=root.get_texture().get_image()
 var highlights:=0
 for y in lit.get_height():
  for x in lit.get_width():
   if lit.get_pixel(x,y).get_luminance()-empty.get_pixel(x,y).get_luminance()>.12:highlights+=1
 print("BACKGROUND star highlights ",highlights)
 check(highlights>24,"External stars visible through gaps in the field")

func run() -> void:
 var art=preload("res://scripts/interior.gd").new()
 var scene:=Node3D.new()
 root.add_child(scene)
 art.build_sky(scene)
 var sky:ShaderMaterial=art.sky_environment.sky.sky_material
 var field:=Field.new()
 var camera:=Camera3D.new()
 camera.far=2400.
 scene.add_child(camera)
 camera.current=true
 var graphics:=DisplayServer.get_name()!="headless"
 var streams=art.field_streams
 var video=root.get_node("GameDisplay")
 await process_frame
 check(streams.has_meta(video.DETAILS),"Quality tracking")
 var belt:Mesh=art.cradle_belt.mesh
 check(belt.get_surface_count()==1,"Single shared belt")
 if graphics:check(is_equal_approx(streams.ink.get_shader_parameter("current_rate"),streams.CURRENT_RATE),"Crest and reflection clocks agree")
 for i in R.CENTRES.size():
  var start:Vector3=R.ORIGINS[i]
  var first:=field.update(art,i,start)
  var geometry:ArrayMesh=streams.mesh
  check(geometry.get_surface_count()==1,"Batched paths")
  var points:PackedVector3Array=geometry.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
  for path in streams.PATHS.size():
   var start_km:=points[path*streams.SAMPLES*streams.ACROSS]
   check((start_km*streams.KM*R.MAP_SCALE+R.CENTRES[i]).length()<.001,"Source anchor")
  var crossing:Vector3=start+points[streams.SAMPLES/2*streams.ACROSS]*streams.KM
  # One second of lateral cruise. The nearest thread should move visibly
  # while the Source stays at essentially the same bearing.
  var fibre_start:int=streams.PATHS.size()*streams.SAMPLES*streams.ACROSS
  var near:=Vector3.INF
  for j in range(fibre_start,points.size(),2):
   var delta:Vector3=points[j]*streams.KM-(crossing-start)
   if delta.length_squared()<near.length_squared():near=delta
  var offset:=first.cross(Vector3.UP).normalized()*R.CRUISE_SPEED
  var far:Vector3=-R.atlas_position(i,crossing)/R.MAP_SCALE
  var shift:=near.angle_to(near-offset)
  check(near.is_finite() and shift>far.angle_to(far-offset)*10.,"Close strand parallax %d"%i)
  for band in streams.bands[i]:
   var period:float=TAU/(2.6*streams.CURRENT_RATE*(.48+.12*sin(band.phase*2.)))
   check(period>16. and period<29.,"Slow crest %d"%i)
  streams.sample(i,crossing,0.)
  var ray:Vector3=streams.direction
  var power:float=streams.energy
  check(power>.1 and ray.is_finite() and streams.tint.b>streams.tint.r,"First cyan crest %d"%i)
  streams.sample(i,crossing,1.5)
  check(not is_equal_approx(power,streams.energy) and not ray.is_equal_approx(streams.direction),"Moving light at rest %d"%i)
  streams.sample(i,start+Vector3.UP*37000.,2.)
  check(is_zero_approx(streams.energy),"Dark outside ribbons %d"%i)
  check(first.is_equal_approx(-R.CENTRES[i].normalized()),"Origin bearing %d"%i)
  check(field.radius>0. and field.scatter==0.,"Clear starting point %d"%i)
  var at:=field.cloud
  var src:=field.update(art,i,at)
  var eye:Vector3=R.CENTRES[i]+(at-start)*R.MAP_SCALE
  check(src.is_equal_approx(-eye.normalized()) and not src.is_equal_approx(first),"In-lane bearing %d"%i)
  check(is_equal_approx(field.scatter,1.),"Inside the bank %d"%i)
  if graphics:
   check(art.cradle_belt.mesh==belt and art.cradle_belt.ink.get_shader_parameter("atlas_eye").is_equal_approx(eye),"Belt follows atlas %d"%i)
   var dots:PackedVector4Array=sky.get_shader_parameter("cluster_positions")
   check(dots.size()==3,"Cluster uniforms %d"%i)
   for j in mini(dots.size(),field.neighbours.size()):
    var marker:=dots[j]
    var real:Vector3=R.CENTRES[field.neighbours[j]]-eye
    check(Vector3(marker.x,marker.y,marker.z).is_equal_approx(real.normalized()),"Atlas neighbour %d/%d"%[i,j])
  field.update(art,i,at+Vector3.UP*field.radius*1.1)
  check(field.scatter==0.,"Beyond bank %d"%i)
  check(field.update(art,i,start).is_equal_approx(first),"Return bearing %d"%i)
  check(streams.mesh==geometry,"No path rebuild in flight")
  if not graphics:continue
  art.field_stars.hide() # No chance alignment of a star with a dark centre.
  camera.basis=Basis.looking_at(first,Vector3.UP)
  for simple in [false,true]:
   sky.set_shader_parameter("simple_field",simple)
   await process_frame
   await RenderingServer.frame_post_draw
   var frame:=root.get_texture().get_image()
   var middle:=frame.get_size()/2
   var luma:=frame.get_pixelv(middle).get_luminance()
   print("CORE ",i," basic=",simple," Y=",luma)
   check(luma>.6,"Unlit heart %d/%s"%[i,simple])
   # A single hot pixel also passes the centre test. Sample the body of
   # the Cradle at five degrees, inside the approved shell in all four ports.
   var radius:=frame.get_height()*.5*tan(deg_to_rad(5.))/tan(deg_to_rad(camera.fov*.5))
   var bright:=0
   for j in 24:
    var at_pixel:=Vector2(middle)+Vector2.RIGHT.rotated(TAU*j/24.)*radius
    if frame.get_pixelv(Vector2i(at_pixel)).get_luminance()>.42:bright+=1
   check(bright>=18,"Cradle lost its luminous shell %d/%s (%d/24)"%[i,simple,bright])
  # Keep the camera, sky clock and ship fixed. Only the stream clock advances.
  art.field_stars.show()
  video.values.Lighting="Basic" if i%2==0 else "Full"
  video.apply()
  check(streams.ink.get_shader_parameter("simple_field")== (i%2==0),"Live lighting preset %d"%i)
  for direction in [first,-first]:
   camera.basis=Basis.looking_at(direction,Vector3.UP)
   if i==0 and direction==-first:await check_backdrop(art.field_stars.multimesh)
   var still:=await exposure(streams.ink,3.)
   var later:=await exposure(streams.ink,5.)
   if direction==-first:
    var dark:=0
    for y in still.get_height():
     for x in still.get_width():
      if still.get_pixel(x,y).get_luminance()<.10:dark+=1
    check(dark>still.get_width()*still.get_height()*.35,"Clear sky between currents %d"%i)
   var changed:=coverage(still,later)
   print("FIELD ",i," facing source=",direction==first," changed=",changed)
   check(changed>50,"Visible motion on both sides of region %d"%i)
 print("CRADLE: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
