# SPDX-License-Identifier: GPL-3.0-or-later
# Capture the live flight instruments. Use the prepared Ship Home project with SHIP_HELM_SHOTS set.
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
 var helm=home.instruments
 home.prompts.gamepad=true
 home.prompts.family="nintendo"
 home.walker.pilot_camera.make_current()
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
   f.guidance.simple=simple
   f.avionics.reset_allocation()
   f.avionics.balance_power()
   f.avionics.reply_time=0
   helm.tick(.12,true)
   if not helm.faces.guiding:
    push_error("Forward instruments not engaged")
    failed=true
   for j in 3:await process_frame
   await RenderingServer.frame_post_draw
   var shot:=root.get_texture().get_image()
   shots.append(shot)
   if not save(shot,mode+"-"+scene):failed=true
  if not await compare(shots,scene):failed=true
 # Confirm the live chip, including its viewport conversion, receives touch before the scope.
 f.guidance.simple=true
 helm.tick(.12,true)
 for j in 3:await process_frame
 await RenderingServer.frame_post_draw
 var touch:=InputEventScreenTouch.new()
 touch.pressed=true
 touch.position=helm.faces.centre+helm.faces.button.get_center()*helm.faces.units
 home.process_mode=Node.PROCESS_MODE_INHERIT
 root.push_input(touch,true)
 touch.pressed=false
 root.push_input(touch,true)
 if helm.page=="Landing":
  for j in 16:await physics_frame
  await RenderingServer.frame_post_draw
  if not save(root.get_texture().get_image(),"landing-options"):failed=true
  if helm.buttons.size()==3:
   var uv:Vector2=helm.buttons[2].get_center()/Vector2(helm.PIXELS)
   var at:=Vector3((uv.x-.5)*helm.PANEL_SIZE.x,(.5-uv.y)*helm.PANEL_SIZE.y,0)
   touch.position=home.walker.pilot_camera.unproject_position(helm.surfaces[0].to_global(at))
   touch.pressed=true;root.push_input(touch,true)
   touch.pressed=false;root.push_input(touch,true)
 if f.mode!=f.Mode.LANDING or helm.page!="" or f.landing.method!="auto":
  push_error("Tap on Auto-land did not engage landing")
  failed=true
 else:print("HELM touch auto-land PASS")
 home._pause(true)
 home.menu.build("settings")
 for j in 5:await process_frame
 await RenderingServer.frame_post_draw
 if not save(root.get_texture().get_image(),"settings"):failed=true
 home._pause(false)
 home.queue_free()
 await process_frame
 quit(1 if failed else 0)

func save(shot:Image,name:String) -> bool:
 var ok:=shot.save_png(dest.path_join(name+".png"))==OK
 if ok:print("HELM ",name," ",shot.get_size())
 else:push_error("Could not save "+name)
 return ok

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
