# SPDX-License-Identifier: GPL-3.0-or-later
# Design study only. Use the prepared Ship Home project with SHIP_HELM_SHOTS set.
extends SceneTree

var home
var dest:=OS.get_environment("SHIP_HELM_SHOTS")
var target:Vector2
const DEFAULT_ASSISTED:=true
var assisted:=DEFAULT_ASSISTED
var landing:=false
var jumping:=false

func _initialize() -> void:run.call_deferred()

func run() -> void:
 if dest.is_empty() or DirAccess.make_dir_recursive_absolute(dest)!=OK:
  push_error("Set SHIP_HELM_SHOTS to an output directory")
  quit(1)
  return
 home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 home.store.directory="user://helm-preview-"+str(Time.get_ticks_usec())
 home._load_profile("navigator")
 home._pause(false)
 var f=home.flight
 home.walker.sit()
 f.mode=f.Mode.FLYING
 f.location=Vector3(0,350,400)
 f.sync_view()
 for i in 80:await physics_frame
 home.process_mode=Node.PROCESS_MODE_DISABLED
 for layer in home.find_children("*","CanvasLayer",true,false):layer.hide()
 var helm=home.instruments
 helm.canopy.hide()
 helm.scope_label.hide()
 home.walker.pilot_camera.make_current()
 for key in f.art.helm_keys+f.art.helm_dials:
  for node in key.get_children():
   if node is Label3D or node is Sprite3D or (node is MeshInstance3D and node.mesh is QuadMesh):
    node.hide()
 for side in 2:
  panel(f.art.helm_keys[side],Vector2i(442,189),side)
  panel(f.art.helm_dials[side],Vector2i(225,225),side+2)
 var layer:=CanvasLayer.new()
 root.add_child(layer)
 var glass:=Control.new()
 layer.add_child(glass)
 glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 glass.draw.connect(windscreen.bind(glass))
 var failed:=false
 for scene in ["flight","jump","arrival"]:
  landing=scene=="arrival"
  jumping=scene=="jump"
  if landing:frame(0,Vector3(-38,20,-14))
  elif jumping:frame(0,Vector3(210,88,-250))
  else:frame(1,Vector3(-585,95,16))
  if jumping and (f.avionics.route!=1 or f.avionics.blocker("jump")!=""):
   push_error("The plotted route must be ready to jump")
   failed=true
  if landing and not f.in_approach(0):
   push_error("The approach must be inside the actual assist window")
   failed=true
  var shots:Array[Image]=[]
  if not Rect2(0,0,1280,720).has_point(target):
   push_error("The destination has left the pilot view")
   failed=true
  for simple in [DEFAULT_ASSISTED,not DEFAULT_ASSISTED]:
   assisted=simple
   var mode:="assisted" if assisted else "simulation"
   for node in f.art.radar.get_children():
    if node is MeshInstance3D and node.mesh is QuadMesh:node.visible=not assisted
   helm.scanner.hide()
   for screen in screens:
    screen.render_target_update_mode=SubViewport.UPDATE_ONCE
    screen.get_child(0).queue_redraw()
   glass.queue_redraw()
   for j in 3:await process_frame
   await RenderingServer.frame_post_draw
   var shot:=root.get_texture().get_image()
   shots.append(shot)
   if not save(shot,mode+"-"+scene):failed=true
  if not await compare(shots,scene):failed=true
 home.queue_free()
 await process_frame
 quit(1 if failed else 0)

func save(shot:Image,name:String) -> bool:
 var ok:=shot.save_png(dest.path_join(name+".png"))==OK
 if ok:print("HELM ",name," ",shot.get_size())
 else:push_error("Could not save "+name)
 return ok

var screens:Array[SubViewport]=[]
var offset:Vector3
var speed:float
var place:String
var steering:float
var heading:int
var pitch:int

func frame(site:int,delta:Vector3) -> void:
 var f=home.flight
 var a=f.avionics
 f.reset(site)
 f.mode=f.Mode.FLYING
 var goal:Vector3=f.landing_point(site)
 offset=delta
 f.location=goal+offset
 a.navigate_to(f.Regions.BERTH_CONTACT[site])
 a.permit=site if landing else -1
 place=f.NAMES[site]
 speed=4 if landing else 18
 f.velocity=-offset.normalized()*speed
 f.throttle=speed/22.0
 f.attitude=Basis.looking_at(-offset.normalized(),Vector3.UP)*Basis(Vector3.UP,.20)*Basis(Vector3.RIGHT,-.13 if landing else -.06)
 if jumping:
  a.plot()
  speed=0
  f.velocity=Vector3.ZERO
  f.throttle=0
  place=f.Regions.NAMES[a.route]
  offset=-a.jump_axis()*1000
  goal=f.location-offset
  f.attitude=Basis.looking_at(-offset.normalized(),Vector3.UP)
 var nose:Vector3=-f.attitude.z
 heading=posmod(roundi(rad_to_deg(atan2(nose.x,-nose.z))),360)
 pitch=roundi(rad_to_deg(asin(nose.y)))
 f.sync_view()
 target=home.walker.pilot_camera.unproject_position(f.to_global(goal if jumping else goal+Vector3.UP*f.GROUND_Y))
 var course:Vector3=f.attitude.inverse()*-offset
 steering=atan2(course.x,-course.z)
 print("HELM target ",target," HDG ",heading," pitch ",pitch)

# Mount the alternate faces on the original moving consoles, under the in-game camera.
func panel(mount:Node3D,dimensions:Vector2i,id:int) -> void:
 var screen:=SubViewport.new()
 screen.size=dimensions*2
 screen.disable_3d=true
 screen.transparent_bg=true
 screen.handle_input_locally=false
 root.add_child(screen)
 screens.append(screen)
 var c:=Control.new()
 screen.add_child(c)
 c.size=screen.size
 c.draw.connect(instrument.bind(c,id))
 var lens:=MeshInstance3D.new()
 var quad:=QuadMesh.new()
 quad.size=Vector2(dimensions)*.001
 lens.mesh=quad
 lens.position.z=.007
 lens.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 var mat:=StandardMaterial3D.new()
 mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 mat.albedo_texture=screen.get_texture()
 lens.material_override=mat
 mount.add_child(lens)

const ICE:=Color("e0fcff")
const BLUE:=Color("72daff")
const GREEN:=Color("77ffcc")
const IRIS:=Color("b7baff")
const DIM:=Color("83b5cc")
const DEEP:=Color("041721")
const LINE:=Color("225267")

func label(c:Control,x:float,y:float,s:String,px:int,ink:Color=ICE,mid:bool=false,edge:int=0) -> void:
 var font:=ThemeDB.fallback_font
 var at:=Vector2(x,y)
 if mid:at.x-=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
 if edge:c.draw_string_outline(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,edge,Color(DEEP,.9))
 c.draw_string(font,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func path(c:Control,points:Array,ink:Color,w:float=2,glow:bool=false) -> void:
 var verts:=PackedVector2Array(points)
 if glow:
  c.draw_polyline(verts,Color(DEEP,.88),w+2,true)
  c.draw_polyline(verts,Color(ink,.14),w+7,true)
 c.draw_polyline(verts,ink,w,true)

func ring(c:Control,o:Vector2,r:float,ink:Color,w:float=2,start:float=0,end:float=360) -> void:
 c.draw_arc(o,r,deg_to_rad(start),deg_to_rad(end),64,ink,w,true)

func orbit(c:Control,o:Vector2,r:Vector2,ink:Color,w:float=2) -> void:
 var points:=[]
 for i in 65:points.append(o+Vector2.from_angle(i*TAU/64)*r)
 path(c,points,ink,w)

func meter(c:Control,x:int,y:int,w:int,value:float,ink:Color) -> void:
 c.draw_rect(Rect2(x,y,w,7),LINE)
 c.draw_rect(Rect2(x,y,w*value,7),ink)

func instrument(c:Control,id:int) -> void:
 c.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*2)
 match id:
  0:navigation(c)
  1:systems(c)
  2,3:gauge(c,id==2)

# The crest is a pad on approach and a suspended island in flight.
func crest(c:Control,o:Vector2) -> void:
 var tint:=IRIS if jumping else GREEN if landing else BLUE
 ring(c,o,57,LINE,2)
 for i in 4:ring(c,o,58,tint,4,90*i+21,90*i+69)
 if jumping:
  orbit(c,o,Vector2(47,17),BLUE)
  ring(c,o,29,IRIS,3)
  for i in 3:
   var p:=o+Vector2.from_angle(i*TAU/3-PI/2)*29
   c.draw_circle(p,6,ICE)
  c.draw_circle(o,9,IRIS)
 elif landing:
  orbit(c,o+Vector2(0,18),Vector2(43,14),BLUE)
  orbit(c,o+Vector2(0,24),Vector2(37,13),LINE)
  label(c,o.x,o.y+8,"01",35,ICE,true)
  for x in [-34,34]:
   path(c,[o+Vector2(x,6),o+Vector2(x,-13),o+Vector2(x*.75,-21)],tint,3)
 else:
  orbit(c,o,Vector2(46,12),tint,3)
  for i in 3:
   var p:=o+Vector2(i*19-19,-2)
   path(c,[p+Vector2(-15,0),p+Vector2(0,-30 if i==1 else -17),p+Vector2(15,0)],GREEN,3)
  for i in 4:
   orbit(c,o+Vector2(0,12+i*7),Vector2(37-i*9,9-i*2),Color(BLUE,1-i*.16))
  for x in [-26,0,26]:path(c,[o+Vector2(x,12),o+Vector2(x*.4,34)],BLUE)

func navigation(c:Control) -> void:
 crest(c,Vector2(79,94))
 var distance:="%d m"%roundi(offset.length())
 if jumping:
  label(c,157,53,"NEXT REGION" if assisted else "SHIFT  /  01 OF 01",21,IRIS)
  label(c,155,99,place,31)
  label(c,157,144,"1 jump" if assisted else "FUEL COST    %d"%home.flight.avionics.JUMP_COST,25,ICE)
  return
 if assisted:
  label(c,157,53,"CLEARED" if landing else "DESTINATION",21,GREEN if landing else BLUE)
  label(c,155,99,place,31)
  label(c,157,144,distance,32,GREEN)
  if landing:label(c,280,142,"Pad 01",25,DIM)
 else:
  label(c,156,38,"PAD 01  /  CLEARED" if landing else "NAV  /  ISLAND",21,GREEN if landing else BLUE)
  label(c,155,77,place,31)
  path(c,[Vector2(156,92),Vector2(416,92)],LINE)
  label(c,156,125,"RANGE",19,DIM)
  label(c,269,125,distance,25,ICE)
  label(c,156,162,"CLOSING",19,DIM)
  label(c,269,162,"%d m/s"%speed,25,GREEN)

func systems(c:Control) -> void:
 var a=home.flight.avionics
 var o:=Vector2(85,94)
 for i in 3:
  var ink:Color=[BLUE,GREEN,IRIS][i]
  ring(c,o,53+i*6,ink,3,198+9*i,342-9*i)
  ring(c,o,53+i*6,ink,3,18+9*i,162-9*i)
 # Plan view of the saucer with aft nacelles and a lit canopy.
 ring(c,o,36,BLUE,3)
 ring(c,o,28,LINE,2)
 ring(c,o,18,ICE,2)
 ring(c,o,23,GREEN,5,224,316)
 for side in [-1,1]:
  var drive:=o+Vector2(side*21,30)
  path(c,[o+Vector2(side*17,0),o+Vector2(side*34,0)],BLUE,3)
  c.draw_rect(Rect2(drive-Vector2(6,9),Vector2(12,20)),DEEP)
  c.draw_rect(Rect2(drive-Vector2(6,9),Vector2(12,20)),BLUE,false,2)
  c.draw_rect(Rect2(drive+Vector2(-5,13),Vector2(10,4)),GREEN)
 if assisted:
  for i in 2:
   var tint:=GREEN if i else BLUE
   var val:float=a.hull if i else a.shield
   label(c,171,62+i*70,"Hull" if i else "Shield",29,ICE)
   label(c,325,62+i*70,"%d%%"%val,26,tint)
   meter(c,173,76+i*70,230,val/100,tint)
 else:
  label(c,85,24,"%d%%"%a.shield,20,BLUE,true,3)
  label(c,85,177,"%d%%"%a.hull,20,GREEN,true,3)
  for i in 3:
   var x:=178+i*81
   var tint:Color=[GREEN,BLUE,IRIS][i]
   for j in 4:c.draw_rect(Rect2(x,82-17*j,54,11),tint if j<int(a.pips[i]) else LINE)
   label(c,x+27,119,["SYS","ENG","WEP"][i],20,tint,true)
  if jumping:label(c,170,159,"DRIVE   /   READY",21,IRIS)
  else:
   label(c,170,159,"FUEL",20,DIM)
   meter(c,236,147,117,a.fuel/a.TANK,GREEN)
   label(c,362,158,"%d"%a.fuel,21,ICE)

func gauge(c:Control,engine:bool) -> void:
 var o:=Vector2(112.5,112.5)
 var tint:=GREEN if engine else BLUE
 var value:=speed/22.0
 var readout:="%d"%speed
 var title:="SPEED"
 var unit:="m/s"
 if not engine:
  if jumping:
   title="FUEL"
   value=home.flight.avionics.fuel/home.flight.avionics.TANK
   readout="%d"%roundi(value*100)
   unit="%"
   tint=IRIS
  elif landing:
   title="HEIGHT"
   readout="%d"%roundi(offset.y)
   unit="m"
   value=offset.y/home.flight.ASSIST_WINDOW.z
  elif assisted:
   title="ETA"
   var eta:=roundi(offset.length()/speed)
   readout="%d"%eta
   unit="sec"
   value=clampf(eta/60.0,0,1)
  else:
   title="THRUST"
   readout="%d%%"%roundi(home.flight.throttle*100)
   unit="FWD"
 ring(c,o,102,LINE,7,135,405)
 ring(c,o,102,Color(tint,.16),15,135,135+270*value)
 ring(c,o,102,tint,5,135,135+270*value)
 if not assisted:
  for i in 33:
   var v:=Vector2.from_angle(deg_to_rad(135+i*270.0/32))
   path(c,[o+v*92,o+v*(78 if i%4==0 else 86)],tint if i/32.0<value else DIM,2)
 label(c,112,78,title,19,tint,true)
 label(c,112,137,readout,50 if readout.length()<4 else 42,ICE,true)
 label(c,112,169,unit,22,tint,true)

func windscreen(c:Control) -> void:
 if assisted:
  cue(c)
 else:
  scales(c)
  if landing:alignment(c)
  else:scanner(c)
 var tint:=IRIS if jumping else GREEN if landing else BLUE
 if jumping:
  corridor(c)
  return
 if landing:
  for i in 4:
   var corner:=Vector2.from_angle(i*PI/2+PI/4)
   var p:=target+corner*Vector2(102,50)
   path(c,[p-Vector2(signf(corner.x)*19,0),p,p-Vector2(0,signf(corner.y)*12)],tint,2,true)
  orbit(c,target,Vector2(39,16),GREEN)
  label(c,target.x,target.y+5,"01",16,ICE,true,4)
 else:
  for i in 4:
   var rot:=i*PI/2
   path(c,[target+Vector2(-10,-18).rotated(rot),target+Vector2(0,-28).rotated(rot),target+Vector2(10,-18).rotated(rot)],tint,2.5,true)
  c.draw_circle(target,3,ICE)
 if assisted:return
 var p:=Vector2(640,336)
 for i in [-1,1]:
  path(c,[p+Vector2(i*39,0),p+Vector2(i*15,0),p+Vector2(i*8,6)],ICE,1.7,true)
 c.draw_circle(p,2,ICE)
 label(c,target.x,target.y+54,("%d m"%roundi(offset.length())),17,tint,true,4)

func cue(c:Control) -> void:
 # Route chevrons converge on the real pad. Keep the only command below the sightline.
 var p:=Vector2(640,461)
 var delta:=target-p
 var angle:=delta.angle()+PI/2
 for i in range(0 if jumping else 3):
  var v:=p+delta*(.11+.15*i)
  var half:=13-i*2.0
  path(c,[v+Vector2(-half,6).rotated(angle),v+Vector2(0,-2).rotated(angle),v+Vector2(half,6).rotated(angle)],GREEN if landing else BLUE,3,true)
 var tint:=IRIS if jumping else GREEN if landing else BLUE
 # A shallow director above the console replaces the full scope.
 var o:=Vector2(640,558)
 orbit(c,Vector2(640,542),Vector2(106,44),Color(tint,.22),1.5)
 ring(c,o,87,Color(tint,.15),10,208,332)
 ring(c,o,87,tint,2,208,332)
 for i in range(-6,7):
  var radial:=Vector2.UP.rotated(deg_to_rad(i*10))
  path(c,[o+radial*87,o+radial*(77 if i%3==0 else 82)],tint)
 var caret:=o+Vector2.UP.rotated(steering)*89
 c.draw_colored_polygon([caret+Vector2(-7,-6),caret+Vector2(7,-6),caret+Vector2(0,5)],ICE)
 var title:="Jump" if jumping else "Auto-land" if landing else "Autopilot"
 var box:=StyleBoxFlat.new()
 box.bg_color=Color(DEEP,.90)
 box.set_corner_radius_all(23)
 box.set_border_width_all(1)
 box.border_color=Color(tint,.75)
 box.shadow_color=Color(tint,.16)
 box.shadow_size=8
 c.draw_style_box(box,Rect2(550,505,180,46))
 c.draw_circle(Vector2(576,528),16,tint,true,-1,true)
 label(c,576,535,"A",20,DEEP,true)
 label(c,656,535,title,21,ICE,true)

func corridor(c:Control) -> void:
 for i in 4:
  var angle:=i*90
  ring(c,target,76,Color(DEEP,.78),4,angle+9,angle+81)
  ring(c,target,76,Color(IRIS,.20),8,angle+9,angle+81)
  ring(c,target,76,IRIS,2,angle+9,angle+81)
  ring(c,target,83,Color(BLUE,.58),1.5,angle+29,angle+61)
  path(c,[target+Vector2(-7,-43).rotated(i*PI/2),target+Vector2(0,-35).rotated(i*PI/2),target+Vector2(7,-43).rotated(i*PI/2)],GREEN,2,true)
 path(c,[target+Vector2.UP*17,target+Vector2.RIGHT*17,target+Vector2.DOWN*17,target+Vector2.LEFT*17,target+Vector2.UP*17],ICE,2,true)
 label(c,640,229,place,23,ICE,true,4)
 label(c,640,443,"Ready" if assisted else "ALIGNED",17,GREEN,true,4)
 if assisted:return
 var key:=StyleBoxFlat.new()
 key.bg_color=Color(DEEP,.83)
 key.set_corner_radius_all(8)
 key.set_border_width_all(1)
 key.border_color=IRIS
 c.draw_style_box(key,Rect2(942,321,43,28))
 label(c,964,341,"L1",16,ICE,true)
 label(c,997,341,"+",18,IRIS,true,4)
 c.draw_style_box(key,Rect2(1009,321,76,28))
 label(c,1047,341,"Select",16,ICE,true)
 label(c,1097,342,"Jump",18,ICE,false,4)

func scales(c:Control) -> void:
 # Heading ribbon and a sparse pitch ladder. Reserve the central cone for the pad.
 label(c,640,113,"%03d°"%heading,22,ICE,true,4)
 path(c,[Vector2(632,122),Vector2(640,130),Vector2(648,122)],BLUE,2,true)
 for i in range(-20,21):
  var x:=640+i*9
  var bearing:=posmod(heading+i,360)
  var major:=bearing%10==0
  path(c,[Vector2(x,140),Vector2(x,140+(13 if major else 7 if bearing%5==0 else 3))],ICE if major else BLUE,1.5)
  if major:label(c,x,172,"%03d"%bearing,14,ICE,true,3)
 for i in range(-10,11,5):
  var y:=336+i*9
  for side in [-1,1]:
   var edge:int=640+side*228
   var l:=43 if i%10==0 else 19
   path(c,[Vector2(edge,y),Vector2(edge-side*l,y)],Color(BLUE,.85),1.5,true)
   if i%10==0:label(c,edge+side*26,y+5,"0" if pitch==i else "%+d"%(pitch-i),15,ICE,true,3)
 if landing:
  label(c,375,461,"V/S   %+.1f m/s"%home.flight.velocity.y,17,ICE,true,4)
  label(c,906,461,"OFFSET   %d m"%roundi(Vector2(offset.x,offset.z).length()),17,ICE,true,4)
 elif not jumping:
  label(c,640,449,"LOCAL    /    FA ON",16,GREEN,true,4)

func scanner(c:Control) -> void:
 var f=home.flight
 var a=f.avionics
 var o:=Vector2(640,536)
 for i in 48:
  var axis:=Vector2.from_angle(i*TAU/48)*Vector2(110,68)
  path(c,[o+axis,o+axis*(.88 if i%6==0 else .95)],Color(BLUE,.72),1.4)
 for id in a.contacts():
  var ray:Vector3=f.attitude.inverse()*(a.position_of(id)-f.location)
  if ray.length()>f.traffic.RANGE:continue
  var point:=Vector2(ray.x,ray.z).normalized()*Vector2(104,61)*clampf(log(1.0+ray.length()/80)/4,0,1)
  var p:=o+point
  var top:=p-Vector2(0,clampf(ray.y*.18,-32,32))
  var tracked:bool=not jumping and id==a.target
  var ink:=GREEN if tracked else BLUE
  path(c,[p,top],ink,1.5)
  c.draw_circle(p,2,ink)
  if tracked:
   path(c,[top+Vector2.UP*8,top+Vector2.RIGHT*8,top+Vector2.DOWN*8,top+Vector2.LEFT*8,top+Vector2.UP*8],ink,2,true)
  else:
   c.draw_rect(Rect2(top-Vector2(4,3),Vector2(8,6)),ink)
 label(c,640,605,"%.1f km"%(f.traffic.RANGE/1000.0),14,ICE,true,3)

func alignment(c:Control) -> void:
 # Top-down vector from pad to hull, in pilot coordinates.
 var o:=Vector2(640,543)
 var bearing:Vector3=home.flight.attitude.inverse()*Vector3(offset.x,0,offset.z)
 var here:=o+Vector2(bearing.x,bearing.z)*1.45
 for x in [-1,1]:
  path(c,[o+Vector2(26*x,62),o+Vector2(10*x,-46)],Color(BLUE,.65),1.5)
 orbit(c,o,Vector2(49,29),GREEN,2.5)
 path(c,[o+Vector2(-14,0),o+Vector2(14,0)],GREEN)
 path(c,[o+Vector2(0,8),o+Vector2(0,-8)],GREEN)
 c.draw_colored_polygon([here+Vector2(0,-13),here+Vector2(-11,8),here+Vector2(0,3),here+Vector2(11,8)],ICE)
 label(c,640,491,"PAD 01",16,GREEN,true,4)

func compare(shots:Array[Image],scene:String) -> bool:
 var size:=shots[0].get_size()
 var page:=SubViewport.new()
 page.size=Vector2i(size.x*2+6,size.y+78)
 page.disable_3d=true
 root.add_child(page)
 var c:=Control.new()
 page.add_child(c)
 var textures:=[ImageTexture.create_from_image(shots[0]),ImageTexture.create_from_image(shots[1])]
 c.draw.connect(func():
  c.draw_rect(Rect2(Vector2.ZERO,page.size),DEEP)
  for i in 2:
   var x:=i*(size.x+6)
   var tint:=GREEN if i==0 else BLUE
   var title:="Assisted" if i==0 else "Simulation"
   c.draw_rect(Rect2(x,0,size.x,4),tint)
   label(c,x+32,53,title,35,tint)
   if i==0:label(c,x+224,51,"/   DEFAULT",22,DIM)
   label(c,x+size.x-200,51,place+("   /   01" if landing else ""),25,ICE,true)
   c.draw_texture(textures[i],Vector2(x,78)))
 page.render_target_update_mode=SubViewport.UPDATE_ONCE
 await process_frame
 await RenderingServer.frame_post_draw
 var ok:=save(page.get_texture().get_image(),scene)
 page.queue_free()
 return ok
