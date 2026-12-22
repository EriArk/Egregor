# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## A single physical machine. The desk is a monitor of this same bay.
## Only the successful inventory transaction starts a cycle. No resources
## are read back from these transient meshes, lights or sounds.
const MaterialTray=preload("split_samples.gd")
const Cycle=preload("splitter_cycle_sound.gd")
const Art=preload("interior.gd")
const SPAN:=1.45
const LIVE:=Color("86e4cf")
const SAFE:=Color("ffc16b")
const STEEL:=Color("637580")
const DARK:=Color("14272f")
const PIPE:=[Vector3(1.07,1.70,.12),Vector3(1.07,1.78,.56),Vector3(.35,1.78,.56),Vector3(.35,1.78,.26)]
const DOTS:=32
# Reserved only while the receiver is on screen. The character, helmet
# and visitors share the regular cabin layer and can stand at the drawer.
const MONITOR_LAYER:=1<<13
var observed:Array[VisualInstance3D]=[]
var home
var art:ShipInterior
var meter:MeshInstance3D
var tray:=Node3D.new()
var feed:=Node3D.new()
var support:=Node3D.new()
var blade:MeshInstance3D
var pane:MeshInstance3D
var laser:MeshInstance3D
var lamps:Array[MeshInstance3D]=[]
var packets:Array[MeshInstance3D]=[]
var flakes:=MultiMeshInstance3D.new()
var path:=Curve3D.new()
var lamp:=OmniLight3D.new()
var motor:=AudioStreamPlayer3D.new()
var samples:=MaterialTray.new()
var remaining:=0.
var initial:=0.
var pilot:=""
var model:=""
var devices
var screen:SubViewport
var lens:Camera3D
var shown:=false
var gain:=1.
var colours:Array[Color]=[]
var anchors:Array[Vector3]=[]

func setup(ship,interior:ShipInterior,level:MeshInstance3D)->void:
 home=ship;art=interior;meter=level;samples.art=art
 set_process(false)
 # The moving trim is mounted after cabin batching. The original receiver
 # housing, tank silhouettes, board reader, targets and collision stay put.
 add_child(tray);tray.position=Vector3(1.07,.735,.38)
 art.box(tray,Vector3.ZERO,Vector3(.64,.058,.41),STEEL)
 art.cylinder(tray,Vector3(0,.045,.01),.195,.035,Art.BRASS)
 art.cylinder(tray,Vector3(0,.065,.01),.168,.018,LIVE)
 art.box(tray,Vector3(0,.004,.21),Vector3(.23,.038,.011),DARK)
 art.box(tray,Vector3(0,.004,.216),Vector3(.165,.009,.005),LIVE,false,true)
 tray.add_child(feed)
 add_child(support)
 blade=art.box(support,Vector3(1.07,1.42,.633),Vector3(.55,.071,.052),Art.BRASS)
 art.box(blade,Vector3(0,0,.028),Vector3(.415,.031,.008),DARK)
 for i in 7:
  art.box(blade,Vector3((i-3)*.056,0,.034),Vector3(.025,.026,.006),SAFE).rotation.z=-.26
 pane=art.box(support,Vector3(1.07,1.42,.62),Vector3(.532,.56,.009),LIVE)
 var glass:=StandardMaterial3D.new()
 glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 glass.albedo_color=Color(.27,.81,.85,.15)
 glass.roughness=.16
 pane.material_override=glass
 laser=art.box(support,Vector3(1.07,1.,.594),Vector3(.51,.012,.011),LIVE,false,true)
 for i in 6:
  lamps.append(art.box(self,Vector3(.895+.07*i,.57,.288),Vector3(.046,.085,.022),DARK))
 for point in PIPE:path.add_point(point)
 var bubble:=SphereMesh.new()
 bubble.radial_segments=10;bubble.rings=5
 for i in 8:
  var bead:=MeshInstance3D.new();add_child(bead)
  bead.mesh=bubble
  bead.material_override=art.material(SAFE if i==0 else LIVE,true)
  packets.append(bead)
 _particles()
 add_child(lamp);lamp.position=Vector3(1.07,1.12,.816)
 lamp.omni_range=1.03;lamp.shadow_enabled=false
 home.studio.service_lights.append(lamp)
 add_child(motor)
 motor.position=Vector3(1.07,1.,.42)
 motor.bus=&"Engineering" if AudioServer.get_bus_index(&"Engineering")>=0 else &"Effects"
 motor.unit_size=1.15;motor.max_distance=5.4;motor.volume_db=-6.
 if home.sound.enabled:motor.stream=Cycle.sample(SPAN)
 _idle()

func _particles()->void:
 add_child(flakes)
 var cloud:=MultiMesh.new();cloud.transform_format=MultiMesh.TRANSFORM_3D
 cloud.use_colors=true
 var shape:=BoxMesh.new();shape.size=Vector3(.013,.023,.012)
 var stone:=StandardMaterial3D.new()
 stone.vertex_color_use_as_albedo=true
 stone.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 shape.material=stone
 cloud.mesh=shape;cloud.instance_count=DOTS
 flakes.multimesh=cloud
 flakes.custom_aabb=AABB(Vector3(.78,.74,.25),Vector3(.58,.74,.38))

func _clear_samples()->void:
 for node in feed.get_children():
  node.hide();node.queue_free()
 colours.clear();anchors.clear()

func _load(lines:Array)->void:
 _clear_samples()
 var lots:Dictionary={}
 for line in lines:
  var item:Dictionary=line.get("row",{})
  if item.is_empty() or line.get("quantity",0)<=0:continue
  # Repeated ingredients share one specimen. The receipt retains the
  # exact count, token and origin of every piece including each fish.
  var key:String=item.kind+"/"+item.sku
  if not lots.has(key):lots[key]=item
 var count:=lots.size()
 if count==0:return
 var cols:=ceili(sqrt(float(count)))
 var rows:=ceili(float(count)/cols)
 var i:=0
 for key in lots:
  var specimen:=Node3D.new();feed.add_child(specimen)
  var row:=floori(float(i)/cols)
  var cells:=mini(cols,count-cols*row)
  var x:=(i%cols-(cells-1)*.5)*.38/cols
  var z:=(row-(rows-1)*.5)*.26/rows
  specimen.position=Vector3(x,0.,z)
  specimen.rotation.y=(i%3-1)*.24
  var scale_factor:=minf(1.,minf(1.32/cols,1.23/rows))
  specimen.scale=Vector3.ONE*scale_factor
  colours.append(samples.sample(specimen,lots[key]))
  anchors.append(specimen.position)
  i+=1

func begin(lines:Array)->void:
 _close_view()
 _load(lines)
 pilot=home.profile;model=home.store.model;devices=home.flight.avionics.world.devices
 initial=meter.scale.y if meter.visible else 0.
 var panel=home.computer.splitter
 if not lines.is_empty() and is_same(panel.last_batch,lines):
  initial=clampf(panel.fuel_before/home.flight.avionics.TANK,0.,1.)
 gain=clampf(home.instruments.effect_gain,0.,1.)
 remaining=SPAN
 set_process(true)
 _pose(0.)
 var mixer=home.sound
 if motor.stream and not mixer.silent and mixer.values.get("Effects",0)>0 and mixer.values.get("Game volume",0)>0:
  motor.volume_db=-6. if mixer.spatial.room.engineering(home) else -21.
  motor.play()

func view(resolution:Vector2i)->Texture2D:
 if remaining<=0. or not is_inside_tree() or DisplayServer.get_name()=="headless" or RenderingServer.get_video_adapter_name().is_empty():return null
 if not screen:
  screen=SubViewport.new()
  screen.disable_3d=false;screen.gui_disable_input=true
  screen.audio_listener_enable_3d=false
  screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
  add_child(screen)
  screen.world_3d=get_world_3d()
  lens=Camera3D.new();screen.add_child(lens)
  lens.cull_mask=MONITOR_LAYER
  lens.near=.035;lens.far=3.5
  lens.make_current()
 screen.size=resolution.clamp(Vector2i(32,18),Vector2i(864,486))
 if not shown:
  shown=true
  # Fixed panel geometry is part of the service deck's material batches.
  # The manifold owns all moving parts including the currently loaded tray.
  for node in home.service_meshes.get_children():
   if node is MeshInstance3D:_observe(node)
  for node in get_parent().find_children("*","VisualInstance3D",true,false):_observe(node)
  for light in home.studio.service_lights:_observe(light)
  home._service_visible(true)
  _look(1.-remaining/SPAN)
  screen.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 return screen.get_texture()

func _observe(node:VisualInstance3D)->void:
 if node.layers&MONITOR_LAYER:return
 node.layers|=MONITOR_LAYER
 observed.append(node)

func _close_view()->void:
 if not shown:return
 shown=false
 screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
 for node in observed:
  if is_instance_valid(node):node.layers&=~MONITOR_LAYER
 observed.clear()

func _look(t:float)->void:
 # Start close to the loading drawer and follow the pressure head out
 # toward the visible pump. The captain's own camera never changes.
 var p:=smoothstep(.435,.766,t)
 var eye:=Vector3(1.20,1.175,1.42).lerp(Vector3(.83,1.48,2.43),p)
 var focus:=Vector3(1.068,1.026,.39).lerp(Vector3(.49,1.157,.38),p)
 lens.fov=lerpf(46.,49.,p)
 lens.global_transform=global_transform*Transform3D(Basis.looking_at(focus-eye,Vector3.UP),eye)

func _fill(amount:float)->void:
 meter.visible=amount>0.
 meter.scale.y=maxf(.001,amount)
 meter.position.y=.50+amount*.5
 meter.material_override=art.material(SAFE if amount<.2 else LIVE,true)

func _pose(t:float)->void:
 var load:=smoothstep(.01,.22,t)
 var lock:=smoothstep(.20,.37,t)*(1.-smoothstep(.795,.995,t))
 tray.position.z=.38+.157*(1.-load)
 blade.position.y=1.42-.565*lock
 pane.visible=lock>.005
 pane.scale.y=maxf(.001,lock)
 pane.position.y=1.42-.28*lock
 var broken:=smoothstep(.39,.657,t)
 feed.visible=broken<1.
 feed.position=Vector3(0,.078+.156*(1.-load)+.093*broken,.01+.13*(1.-load))
 feed.scale=Vector3.ONE*maxf(.001,1.-broken)
 var pressure:=smoothstep(.31,.48,t)*(1.-smoothstep(.65,.81,t))
 laser.visible=pressure>.04;laser.position.y=lerpf(1.226,.857,smoothstep(.36,.64,t))
 lamp.light_color=Color("ecf9ff").lerp(LIVE,smoothstep(.29,.53,t))
 for i in lamps.size():
  var shade:=LIVE if i+1<=t*6. else SAFE if i<=t*6. else DARK
  lamps[i].material_override=art.material(shade,shade!=DARK)
 flakes.visible=not colours.is_empty() and t>.405 and t<.767
 if flakes.visible:_scatter(t)
 var head:=clampf((t-.68)/.266,0.,1.)
 var front:=path.sample_baked(path.get_baked_length()*minf(1.,head*1.38))
 var surge:=smoothstep(.628,.721,t)
 var arrival:=smoothstep(.839,.971,t)
 var pump:=front.lerp(Vector3(0.,1.05,.42),arrival)+Vector3.BACK*.163
 lamp.position=Vector3(1.07,1.12,.816).lerp(pump,surge)
 lamp.light_energy=(.29+.64*pressure+.49*surge)*(1.-smoothstep(.956,1.,t))*gain
 for i in packets.size():
  var bead:=packets[i]
  var pulse:=head*1.38-i*.052
  bead.visible=pulse>0. and pulse<1.
  if bead.visible:
   bead.position=path.sample_baked(path.get_baked_length()*pulse)
   var radius:=(.049-i*.0024)*smoothstep(-.003,.055,pulse)*(1.-smoothstep(.935,1.,pulse))
   bead.scale=Vector3.ONE*maxf(.001,radius*2.)
 var a=home.flight.avionics
 _fill(lerpf(initial,clampf(a.fuel/a.TANK,0.,1.),smoothstep(.815,.977,t)))
 if shown:_look(t)

func _scatter(t:float)->void:
 for i in DOTS:
  var index:=i%colours.size()
  var u:=clampf((t-.405-.0062*i)/.168,0.,1.)
  var angle:=i*2.4+u*3.6
  var arc:=sin(PI*u)
  var start:=Vector3(1.07,.93,.41)+anchors[index]
  var point:=start.lerp(Vector3(1.07,1.39,.393),u)
  point+=Vector3(.094*cos(angle),.033*sin(angle*2.),.093*sin(angle))*arc
  var frame:=Basis.from_euler(Vector3(angle,angle*.7,angle*1.3))*maxf(.001,arc*(.82+.22*gain))
  flakes.multimesh.set_instance_transform(i,Transform3D(frame,point))
  flakes.multimesh.set_instance_color(i,colours[index].lerp(LIVE,u).lightened(.26))

func _idle()->void:
 remaining=0.;devices=null;_close_view();set_process(false)
 feed.hide();flakes.hide();laser.hide();pane.hide()
 blade.position.y=1.42;tray.position.z=.38
 lamp.light_energy=0.
 for bead in packets:bead.hide()
 for i in lamps.size():lamps[i].material_override=art.material(LIVE if i==0 else DARK,i==0)
 _clear_samples()

func _process(dt:float)->void:
 if home.profile!=pilot or home.store.model!=model or home.flight.avionics.world.devices!=devices:
  motor.stop();_idle();return
 if shown and not home.computer.splitter.visible:_close_view()
 var pause:bool=home.paused or home.suspended_for_focus
 if motor.stream and motor.stream_paused!=pause:motor.stream_paused=pause
 if pause:return
 remaining=maxf(0.,remaining-dt)
 _pose(1.-remaining/SPAN)
 if remaining<=0.:_idle()
