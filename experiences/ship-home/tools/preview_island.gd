# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Render either a published island key or a candidate file through the same island builder.
const Plan:=preload("res://scripts/island_plan.gd")
const Settlement:=preload("res://scripts/island_settlement.gd")
func _initialize() -> void:
 render.call_deferred()

func render() -> void:
 var args:=OS.get_cmdline_user_args()
 if args.size()!=2 or not args[1].is_absolute_path():
  printerr("Supply an island key or candidate JSON path, then an absolute PNG output path");quit(1);return
 var layout:Variant
 if args[0].is_absolute_path():layout=JSON.parse_string(FileAccess.get_file_as_string(args[0]))
 else:layout=Settlement.catalog().get(args[0])
 if not layout is Dictionary or layout.get("revision")!=Plan.VERSION:
  printerr("Unknown island or generator revision");quit(1);return
 var world:=Node3D.new()
 root.add_child(world)
 var env:=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("b7d1d5")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("e2e3da");env.ambient_light_energy=.87
 env.fog_enabled=true;env.fog_density=.0035;env.fog_light_color=Color("becfd1")
 var atmosphere:=WorldEnvironment.new();atmosphere.environment=env;world.add_child(atmosphere)
 var sun:=DirectionalLight3D.new();world.add_child(sun);sun.rotation_degrees=Vector3(-48,-35,0)
 sun.light_color=Color("fff0ce");sun.light_energy=1.05;sun.shadow_enabled=true
 var coast:=Plan.Coast.new();var geo:Dictionary=layout.terrain
 var ground:=coast.build(world,Vector3.ZERO,geo.radius,64,geo.angle,geo.form)
 coast.plant_shore(ground,geo.radius,geo.angle,geo.form,func(p:Vector2):return Plan.occupied(layout,p,.65))
 Settlement.new().build(ground.get_parent(),layout,ShipInterior.new(),8)
 var target:=Vector3.ZERO
 var span:=12.0
 if not layout.plots.is_empty():
  for lot:Dictionary in layout.plots:target+=Plan.point(lot.center)
  target/=layout.plots.size()
  for lot:Dictionary in layout.plots:span=maxf(span,target.distance_to(Plan.point(lot.center))*1.65)
 else:span=geo.radius*1.9
 var camera:=Camera3D.new();world.add_child(camera)
 camera.fov=46;camera.far=2000
 camera.position=target+Vector3(.41,.55,1).normalized()*span*1.9
 camera.look_at(target+Vector3.UP)
 for frame in 4:await process_frame
 await RenderingServer.frame_post_draw
 var result:=root.get_texture().get_image().save_png(args[1])
 quit(0 if result==OK else 1)
