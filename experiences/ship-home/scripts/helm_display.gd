# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Traits = preload("res://scripts/pilot_traits/effects.gd")
## One set of selectable panel rows serves touch, keyboard and the pilot's pad.
const Symbols:=preload("res://scripts/bridge_symbols.gd")
const Orders=preload("helm_orders.gd")
var radio_text:=preload("ship_call_layout.gd").new()
signal fighter_requested
signal business_requested
signal operate
signal setting_requested(key:String)
signal page_changed
const NAV_BLUE=Color("94d6ff")
const WEP_INK=Color("c1b6ff")
const MINT=Color("94e5d5")
const RED=Color("ff927a")
const WHITE=Color("f2f0df")
const MUTED=Color("afc4c4")
const KEY_SIZE:=Vector2(0.454,0.201)
const TRAVEL:=0.76
const STOWED_Y:=-0.222
var f
# Flight keeps the original environment. Only the cockpit fittings move.
var helm_art:ShipInterior
var a
var pilot
var coach
var page:=""
var cursor:=0
var approach_contact:=-1
var y_down:=false
var chord:=false
var buttons:Array[Rect2]=[]
var shown_drive_rows:Array=[]
# The two retractable panels act on touch-down. A second finger must
# not toggle a module again while the first is still on the glass.
class PanelTap:
 var held:=Vector2i(-1,-1)

 func begin(e:InputEvent)->bool:
  if e is InputEventScreenTouch:
   if not e.pressed or e.canceled or held.y>=0:return false
   held=Vector2i(e.device,e.index)
  return true

 func end(e:InputEventScreenTouch)->bool:
  if held!=Vector2i(e.device,e.index):return false
  clear()
  return true

 func clear()->void:
  held=Vector2i(-1,-1)

var panel_tap:=PanelTap.new()
var first_button:=0
const PANEL_SIZE:=Vector2(0.60,0.36)
const PIXELS:=Vector2i(600,360)
var surfaces:Array[MeshInstance3D]=[]
var rims:Array[MeshInstance3D]=[]
var viewports:Array[SubViewport]=[]
var canvases:Array[Control]=[]
var saved_look:=Vector2.ZERO
var return_offset:=Vector2.ZERO
var extensions: Array[float]=[0.0,0.0]
var stowing_landing:=false
var faces:=preload("res://scripts/helm_faces.gd").new()
var pursuit:=preload("pursuit_glass.gd").new()
var dial_glass:=MeshInstance3D.new()
var effect_gain:=1.0
var pilot_dim:=0.0
var full_guide:=false
var chart:=preload("res://scripts/sector_chart.gd").new()
var canopy:=preload("res://scripts/canopy_display.gd").new()
var radar_mesh:=ImmediateMesh.new()
var ordnance:=preload("res://scripts/ordnance_effects.gd").new()
var scanner:=MeshInstance3D.new()
var prompts
var radio:=preload("res://scripts/ship_radio.gd").new()
var receiver:=preload("res://scripts/broadcast/receiver.gd").new()
var service_from_log:=false
var traffic_id:=""
var legend:=Label.new()
var legend_state:Array=[]
var nearest_pilot:=""
var scope_label:=Label3D.new()
var sweep:=0.0


func bind(flight,walker) -> void:
 f=flight;a=f.avionics;pilot=walker
 helm_art=f.art
 add_child(legend);legend.mouse_filter=Control.MOUSE_FILTER_IGNORE
 legend.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
 legend.offset_top=-51;legend.offset_bottom=-8;legend.offset_left=6;legend.offset_right=-6
 legend.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 legend.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
 legend.add_theme_stylebox_override("normal",preload("res://scripts/ship_prompts.gd").skin(Color("102229dd"),4,4,1))
 legend.add_theme_color_override("font_color",Color("accac4"))
 legend.add_theme_constant_override("line_spacing",0)
 legend.hide()
 mouse_filter=MOUSE_FILTER_IGNORE;set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 var ink:=StandardMaterial3D.new();ink.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;ink.vertex_color_use_as_albedo=true;ink.cull_mode=BaseMaterial3D.CULL_DISABLED;ink.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 scanner.material_override=ink;helm_art.radar.add_child(scanner)
 scanner.mesh=radar_mesh
 helm_art.radar.add_child(scope_label)
 scope_label.position=Vector3(0,0.065,0.143)
 scope_label.billboard=BaseMaterial3D.BILLBOARD_ENABLED
 scope_label.font_size=52;scope_label.pixel_size=0.00024
 scope_label.outline_size=5;scope_label.modulate=Color("9eefff")
 scope_label.hide()
 var lens:=QuadMesh.new();lens.size=Vector2.ONE*0.51;dial_glass.mesh=lens
 var phosphor:=ShaderMaterial.new();phosphor.shader=preload("res://shaders/scope_phosphor.gdshader");dial_glass.material_override=phosphor
 helm_art.radar.add_child(dial_glass);dial_glass.rotation.x=-PI/2;dial_glass.position.y=0.046
 dial_glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 for side in [-1,1]:
  var track:=Node3D.new();helm_art.helm_root.add_child(track)
  track.position=Vector3(side*.74,0.60,-0.665)
  track.rotation=Vector3(-0.22,side*-.59,0)
  # The screen slides between two fixed lips; only the active leaf is rendered.
  f.art.box(track,Vector3(0,-0.265,0.050),Vector3(0.701,0.53,0.033),f.art.TRIM)
  f.art.box(track,Vector3(0,-0.265,-0.098),Vector3(0.701,0.53,0.036),f.art.NIGHT)
  for end in [-1,1]:
   f.art.box(track,Vector3(end*0.347,-0.265,-0.024),Vector3(0.018,0.53,0.163),f.art.TRIM)
  f.art.box(track,Vector3(0,-0.011,0.052),Vector3(0.693,0.013,0.035),f.art.BRASS)
  f.art.wayfarer.mount(track,"_cassette")
  var mount:=Node3D.new();track.add_child(mount)
  mount.position.y=STOWED_Y;mount.hide()
  # The glass sits flush in a radiused wood cabinet with a woven speaker below.
  f.art.veneer_case(mount,Vector3(0,-0.021,-0.003),Vector2(0.666,0.463),0.068,0.041)
  f.art.bezel(mount,Vector3(0,0,-0.001),Vector2(0.621,0.382),0.023,0.006,f.art.BRASS)
  f.art.faceplate(mount,Vector3(0,-0.218,-0.001),Vector2(0.551,0.039),0.017,f.art.WEAVE)
  f.art.bezel(mount,Vector3(0,-0.218,0),Vector2(0.558,0.045),0.019,0.003,f.art.BRASS)
  f.art.box(mount,Vector3(0,-0.411,-0.058),Vector3(0.14,0.47,0.045),Color("34434a"))
  f.art.register_helm_body(track)
  var screen:=SubViewport.new();screen.size=PIXELS;screen.disable_3d=true
  screen.render_target_update_mode=SubViewport.UPDATE_DISABLED;screen.handle_input_locally=false;add_child(screen)
  var canvas:=Control.new();canvas.size=PIXELS;screen.add_child(canvas)
  var index:=surfaces.size();canvas.draw.connect(paint.bind(canvas,index))
  var glass:=MeshInstance3D.new();var quad:=QuadMesh.new();quad.size=PANEL_SIZE;glass.mesh=quad
  var face:=ShaderMaterial.new();face.shader=preload("res://shaders/instrument_glass.gdshader")
  face.set_shader_parameter("display",screen.get_texture())
  glass.material_override=face;glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mount.add_child(glass)
  var rim:=MeshInstance3D.new();var lens_rim:=QuadMesh.new();lens_rim.size=Vector2(0.694,0.454);rim.mesh=lens_rim
  var light:=ShaderMaterial.new();light.shader=preload("res://shaders/instrument_rim.gdshader")
  light.set_shader_parameter("tint",NAV_BLUE if side<0 else MINT);rim.material_override=light
  rim.position.z=0.001;rim.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;mount.add_child(rim)
  surfaces.append(glass);rims.append(rim);viewports.append(screen);canvases.append(canvas)
 add_child(faces)
 faces.bind(self)
 f.landing.radio=preload("port_radio.gd").new()
 f.landing.radio.bind(self)
 add_child(pursuit);pursuit.setup(self)
 helm_art.helm_root.add_child(canopy)
 canopy.configure(f,pilot)
 f.add_child(ordnance)
 a.impact_received.connect(ordnance.on_impact)
 add_child(chart);chart.setup(self)
 a.contact_options.connect(func():open("Contact"))
 a.show_fragment.connect(show_fragment)
 hide()

func show_fragment()->void:
 if not a.world.lumi or a.raid.pulling:return
 open("Chart")
 chart.inspect(a.Regions.Optical.FRAGMENT)

func _pilot_button(index:int) -> String:
 return prompts.button_name(prompts.bindings.physical(3,index) if prompts.bindings else index)

func update_legend(modifier:bool) -> void:
 legend.visible=page=="" and (full_guide or (modifier if prompts.gamepad else y_down))
 if not legend.visible:return
 var dock:String=f.guidance.action(f)
 var keys=prompts.bindings
 var state:=[keys.revision if keys else 0,prompts.gamepad,prompts.family,modifier,y_down,dock,f.guidance.simple,a.deployed,roundi(size.x)]
 if state==legend_state:return
 legend_state=state
 var lines:=PackedStringArray()
 var dock_key:String=_pilot_button(JOY_BUTTON_B) if prompts.gamepad else (keys.caption(1,15) if keys else "Enter")
 var approach:String=dock_key+" "+dock+"    " if dock!="" else ""
 if prompts.gamepad:
  var layer:String=_pilot_button(JOY_BUTTON_LEFT_SHOULDER)
  var back_key:String=_pilot_button(JOY_BUTTON_A)
  var weapon:String=_pilot_button(JOY_BUTTON_Y)
  var target_key:String=_pilot_button(JOY_BUTTON_X)
  var select:String=_pilot_button(JOY_BUTTON_BACK)
  var thrust:String=prompts.glyph("field_aim")
  var basic:bool=f.guidance.simple
  if modifier:
   lines.append(layer+" held     RS ↔ "+("Roll" if basic else "Yaw")+"    "+thrust+" Reverse    "+weapon+" Cycle weapon    "+target_key+" Lock    "+dock_key+" Intercept    "+select+" Jump")
  else:
   lines.append("LS Strafe / lift    RS "+("Yaw" if basic else "Roll")+" / pitch    "+thrust+" Thrust    "+_pilot_button(JOY_BUTTON_RIGHT_SHOULDER)+" Brake    "+_pilot_button(JOY_BUTTON_LEFT_STICK)+" Boost    "+prompts.glyph("field_use")+" Fire    "+_pilot_button(JOY_BUTTON_RIGHT_STICK)+" Scope")
   lines.append(approach+back_key+" Steady / hold to stand    "+weapon+(" Stow" if a.deployed else " Deploy")+"    "+target_key+" Target / hold wheel    "+select+" Cruise    D-pad Panels    Hold "+layer+" for combos")
 elif keys:
  var k:=PackedStringArray()
  for index in keys.MAP[1].size():k.append(keys.caption(1,index))
  if y_down:lines.append(k[20]+" held    ← Contacts    → Systems    ↑ Atlas    ↓ Power    "+k[22]+" Mount    "+k[29]+" Intercept")
  else:
   lines.append("Mouse Steer    %s Look    %s Thrust    %s Brake    %s Boost    %s/%s Roll    %s/%s Lift    %s/%s Strafe"%[k[19],k[12],k[13],k[14],k[4],k[5],k[8],k[9],k[6],k[7]])
   lines.append(approach+"Esc Stand    %s Target / panels    %s Atlas    %s Cruise    %s Jump    %s Deploy    %s Fire"%[k[20],k[26],k[16],k[17],k[23],k[18]])
 elif y_down:
  lines.append("Y held     ← Contacts    → Systems    ↑ Atlas    ↓ Power    G Mount    F Intercept")
 else:
  lines.append("W/S Pitch    A/D Yaw    Q/E Roll    Z/X Strafe    R/C Lift    [ / ] Throttle    Tab Brake    Mouse Look")
  lines.append(approach+"Esc Stand    Y Target / hold for panels    V Scope    M Cruise    Shift+M Jump"+("    F Fire" if a.deployed else ""))
 if f.mode==f.Mode.BERTH and f.Regions.BERTH_CONTACT[f.berth] in f.Regions.PORT_CONTACT and not modifier and not y_down:
  lines.clear()
  var services:String=_pilot_button(JOY_BUTTON_BACK) if prompts.gamepad else (keys.caption(1,16) if keys else "M")
  var stand:String="Hold "+_pilot_button(JOY_BUTTON_A) if prompts.gamepad else "Esc"
  lines.append(approach+services+" Local services    "+stand+" Stand")
 legend.text="\n".join(lines)
 var font:=legend.get_theme_font("font")
 var font_size:=16
 for line in lines:
  var width:=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
  font_size=mini(font_size,floori(16*maxf(1,size.x-26)/maxf(1,width)))
 legend.add_theme_font_size_override("font_size",clampi(font_size,9,16))

func side_of(section:String) -> int:
 return 1 if section in ["Ship","Power","Modules","Fire control","Drive"] else 0

func refresh() -> void:
 if page in ["","Scope","Chart","Local"]:return
 var i:=side_of(page)
 canvases[i].queue_redraw()
 viewports[i].render_target_update_mode=SubViewport.UPDATE_ONCE

func open(section:String) -> void:
 if f.expedition.away() and section not in ["","Chart","Power"]:section="Chart"
 if section!="" and a.raid.pulling:return
 if page=="" and section!="":
  saved_look=Vector2(pilot.yaw,pilot.pitch)-return_offset
  return_offset=Vector2.ZERO
 if page!="" and section=="":
  return_offset=Vector2(pilot.yaw,pilot.pitch)-saved_look
  stowing_landing=page=="Landing"
 var had_atlas:=page in ["Chart","Local"]
 page=section;cursor=0;buttons.clear();shown_drive_rows.clear()
 if page=="Landing":cursor=1 if f.assisted else 0
 if page=="Contacts":
  # Pin the pad under us on opening, not while the pilot scrolls.
  approach_contact=f.pad_below()
 page_changed.emit()
 if page in ["Chart","Local"]:chart.show_page(not had_atlas)
 elif had_atlas:chart.stow()
 if section!="" and not quick_focus():canopy.update_projection(0,false)
 if pilot.seated:
  pilot.walking=page==""
  Input.mouse_mode=Input.MOUSE_MODE_VISIBLE if page!="" else Input.MOUSE_MODE_CAPTURED
 refresh()

func clear() -> void:
 panel_tap.clear()
 open("");y_down=false;chord=false;hide();scanner.hide();canopy.update_projection(0,false)

func line3(mesh:ImmediateMesh,one:Vector3,two:Vector3,ink:Color) -> void:
 var width:=(two-one).cross(Vector3(0,0.55,1)).normalized()*0.0016
 for dir in [-1,1]:
  var edge:Vector3=width*dir
  var verts:=[one+edge,two+edge,two+edge*4.5,one+edge,two+edge*4.5,one+edge*4.5]
  for i in 6:
   mesh.surface_set_color(Color(ink,0.0 if i in [2,4,5] else 0.34))
   mesh.surface_add_vertex(verts[i])
 for point in [one-width,two-width,two+width,one-width,two+width,one+width]:
  mesh.surface_set_color(ink);mesh.surface_add_vertex(point)

func glyph(mesh:ImmediateMesh,point:Vector3,shape:Array,color:Color) -> void:
 for i in shape.size():
  var start:Vector2=shape[i];var end:Vector2=shape[(i+1)%shape.size()]
  line3(mesh,point+Vector3(start.x,0,start.y)*0.014,point+Vector3(end.x,0,end.y)*0.014,color)

func traffic_linked(id:String) -> bool:
 if id in f.traffic.LOCAL_RUNS:return f.traffic.tracks.has(id)
 return radio.linked(id)

func scan() -> void:
 var mesh:=radar_mesh;mesh.clear_surfaces();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 line3(mesh,Vector3(-0.007,0.062,0),Vector3(0.007,0.062,0),MINT)
 var local_mark:bool=f.autopilot.mark_sector==a.sector and a.route<0
 if local_mark:
  scope_marker(f.location+a.course_vector(),Vector3.ZERO,"waypoint",NAV_BLUE,false,true)
 for id in a.contacts():
  var kind:String=a.CATALOG[id].kind
  var focused:bool=id==a.target and (not local_mark or a.deployed or page=="Contact")
  var ink:=RED if kind=="hostile" else (NAV_BLUE if focused else MINT)
  var heading:=Vector3.ZERO
  if a.Regions.moving(a.CATALOG[id]):
   heading=a.position_of(id,a.orbit_time+1)-a.position_of(id)
  scope_marker(a.position_of(id),heading,kind,ink,focused)
 nearest_pilot=""
 var nearest:=INF
 if a.enabled[2]:
  for id:String in f.traffic.tracks:
   var priority:int=f.traffic.priority(id)
   var selected:bool=id==traffic_id
   if priority>=2 and not selected and not f.traffic.models.has(id):continue
   var track:Dictionary=f.traffic.tracks[id]
   var pos:Vector3=f.traffic.contact_position(id)
   var heading:Vector3=track.end-track.from
   var is_pilot:bool=track.kind=="captain"
   var distance:float=pos.distance_to(f.location)
   var ink:=Color("64dbff") if is_pilot else (NAV_BLUE if priority==0 else (Color("ffad95") if priority==1 else MINT))
   if scope_marker(pos,heading,track.kind,ink,selected,priority<2) and is_pilot and distance<nearest:
    nearest=distance
    nearest_pilot="%s · %d m"%[track.name,roundi(distance)]
 scope_label.text=nearest_pilot
 if a.enabled[2] and f.traffic.tracks.has(traffic_id):
  var range_m:float=f.traffic.contact_position(traffic_id).distance_to(f.location)
  scope_label.text="%s · %s"%[f.traffic.tracks[traffic_id].name,a.Regions.range_text(range_m)]
 scope_label.visible=page=="Scope" and not scope_label.text.is_empty()
 mesh.surface_end()

func scope_marker(position_world:Vector3,heading:Vector3,kind:String,ink:Color,selected:bool,long_range:bool=false) -> bool:
 var ray:Vector3=f.attitude.inverse()*(position_world-f.location)
 var distance:=ray.length()
 if distance<1 or (distance>f.traffic.RANGE and not long_range and not (selected and kind=="ship")):return false
 var planar:=Vector2(ray.x,ray.z).normalized()*clampf(log(1.0+distance/30.0)/4.0,0.08,1.0)*0.205
 var base:=Vector3(planar.x,0.056,planar.y)
 var top:=base+Vector3.UP*clampf(ray.y/maxf(12,distance)*0.12,-0.046,0.084)
 var mesh:=radar_mesh
 line3(mesh,base,top,ink)
 match kind:
  "belt":glyph(mesh,top,[Vector2(-1,0),Vector2(-.45,-1),Vector2(.74,-.66),Vector2(.9,.5),Vector2(-.53,.81)],ink)
  "wreck":glyph(mesh,top,[Vector2(-1,-.8),Vector2(1,-.8),Vector2(.46,.8),Vector2(-.46,.8)],ink)
  "waypoint":glyph(mesh,top,[Vector2.UP,Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT],ink)
  "ship","responder","stranger":glyph(mesh,top,[Vector2(-1,-0.55),Vector2(1,-0.55),Vector2(1,0.55),Vector2(-1,0.55)],ink)
  "captain":glyph(mesh,top,[Vector2(0,-1.15),Vector2(1,0.9),Vector2(0,0.45),Vector2(-1,0.9)],ink)
  "fauna":glyph(mesh,top,[Vector2(-1,-0.6),Vector2(0,0.2),Vector2(1,-0.6),Vector2(0,1)],Color("bca2eb"))
  "hostile":glyph(mesh,top,[Vector2(0,-1),Vector2(1,0.7),Vector2(-1,0.7)],ink)
  "relic":
   glyph(mesh,top,[Vector2(-.85,-.5),Vector2(0,-1.15),Vector2(.85,-.5),Vector2(.85,.5),Vector2(0,1.15),Vector2(-.85,.5)],ink)
   glyph(mesh,top,[Vector2.UP*.42,Vector2.RIGHT*.42,Vector2.DOWN*.42,Vector2.LEFT*.42],WHITE)
  "station":glyph(mesh,top,[Vector2(-1,0),Vector2(0,-1),Vector2(1,0),Vector2(0,1)],ink)
  "island":glyph(mesh,top,[Vector2(-1,0.6),Vector2(-0.4,-0.7),Vector2(0.4,-0.3),Vector2(1,0.6)],ink)
  _:glyph(mesh,top,[Vector2(-0.32,0),Vector2(0,-0.32),Vector2(0.32,0),Vector2(0,0.32)],ink)
 if not heading.is_zero_approx():
  line3(mesh,top,top+f.attitude.inverse()*heading.normalized()*0.037,ink)
 if selected:glyph(mesh,top,[Vector2(-1.6,-1.6),Vector2(1.6,-1.6),Vector2(1.6,1.6),Vector2(-1.6,1.6)],WHITE)
 return true

func quick_focus() -> bool:
 return page in ["Contacts","Contact","Ship","Power","Modules","Fire control","Drive","Landing"]

func _lighting(next_dim:float) -> void:
 if next_dim!=pilot_dim:
  pilot_dim=next_dim
  helm_art.shade_helm(smoothstep(0.0,1.0,pilot_dim))
 var cockpit_key:=lerpf(ShipInterior.HELM_KEY,.17,pilot_dim)+ordnance.impact_life*effect_gain*1.2*pilot_dim
 var foot_fill:=lerpf(.68,.11,pilot_dim)
 if not is_equal_approx(helm_art.helm_light.light_energy,cockpit_key):helm_art.helm_light.light_energy=cockpit_key
 if not is_equal_approx(helm_art.foot_light.light_energy,foot_fill):helm_art.foot_light.light_energy=foot_fill

func _dark_faces() -> void:
 if faces.lenses[0].visible:
  for lens in faces.lenses:lens.hide()
  faces.standby=0.
 if faces.guiding:
  faces.guiding=false
  faces.queue_redraw()
 faces.button=Rect2()

# On foot, between two cabins. Retire any remaining travel and dimming
# without emitting a page change, ticking flight or touching either radio.
func park_helm() -> void:
 hide();scanner.hide();dial_glass.hide();scope_label.hide();pursuit.hide()
 _dark_faces()
 canopy.projected=false;canopy.peripheral=false
 canopy.update_projection(0.,false)
 _lighting(0.)
 y_down=false;chord=false;stowing_landing=false;return_offset=Vector2.ZERO
 for i in surfaces.size():
  extensions[i]=0.
  var mount:=surfaces[i].get_parent() as Node3D
  mount.position.y=STOWED_Y
  mount.hide()

func tick(dt:float,active:bool) -> void:
 var mounted:=helm_art.helm_root.is_inside_tree()
 active=active and mounted
 _lighting(move_toward(pilot_dim,1.0 if pilot.seated and not pilot.helm_transfer.active else 0.0,dt*1.35))
 var wake:=active and not visible
 visible=active
 # The aisle snapshot in helm_faces reads the Wayfarer rail in world space.
 # Only run that path on a mounted Wayfarer. C6 has no aisle preview.
 if active or (mounted and helm_art==f.art):
  faces.set_active(active,page=="" and not a.raid.pulling,dt)
 else:_dark_faces()
 var scope:bool=active and not f.expedition.away() and (not faces.guiding or (not f.guidance.simple and not faces.landing))
 scanner.visible=scope
 dial_glass.visible=scope
 if not active:scope_label.hide()
 var selected:=-1 if not active or page in ["","Scope","Chart","Local"] else side_of(page)
 # Fully lower the previous drawer before exposing its opposite.
 var retract_first:=selected>=0 and extensions[1-selected]>0.0
 for i in surfaces.size():
  var mount:=surfaces[i].get_parent() as Node3D
  var goal:=1.0 if i==selected and not retract_first else 0.0
  var extension:=move_toward(extensions[i],goal,dt*5.5) if active else 0.0
  if extensions[i]!=extension:
   extensions[i]=extension
   mount.position.y=STOWED_Y+TRAVEL*smoothstep(0.0,1.0,extension)
  mount.visible=extensions[i]>0.0
 var glass_live:bool=active and not f.expedition.away() and (page=="" or quick_focus())
 if stowing_landing and (extensions[0]==0. or not active):stowing_landing=false
 canopy.peripheral=quick_focus() or stowing_landing
 canopy.projected=faces.guiding
 canopy.update_projection(dt,glass_live and not a.raid.pulling)
 pursuit.tick(dt,glass_live and page=="")
 ordnance.refresh(a,dt,effect_gain)
 receiver.tick(self,active)
 if not active:
  return_offset=Vector2.ZERO
  pilot.pilot_camera.fov=78
  return
 if page=="":
  var restore:=1.0-exp(-Traits.inverse(Traits.helm(f),"pilot","spin_time",14.0)*dt)
  var step:=return_offset*restore
  pilot.yaw-=step.x;pilot.pitch-=step.y;return_offset-=step
  pilot.pilot_camera.fov=lerpf(pilot.pilot_camera.fov,78.0,restore)
 if page in ["Local","Chart"]:
  chart.update_view(dt);return
 if page!="":
  var focus:Vector3=helm_art.radar.global_position
  if selected>=0:
   var track:Node3D=surfaces[selected].get_parent().get_parent()
   # Aim just inboard of the leaf so the canopy stays in peripheral view.
   var inward:=0.105 if selected==0 else -0.105
   focus=track.to_global(Vector3(inward,STOWED_Y+TRAVEL,0))
  var ray:Vector3=(focus-pilot.pilot_pivot.global_position).normalized()
  var blend:=1.0-exp(-15.0*dt)
  pilot.yaw=lerp_angle(pilot.yaw,atan2(-ray.x,-ray.z),blend)
  pilot.pitch=lerpf(pilot.pitch,asin(ray.y),blend)
  pilot.pilot_camera.fov=lerpf(pilot.pilot_camera.fov,23.0 if page=="Scope" else (46.5 if quick_focus() else 32.0),blend)
 sweep+=dt
 if sweep>=0.10 or wake:
  sweep=0
  if page in ["Transponder","Radio"] and (not a.enabled[2] or not traffic_linked(traffic_id)):
   open("Contacts")
  if scanner.visible:scan()
  faces.refresh()
  canopy.instruction="" if page=="Landing" or stowing_landing else flight_hint()
  refresh()

func shortcut(action:String) -> String:
 if prompts and prompts.touch and not prompts.gamepad:
  if action in ["jump","cruise","boost"]:return Orders.t("Left dial")+" ·"
  if action in ["systems","arms","land"]:return Orders.t("SYSTEMS")+" ·"
  if action=="chart":return Orders.t("CHART")+" ·"
  if action=="lock":return Orders.t("CONTACTS")+" ·"
 if prompts==null or not prompts.gamepad:
  if prompts and prompts.bindings:
   var index:int={"land":15,"jump":17,"cruise":16,"arms":23,"lock":28,"target":20,"group":22,"boost":14,"systems":25,"chart":26}.get(action,-1)
   if index>=0:return prompts.bindings.caption(1,index)
  return {"land":"Enter","jump":"Shift+M","cruise":"M","arms":"Ship → Arms","lock":"Contacts","group":"G","target":"Y","systems":"Y + →","chart":"Y + ↑"}.get(action,"")
 var select:String=_pilot_button(JOY_BUTTON_BACK)
 match action:
  "land":return _pilot_button(JOY_BUTTON_B)
  "jump":return _pilot_button(JOY_BUTTON_LEFT_SHOULDER)+" + "+select
  "cruise":return select
  "boost":return _pilot_button(JOY_BUTTON_LEFT_STICK)
  "systems":return _pilot_button(JOY_BUTTON_DPAD_RIGHT)
  "chart":return "▲"
  "group":return _pilot_button(JOY_BUTTON_LEFT_SHOULDER)+" + "+_pilot_button(JOY_BUTTON_Y)
  "target":return _pilot_button(JOY_BUTTON_X)
  "arms":return _pilot_button(JOY_BUTTON_Y)
  "lock":return _pilot_button(JOY_BUTTON_LEFT_SHOULDER)+" + "+_pilot_button(JOY_BUTTON_X)
 return ""

# Decide between the actual ribbon and passive glass text. An interruption
# never changes the lesson, the control map or the pilot's touch target.
func glass_first() -> bool:
 if f.remote_helm or a.incoming>0 or (a.retaliation>0 and a.retaliation<3.) or a.raid.pulling or a.flare_time>0 or a.hull<=0:return true
 if a.deployed and a.CATALOG[a.target].kind=="hostile":return true
 if a.charge>0 or a.transit>0:return true
 if f.mode!=f.Mode.FLYING or f.autopilot.active():return false
 if coach and coach.pilot_advice():return false
 # A routine task must yield to a contact, a drive interlock or short final.
 return f.guiding_to_pad() or f.guidance.contact_intent(f)!="" or a.blocker("jump" if a.route>=0 else "cruise")!=""

func ribbon_active() -> bool:
 return coach and coach.is_visible_in_tree() and not coach._covered() and not glass_first()

func flight_hint(assist_drive:=false,forward:=false) -> String:
 if a.incoming>0 or f.remote_helm:return next_action()
 if a.charge>0 or a.transit>0:
  return Orders.drive(self,true) if forward and a.charge>0 and not f.autopilot.active() else next_action()
 if f.mode==f.Mode.FLYING and ribbon_active():return ""
 if forward and f.autopilot.active():
  return shortcut("land")+"  "+Orders.t("Manual helm")
 # No continuous exit reminder on a clear, powered leg to a local pad.
 if a.cruise and f.mode==f.Mode.FLYING and not f.autopilot.active() and f.throttle>0 and a.route<0 \
  and a.enabled[0] and a.enabled[4] and a.recovery_blocker()=="" and a.raid.block()=="" \
  and not a.deployed and f.autopilot.mark_sector<0 and a.target==f.Regions.BERTH_CONTACT[f.destination] \
  and a.CATALOG[a.target].sector==a.sector and a.fuel>=f.autopilot.RESERVE and not f.guiding_to_pad():
  var to_pad:Vector3=(f.landing_point(f.destination)-f.location).slide(Vector3.UP)
  if to_pad.length()>f.Regions.CRUISE_BRAKE_AT and (-f.attitude.z).dot(to_pad.normalized())>=.95:return ""
 return Orders.drive(self,a.route>=0) if assist_drive else next_action()

func next_action() -> String:
 var operate:=shortcut("land")
 if a.incoming>0:
  var keys=prompts.bindings if prompts else null
  var keys_hint:String=(_pilot_button(JOY_BUTTON_LEFT_SHOULDER)+" + "+_pilot_button(JOY_BUTTON_B)) if prompts and prompts.gamepad else (keys.caption(1,20)+" + "+keys.caption(1,29) if keys else "Y + F")
  return Orders.t("Evade")+"   ·   "+(keys_hint+"  "+Orders.t("Intercept") if a.blocker("defend")=="" else Orders.t(a.blocker("defend")))
 if f.remote_helm:return operate+"  "+Orders.t("Take helm")
 if f.mode==f.Mode.BERTH:return Orders.departure(self)
 if f.mode==f.Mode.DEPARTING:return Orders.t("Launching")
 if f.mode==f.Mode.LANDING:return operate+"  "+f.landing.t("Cancel landing")
 if a.transit>0:return Orders.t(a.shift_phase())+" · "+a.SECTORS[a.route]
 if f.autopilot.active():return Orders.t("Auto")+" · "+f.autopilot.display_phase()+" · "+f.autopilot.display_title(a)+"    "+operate+"  "+Orders.t("Manual helm")
 if a.optical.time>=0.:return "Flashing navigation lights"
 if a.charge>0:return Orders.charging(a)+"    "+Orders.drive(self,true)
 if a.reply_time>0 and a.reply.begins_with("Arrived"):return Orders.feedback(a.reply)
 var contact:String=f.guidance.contact_intent(f)
 if contact!="":
  var block:String=f.guidance.reason(f,contact)
  return Orders.blocked(self,block) if block!="" else operate+"  "+(Orders.t(f.guidance.LABELS[contact]) if contact in ["pod","crew","inspect_case","cat","answer_caller","return"] else f.guidance.LABELS[contact])
 if f.guidance.simple:
  var intent:String=f.guidance.action(f)
  if intent in ["Auto-land","Touch down"]:intent="Landing options"
  if intent!="":return operate+"  "+Orders.t(intent)
 if a.route>=0:return Orders.drive(self,true)+" · "+a.SECTORS[a.route]
 if f.autopilot.mark_sector==a.sector:
  var cell:int=a.world.survey.guiding_cell(f)
  if cell>=0:return "Strip %d / %d · Normal thrust"%[1+floori(float(cell)/a.world.survey.SIDE),a.world.survey.SIDE]
  if a.course_vector().length()<2:return "Waypoint reached"
  return f.autopilot.display_title(a)+" · "+f.autopilot.distance(a.course_vector().length())
 if a.eva_stop(a.target):
  if a.range_to(a.target)<10.:return "Brake to a stop" if f.velocity.length()>1. else "Stand   ·   Stations → Spacewalk"
  return "EVA rendezvous   ·   "+a.Regions.range_text(a.range_to(a.target))
 if f.guiding_to_pad():
  var order:String=f.clearance()
  if order=="Request docking clearance":
   var radio:String=a.blocker("hail")
   if radio=="":return operate+"  "+f.landing.t("Request pad")
   order=radio
  if order=="" and f.landing.offer(f):return operate+"  "+f.landing.t("Landing options")
  if order=="Stow hardpoints":return shortcut("arms")+"  "+f.landing.t(order)
  if a.cruise:return shortcut("cruise")+"  "+f.landing.t("Disengage cruise")
  if order=="Approach the pad":return f.pad_step()
  return f.landing.t(order)
 if a.deployed and a.CATALOG[a.target].kind=="hostile":
  if a.lock_id!=a.target:
   var lock:String=a.blocker("lock")
   return Orders.blocked(self,lock) if lock!="" else shortcut("lock")+"  "+Orders.t("Lock target")
  return a.GROUP_NAMES[a.group]+" · "+("Tracking" if a.tracking() else "Align with target")
 return Orders.drive(self,false)

func service_details() -> Dictionary:
 var active:Dictionary=radio.feed.service
 if service_from_log:return active
 if radio.report.get("service") is Dictionary:return radio.report.service
 return active if active.get("ship")==traffic_id.trim_prefix("npc/") else {}

func radio_port(key:String) -> String:
 var site:int=f.traffic.port_id(key)
 return a.CATALOG[site].name if site>=0 else key.capitalize()

func flight_order() -> String:
 var intent:String=f.guidance.action(f)
 if intent!="":return intent
 if f.mode==f.Mode.BERTH:return f.launch_blocker()
 if f.mode==f.Mode.DEPARTING:return "Launching"
 return f.clearance()

func rendezvous_rows(j:Dictionary) -> Array:
 if not j.has("id"):return [["Accept rendezvous","DISPATCH","service_accept"]]
 if j.status!="active":return []
 var actions:Array=[]
 match j.phase:
  "supply":actions=[["Load fuel canisters","SUPPLIER","collect"],["Plot supplier","NAVIGATION","service_source"]]
  "meet":
   var transfer:String={"evacuate":"Take survivor aboard","transship":"Receive consignment","tanker":"Connect fuel line"}[j.kind]
   actions.append([transfer,"WITHIN 180 M","deliver" if j.kind=="tanker" else "collect"])
   if f.traffic.tracks.has("npc/"+str(j.ship)):actions.append(["Track vessel","LOCATOR","service_track"])
  "deliver":return [["Disembark survivor" if j.kind=="evacuate" else "Unload consignment","RECEIVING PORT","deliver"],["Plot destination","NAVIGATION","service_port"]]
  "return":return [["Return fuel canisters","SUPPLIER","return"],["Plot supplier","NAVIGATION","service_source"]]
 if j.kind=="tanker" and j.phase=="meet":actions.append(["Return fuel to supplier","PORT TRANSFER","return"])
 else:actions.append(["Cancel service","DISPATCH","service_cancel"])
 return actions

func rendezvous_line(j:Dictionary) -> String:
 var units:=int(j.units)
 match j.get("phase",""):
  "supply","return":return "%d fuel · %s · port link 250 m"%[units,radio_port(j.origin)]
  "meet":
   var id:="npc/"+str(j.ship)
   if not f.traffic.tracks.has(id):return "Waiting for vessel signal"
   var point:Vector3=f.traffic.contact_position(id)
   var metres:=roundi(point.distance_to(f.location))
   return "In transfer range · %d m"%metres if metres<=180 else "Close to 180 m · %.1f km to contact"%(metres/1000.0)
  "deliver":return "%s aboard · %s"%["Survivor" if j.kind=="evacuate" else "%d %s"%[units,j.good],radio_port(j.dest)]
 if j.kind=="evacuate":return "Evacuate one crewmate to the receiving port"
 if j.kind=="tanker":return "Collect %d fuel at origin, then meet the vessel"%units
 return "Collect %d %s in flight for the receiving port"%[units,j.good]

func site_action(id:int)->String:
 var item:Dictionary=a.CATALOG[id]
 if item.kind=="station" and a.permit!=id and a.range_to(id)<=a.HAIL_RANGE:
  return Orders.t("Request docking")
 if f.in_approach(item.site):return Orders.t("Select pad")
 return Orders.L.t("Plot route","atlas")

func choose_site(id:int)->void:
 if not a.focus_contact(id):return
 if f.mode==f.Mode.FLYING and a.CATALOG[id].kind=="station" and a.permit!=id and a.range_to(id)<=a.HAIL_RANGE:
  a.hail()
  if a.permit!=id:return
 # Picking a site never starts an approach. Only the centre button
 # opens the landing modes once the pad and clearance are ready.
 open("")

static func transponder_rows(traffic,id:String,link,comms:bool) -> Array:
 var ship:Dictionary=traffic.tracks.get(id,{})
 if ship.is_empty():return []
 var entries:Array=[["Show on scope","LOCATOR","show_traffic"]]
 var port:=int(ship.get("port",-1))
 if port>=0 and (id not in traffic.LOCAL_RUNS or port in traffic.Regions.PORT_CONTACT):
  entries.append(["Plot port","NAVIGATION","traffic_port"])
 if id==traffic.COMPANY_ID:entries.append(["Company run","DISPATCH","company_run"])
 if id.begins_with("npc/") and ship.get("radio",false) and link.available():
  entries.append(["Hail vessel","COMMS" if comms else "Power comms","traffic_hail"])
 return entries

func raw_rows() -> Array:
 match page:
  "Landing":
   var help:=["Fly to contact","Steer or let go","Computer flies"]
   var choices:=[]
   for i in 3:choices.append([f.landing.t(f.landing.NAMES[i]),f.landing.t(help[i]),f.landing.METHODS[i]])
   return choices
  "Contacts":
   var entries:Array=[]
   if radio.service_available() and not radio.feed.service.is_empty():
    entries.append(["Flight service",str(radio.feed.service.status).to_upper(),"service_log"])
   if a.enabled[2]:
    var ids:Array=f.traffic.tracks.keys()
    ids.sort_custom(func(left:String,right:String):
     var rank:int=f.traffic.priority(left)-f.traffic.priority(right)
     return rank<0 if rank!=0 else left<right)
    for id:String in ids:
     if not traffic_linked(id):continue
     var position:Vector3=f.traffic.contact_position(id)
     var track:Dictionary=f.traffic.tracks[id]
     var signal_label:String={"refuel":"Low fuel","escort":"Freight run","evacuate":"Mayday","tanker":"Fuel request","transship":"Cargo transfer"}.get(track.get("service_signal"),track.role)
     if track.get("assigned",false):signal_label="On assignment"
     entries.append([track.name,signal_label+" · "+a.Regions.range_text(position.distance_to(f.location)),id])
   for id in a.contacts():
    var distress:bool=a.local_distress(id)
    var info:String=("SOS · " if distress else "")+a.Regions.range_text(a.range_to(id))
    if a.CATALOG[id].has("site") and f.mode==f.Mode.FLYING:info=site_action(id)+" · "+info
    var row:=[a.CATALOG[id].name,info,id]
    if id==approach_contact:entries.push_front(row)
    else:entries.append(row)
   return entries
  "Transponder":
   return transponder_rows(f.traffic,traffic_id,radio,a.enabled[3])
  "Radio":
   if not traffic_id.begins_with("npc/") or radio.pending!="":return []
   var entries:Array=[]
   var quote:Variant=radio.report.get("offer")
   if quote is Dictionary:
    if not radio.accepted:
     var rule:String=radio.booking_rule()
     var label:String=rule if rule!="" else ("%d CR"%int(quote.fee) if a.enabled[3] else "Power comms")
     entries.append(["Reserve freight",label,"radio_reserve"])
    entries.append(["Plot pickup","NAVIGATION","radio_pickup"])
   if radio.service_available() and radio.report.get("service") is Dictionary:
    entries.append(["Flight service",radio.TITLES.get(radio.report.service.kind,"Service").to_upper(),"service_offer"])
   if not radio.accepted and entries.size()<3:entries.append(["Call again","COMMS" if a.enabled[3] else "Power comms","traffic_hail"])
   return entries
  "Flight service":
   if radio.pending!="":return []
   var j:=service_details()
   if j.is_empty():return []
   if j.kind in radio.ENCOUNTERS:
    return rendezvous_rows(j)
   if j.has("id"):
    if j.status!="active":return []
    var actions:Array=[]
    if a.enabled[2] and radio.linked("npc/"+str(j.ship)):actions.append(["Track vessel","LOCATOR","service_track"])
    actions.append(["Plot "+("destination" if j.kind=="escort" else "port"),"NAVIGATION","service_port"])
    actions.append(["Cancel service","DISPATCH","service_cancel"])
    return actions
   return [["Fly escort" if j.kind=="escort" else "Transfer port fuel","ACCEPT","service_accept"]]
  "Contact":
   var id:int=a.target;var kind:String=a.CATALOG[id].kind
   if a.CATALOG[id].has("site") and f.mode==f.Mode.FLYING:
    var options:=[[site_action(id),a.Regions.range_text(a.range_to(id)),"site"]]
    if kind!="station":options.append(["Hail contact","COMMS","hail"])
    return options
   if id==a.Regions.BEACON:
    if a.world.lumi:return [["View chart fragment","ATLAS","fragment"]]
    if a.range_to(id)>a.Regions.Optical.REACH:return [["Approach beacon","AUTOPILOT","approach_lamp"]]
    return [["Flash lights back","OPTICAL","blink"]]
   if kind=="hostile":return [["Target lock","TRACKING" if a.lock_id==id else "ACQUIRE","lock"],[a.GROUP_NAMES[a.group],"%d LEFT"%a.missiles if a.group==a.Group.MISSILES else "%d%%"%roundi(a.weapon),"fire"],["Hail ship","COMMS","hail"]]
   if id==a.Cat.CACHE:
    if a.world.cat_phase()=="found":return [["Take cat aboard","AIRLOCK","take_cat"],["Leave the case","LOG","leave_cat"]]
    return [["Inspect freight case","THERMAL SCAN","inspect_case"]]
   if id==a.Cat.CALLER:
    if a.world.cat_phase()=="called":return [["Return the cat","AIRLOCK","return_cat"]]
    return [["Answer caller","COMMS","answer_caller"]]
   if kind=="capsule" and a.world.lark_phase()=="answered":
    return [["Transfer survivors","PASSENGERS","board"],["Decline passage","COMMS","decline"],["Repeat transmission","COMMS","hail"]]
   if kind=="fauna":return [["Listen to call","RECEIVER","hail"],["Scan lifeform","BESTIARY","scan_contact"]]
   if a.local_distress(id):
    var response:=[["Hail ship","SOS","hail"]]
    if id==a.received_from and a.received_waypoint>=0:
     response.append(["Track "+a.CATALOG[a.received_waypoint].name,"COURSE","fix"])
    response.append(["Transfer drive power","2 FUEL","rescue"])
    return response
   if id==a.received_from and a.received_waypoint>=0:
    return [["Hail again","COMMS","hail"],["Track "+a.CATALOG[a.received_waypoint].name,"COURSE","fix"]]
   return [[f.landing.t("Request pad") if kind=="station" else "Hail contact",f.landing.t("Cleared").to_upper() if a.permit==id else "COMMS","hail"]]
  "Ship":return [["Components","6 MODULES","modules"],["Launch Kite","CELL %d%%"%roundi(a.plant.cell),"fighter"],["Hardpoints","DEPLOYED" if a.deployed else "STOWED","arms"],["Cruise drive","ENGAGED" if a.cruise else "STANDBY","cruise"],["Engine boost","%d%%"%roundi(a.engine),"boost"],["Full service","%d CR"%radio.feed.ship.computer.wallet.service_price() if radio.feed else "DOCK","service"],["Fire control",a.GROUP_NAMES[a.group].to_upper(),"fire_control"],["Flight mode","ASSISTED" if f.guidance.simple else "SIMULATION","mode"],["Landing assist","ON" if f.assisted else "MANUAL","assist"],["Drive checklist","NAV / SYS","drive"],[flight_order(),"HELM","operate"],receiver.option(self)]
  "Drive":
   var entries:Array=[]
   entries.append(["Disengage autopilot" if f.autopilot.active() else "Fly on autopilot","PLANNED COURSE","autopilot"])
   for cmd in ["cruise","jump","boost"]:
    var reasons:PackedStringArray=a.drive_blockers(cmd)
    var name:String={"cruise":"Exit cruise" if a.cruise else "Engage cruise","jump":"Cancel charge" if a.charge>0 else "Shift jump","boost":"Boost"}[cmd]
    if reasons.is_empty():entries.append([name,"AVAILABLE",cmd])
    else:
     for reason in reasons:entries.append([name,reason,cmd])
   return entries
  "Fire control":
   var controls:Array=[["Fire group",a.GROUP_NAMES[a.group],"cycle"]]
   if a.group!=a.Group.MISSILES:controls.append(["Mount","GIMBAL" if a.gimballed else "FIXED","mount"])
   controls.append(["Point defence","INTERCEPT" if a.incoming>0 else ("RECHARGE" if a.defence_cooldown>0 else "READY"),"defend"])
   if a.hostile_id>=0:controls.append(["Mark patrol","HELM + KITE","designate"])
   return controls
  "Modules":
   var list:Array=[]
   for i in a.MODULES.size():list.append([a.MODULES[i],"ONLINE" if a.enabled[i] else "OFFLINE",i])
   return list
  "Power":
   var list:Array=[]
   for i in 3:list.append([["Systems & shields","Engines & boost","Weapons"][i],str(a.pips[i])+" / 4",i])
   if a.plant.weakest():
    var damaged:String=a.plant.weakest()
    list.append(["Bypass  ·  "+a.plant.TITLES[a.plant.PARTS.find(damaged)],"%d%%"%roundi(a.plant.health[damaged]),"bypass"])
   if f.guidance.simple:list.append(["Auto power","ON" if a.auto_power() else "OFF","balance"])
   return list
 return []

func rows() -> Array:
 var entries:=raw_rows()
 if page in ["Landing","Drive"]:return entries
 for entry in entries:
  if entry[2] is String:
   var reason:String=a.blocker(entry[2])
   if reason!="":entry[1]=reason
 return entries

func activate(power_delta:int=1) -> void:
 var entries:=rows()
 # A live checklist can shrink between a paint and the pilot's press.
 # A tap on a blocked jump must not turn into a boost or start a new charge.
 if page=="Drive" and cursor<shown_drive_rows.size() and (cursor>=entries.size() or entries[cursor]!=shown_drive_rows[cursor]):
  var shown:Array=shown_drive_rows[cursor]
  for i in entries.size():
   if entries[i][2]==shown[2]:
    cursor=i;break
  # Honour an unchanged cancellation even if a new interlock above it
  # moved the row before release. Never start a drive on a stale press.
  if shown[0] not in ["Cancel charge","Exit cruise"] or cursor>=entries.size() or entries[cursor]!=shown:
   refresh();return
 if cursor>=entries.size() or entries.is_empty() or a.transit>0:return
 var id_before:int=a.target
 var action:Variant=entries[cursor][2]
 match page:
  "Landing":
   f.request_landing(action)
   open("");return
  "Contacts":
   if action is String and action=="service_log":
    service_from_log=true;radio.notice="";open("Flight service")
   elif action is String:
    traffic_id=action;open("Transponder")
   else:
    traffic_id=""
    if a.CATALOG[action].has("site"):choose_site(action)
    elif a.focus_contact(action):open("Contact")
  "Power":
   if action is String and action=="bypass":a.bypass()
   elif action is String and action=="balance":
    if a.auto_power():
     a.manual_allocation.clear();a.power_override=true
    else:a.reset_allocation();a.balance_power()
   else:a.distribute(action,power_delta)
  "Modules":a.module_switch(action)
  _:
   match action:
    "autopilot":
     if f.autopilot.active():f.autopilot.manual(f)
     elif f.autopilot.resume(f):open("")
    "traffic_hail":
     if traffic_id.begins_with("npc/") and a.enabled[3] and radio.pending=="" and radio.linked(traffic_id):
      radio.hail(traffic_id);open("Radio")
    "service_offer":
     service_from_log=false;radio.notice="";open("Flight service")
    "service_accept":
     if a.enabled[3]:radio.service_order("accept")
     else:radio.notice="Power comms"
    "service_track":
     traffic_id="npc/"+str(service_details().ship);open("Scope")
    "collect","deliver","return":
     if a.enabled[3]:radio.service_order(action)
     else:radio.notice="Power comms"
    "service_port","service_source":
     var j:=service_details()
     var site:int=f.traffic.port_id(str(j.origin if action=="service_source" else j.dest))
     if site>=0 and a.navigate_to(site):a.manual_course.emit();open("")
    "service_cancel":radio.service_order("cancel")
    "radio_reserve":
     if a.enabled[3] and f.traffic.models.has(traffic_id):radio.reserve()
    "radio_pickup":
     var site:int=f.traffic.port_id(str(radio.report.offer.source))
     if site>=0 and a.navigate_to(site):a.manual_course.emit();open("")
    "company_run":
     if traffic_id==f.traffic.COMPANY_ID and traffic_linked(traffic_id):open("");business_requested.emit()
    "show_traffic":open("Scope")
    "traffic_port":
     if traffic_linked(traffic_id) and a.navigate_to(int(f.traffic.tracks[traffic_id].port)):a.manual_course.emit();open("")
    "operate":operate.emit()
    "broadcast_channel":
     if receiver.change(self):open("");return
    "drive":open("Drive")
    "jump":a.jump()
    "modules":open("Modules")
    "arms":a.hardpoints()
    "cruise":a.toggle_cruise()
    "boost":a.boost_drive()
    "fighter":fighter_requested.emit()
    "service":a.service()
    "approach_lamp":
     if f.autopilot.engage(f,a.target):open("")
    "blink":
     if a.optical.answer(a):open("")
    "fragment":show_fragment()
    "site":choose_site(a.target)
    "hail":a.hail()
    "inspect_case","take_cat","leave_cat","answer_caller","return_cat":
     a.cat_action(action)
     if not a.contact_present(id_before):open("")
    "board","decline":
     if a.story_action(action):open("")
    "rescue":a.start_assistance()
    "scan_contact":a.scan_contact()
    "fix":a.track_transmission();open("")
    "assist":setting_requested.emit("Landing assist")
    "mode":setting_requested.emit("Flight mode")
    "fire_control":open("Fire control")
    "cycle":a.cycle_group();cursor=0
    "mount":a.cycle_mount()
    "defend":a.intercept()
    "designate":a.designate()
    "lock":a.acquire()
    "fire":a.fire()
 refresh()

func back() -> void:
 # A pending mouse, touch or stick click belongs to the departing layer.
 if page in ["Local","Chart"]:chart.release_pointer()
 if page in ["Local","Chart"] and chart.composing():chart.finish_typing();return
 if page in ["Local","Chart"] and chart.ticket.active:chart.ticket.back(chart);return
 if page in ["Local","Chart"] and chart.places and chart.directory.comparing:
  chart.directory.comparing=false;return
 if page in ["Local","Chart"] and chart.places and chart.directory.search.active:
  chart.directory.search.close(chart);return
 if page=="Chart" and chart.archive.active:chart.archive.close(chart);return
 if page in ["Chart","Local"] and chart.places:chart.show_places(false);return
 if page=="Chart" and chart.sounding:chart.end_sounding();return
 if page=="Chart" and chart.pointer_pos.is_finite():chart.reset_pointer();return
 if page=="Chart" and chart.remote>=0:chart.overview();return
 if page=="Local" and chart.editing:chart.discard();return
 if page=="Flight service":open("Contacts" if service_from_log else "Radio");return
 if page=="Radio":open("Transponder");return
 open("Contacts" if page in ["Contact","Transponder"] else ("Ship" if page in ["Modules","Fire control","Drive"] else ("Chart" if page=="Local" else "")))

func event(e:InputEvent) -> bool:
 if page in ["Local","Chart"] and chart.composer_input(e):return true
 if page in ["Local","Chart"] and chart.ticket.active:return chart.ticket.input(chart,e)
 if page in ["Local","Chart"] and chart.places:
  var find=chart.directory.search
  if e is InputEventKey and e.pressed and not e.echo and e.ctrl_pressed:
   if e.physical_keycode==KEY_F or e.keycode==KEY_F:
    if find.active:find.field.grab_focus();find.field.select_all()
    else:find.start(chart,true)
    return true
   if e.physical_keycode in [KEY_ENTER,KEY_KP_ENTER]:
    chart.directory.plan(chart);return true
  if find.active and find.field.has_focus():
   if e is InputEventKey:return chart.directory.keyboard(chart,e)
   if e is InputEventJoypadButton and e.pressed:find.field.release_focus()
  if e.is_action_pressed("previous_item"):
   if find.active:find.close(chart)
   else:find.start(chart,e is InputEventKey)
   return true
 if page in ["Chart","Local"] and e.is_pressed() and not e.is_echo():
  var key:int=e.physical_keycode if e is InputEventKey else KEY_NONE
  var pad:int=e.button_index if e is InputEventJoypadButton else -1
  if not chart.archive.active and (key==KEY_TAB or pad==JOY_BUTTON_X):
   chart.show_places(not chart.places);return true
  if chart.places and (key==KEY_M or pad==JOY_BUTTON_Y):
   chart.directory.reveal(chart);return true
  if chart.places and (key==KEY_T or pad==JOY_BUTTON_LEFT_STICK):
   chart.directory.compare(chart);return true
 if y_down and e.is_action_pressed("interact"):
  chord=true;a.intercept();return true
 if page=="" and e is InputEventKey and e.physical_keycode==KEY_G and e.pressed and not e.echo:
  if y_down:chord=true;a.cycle_mount()
  else:a.cycle_group()
  return true
 if (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_RIGHT_STICK and e.pressed) or (e is InputEventKey and e.physical_keycode==KEY_V and e.pressed and not e.echo):
  open("" if page=="Scope" else "Scope");return true
 if e is InputEventKey and e.is_action_pressed("pick_item"):
  y_down=true;chord=false;return true
 if e is InputEventKey and e.is_action_released("pick_item"):
  if y_down and not chord:
   if page=="":a.nose_contact()
   else:open("")
  y_down=false;chord=false;return true
 var desktop_keys:bool=e is InputEventKey and prompts!=null and prompts.bindings!=null
 var accept:bool=e.is_action_pressed("interact") or e.is_action_pressed("ui_accept")
 if desktop_keys and e.is_action_pressed("helm_action"):accept=true
 var dir:=""
 for pair in [["rotate_left","ui_left","Contacts"],["rotate_right","ui_right","Ship"],["fly_up","ui_up","Chart"],["fly_down","ui_down","Power"]]:
  # An open PC panel owns Space and E. Do not also lift or roll.
  if (not desktop_keys and e.is_action_pressed(pair[0])) or e.is_action_pressed(pair[1]):dir=pair[2]
 if y_down and dir!="":
  chord=true;open(dir);return true
 if page=="":return false
 if e.is_action_pressed("cancel_ship"):
  back();return true
 if page in ["Local","Chart"]:
  if chart.archive.active:
   chart.archive.navigate(chart,dir,accept)
   return not e.is_action_pressed("pause_ship")
  if chart.places:
   if e.is_action_pressed("next_item"):
    chart.directory.plan(chart);return true
   chart.directory.navigate(chart,dir,accept)
   return not e.is_action_pressed("pause_ship")
  if page=="Chart" and e.is_pressed() and not e.is_echo() and ((e is InputEventKey and e.physical_keycode==KEY_HOME) or (e is InputEventJoypadButton and e.button_index==JOY_BUTTON_LEFT_STICK)):
   chart.reset_zoom();return true
  if chart.sounding:
   if dir=="Contacts" or e.is_action_pressed("previous_item"):chart.sounding.choose(chart,chart.sounding.selected-1)
   elif dir=="Ship" or e.is_action_pressed("next_item"):chart.sounding.choose(chart,chart.sounding.selected+1)
   elif dir in ["Chart","Power"]:cursor=posmod(cursor+(-1 if dir=="Chart" else 1),chart.sounding.actions(chart).size())
   elif accept:chart.sounding.action(chart,cursor)
   return not e.is_action_pressed("pause_ship")
  if e.is_action_pressed("previous_item"):chart.browse(a,chart.region-1)
  elif e.is_action_pressed("next_item"):chart.browse(a,chart.region+1)
  elif dir in ["Contacts","Ship"]:
   var step:=-1 if dir=="Contacts" else 1
   if page=="Local":chart.step(a,step)
   else:chart.browse(a,chart.region+step)
  elif dir in ["Chart","Power"]:cursor=posmod(cursor+(-1 if dir=="Chart" else 1),chart.controls().size())
  elif accept:chart.act(cursor)
  return not e.is_action_pressed("pause_ship")
 if accept:
  activate();return true
 if page=="Power" and dir in ["Contacts","Ship"]:
  activate(-1 if dir=="Contacts" else 1);return true
 if page=="Scope":return not e.is_action_pressed("pause_ship")
 if dir in ["Chart","Power"]:cursor=posmod(cursor+(-1 if dir=="Chart" else 1),maxi(1,rows().size()))
 return not e.is_action_pressed("pause_ship")

func commit_waypoint() -> void:
 if chart.region==a.sector:
  if a.focus_contact(chart.focus):open("")
 elif a.navigate_to(chart.focus):
  a.manual_course.emit();open("Chart")

func _notification(what:int)->void:
 if what==NOTIFICATION_APPLICATION_FOCUS_OUT or (what==NOTIFICATION_VISIBILITY_CHANGED and not visible):
  panel_tap.clear()

func _input(e:InputEvent) -> void:
 if e is InputEventScreenTouch and (not e.pressed or e.canceled) and panel_tap.end(e):
  get_viewport().set_input_as_handled();return
 if not visible or not helm_art.helm_root.is_inside_tree():return
 if e.device==InputEvent.DEVICE_ID_EMULATION:return
 if page in ["Local","Chart"]:
  if chart.pointer(e):get_viewport().set_input_as_handled()
  return
 var pos:Vector2
 if e is InputEventScreenTouch and e.pressed and not e.canceled:pos=e.position
 elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed and not e.canceled:pos=e.position
 else:return
 var camera:Camera3D=pilot.pilot_camera
 if page=="":
  if faces.can_press(pos):
   operate.emit();get_viewport().set_input_as_handled();return
  for i in 2:
   var dial_hit:=face_hit(camera,pos,helm_art.helm_dials[i],Vector2.ONE*.225)
   if dial_hit.x>=0 and dial_hit.distance_to(Vector2.ONE*.5)<=.5:
    open("Drive" if i==0 else "Fire control");get_viewport().set_input_as_handled();return
   var uv:=face_hit(camera,pos,helm_art.helm_keys[i],KEY_SIZE)
   if uv.x>=0:
    open("Contacts" if i==0 else "Power");get_viewport().set_input_as_handled();return
 for side in 2:
  if page in ["","Scope"] or side_of(page)!=side or extensions[side]<0.98:continue
  var uv:=face_hit(camera,pos,surfaces[side],PANEL_SIZE)
  if uv.x<0:continue
  if not panel_tap.begin(e):
   get_viewport().set_input_as_handled();return
  var px:=uv*Vector2(PIXELS)
  if px.y<48:
   if px.x>507:open("")
   elif side==0:open("Contacts" if px.x<260 else "Chart")
   else:open("Ship" if px.x<260 else "Power")
  elif page in ["Contacts","Ship","Drive"] and rows().size()>6 and px.y<87 and px.x>=409:
   var count:=rows().size()
   cursor=clampi(first_button+11 if px.x>=502 else first_button-1,0,count-1)
   refresh()
  else:
   for i in buttons.size():
    if buttons[i].has_point(px):
     cursor=i+first_button
     activate(-1 if page=="Power" and px.x>=321 and px.x<384 else 1)
     break
  get_viewport().set_input_as_handled();return

 if page in ["","Scope"] and not camera.is_position_behind(helm_art.radar.global_position):
  var dial:Vector2=camera.unproject_position(helm_art.radar.global_position)
  var rim:Vector2=camera.unproject_position(helm_art.radar.to_global(Vector3(0.235,0.045,0)))
  if pos.distance_to(dial)<dial.distance_to(rim):
   open("" if page=="Scope" else "Scope");get_viewport().set_input_as_handled()

func face_hit(camera:Camera3D,pos:Vector2,face:Node3D,size:Vector2) -> Vector2:
 var normal:=face.global_basis.z.normalized()
 var ray:=camera.project_ray_normal(pos)
 if ray.dot(normal)>=0:return Vector2(-1,-1)
 var hit:Variant=Plane(normal,face.global_position).intersects_ray(camera.project_ray_origin(pos),ray)
 if hit!=null:
  var local:=face.to_local(hit)
  var uv:=Vector2(local.x,-local.y)/size+Vector2.ONE*0.5
  if Rect2(Vector2.ZERO,Vector2.ONE).has_point(uv):return uv
 return Vector2(-1,-1)

func label(c:Control,x:float,y:float,value:String,col:Color,px:int=23) -> void:
 c.draw_string(ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func panel_label(c:Control,x:float,y:float,value:String,col:Color,px:int,width:float)->void:
 var font:=Orders.L.font_for(Orders.L.current())
 var length:=font.get_string_size(value,0,-1,px).x
 var point:=mini(px,floori(px*width/maxf(1.,length)))
 c.draw_string(font,Vector2(x,y),value,0,width,maxi(1,point),col)

const ROW_SYMBOLS:={
 "site":"pad","company_run":"market","service_log":"list","show_traffic":"radar","service_track":"radar","traffic_port":"course",
 "service_port":"course","radio_pickup":"pin","fix":"course","service_cancel":"clear",
 "traffic_hail":"radio","hail":"radio","answer_caller":"radio","service_offer":"list",
 "service_accept":"assigned","radio_reserve":"cargo","collect":"cargo","deliver":"cargo",
 "blink":"scan","fragment":"chart","scan_contact":"scan","inspect_case":"scan","modules":"modules","fighter":"ship","service":"fuel",
 "drive":"list","cruise":"cruise","jump":"jump","boost":"boost","assist":"pad",
 "fire_control":"focus","lock":"focus","defend":"shield","designate":"focus","bypass":"power","board":"ship","rescue":"charge",
 "arms":"extend","mount":"modules","cycle":"list","return":"back","decline":"clear"
}

func row_symbol(action:Variant) -> String:
 if page=="Landing":return ["manual","pad","auto"][f.landing.METHODS.find(action)]
 if page=="Contacts":
  if action is int:
   if a.local_distress(action):return "sos"
   return Symbols.contact(a.CATALOG[action].kind)
  if action=="service_log":return "list"
  match f.traffic.priority(action):
   0:return "assigned"
   1:return "sos"
  return "ship"
 if action in ["mode","balance"]:return "auto"
 if page=="Power":return ["shield","boost","focus"][action]
 if page=="Modules":return ["boost","shield","radar","radio","jump","focus"][action]
 if action=="autopilot":return "manual" if f.autopilot.active() else "auto"
 if action=="operate":return canopy.flight_symbol(a)
 return ROW_SYMBOLS.get(action,"")

func paint(c:Control,side:int) -> void:
 if a==null or page in ["","Scope","Local","Chart"] or side_of(page)!=side:return
 c.draw_rect(Rect2(Vector2.ZERO,Vector2(PIXELS)),Color("0d2028"))
 if page=="Landing":
  _landing_panel(c);return
 var accent:=NAV_BLUE if side==0 else MINT
 var primary:=page in ["Contacts","Contact","Transponder","Radio","Flight service","Ship","Modules","Fire control","Drive"]
 panel_label(c,20,32,"CONTACTS" if side==0 else Orders.t("SYSTEMS"),accent if primary else MUTED,22,224)
 panel_label(c,274,32,"CHART" if side==0 else Orders.t("POWER"),MUTED if primary else accent,22,98)
 var alert:=""
 if a.incoming>0:alert="INBOUND"
 elif a.hull<35:alert="HULL LOW"
 elif a.shield<25:alert="SHIELD LOW"
 elif a.fuel<a.JUMP_COST:alert="LOW FUEL"
 if alert!="":panel_label(c,380,32,Orders.t(alert) if side>0 else alert,RED,17,122)
 panel_label(c,519,32,Orders.t("STOW") if side>0 else "STOW",WHITE,19,72)
 c.draw_line(Vector2(15,47),Vector2(584,47),Color("345159"),1)
 var tab_x:=20 if primary else 274
 c.draw_line(Vector2(tab_x,46),Vector2(tab_x+91,46),accent,3)
 buttons.clear()
 var top:=74;var height:=38
 if page=="Contacts":
  var up:Vector3=f.attitude.transposed()*Vector3.UP
  label(c,23,77,"PITCH  %+.0f°     BANK  %+.0f°"%[rad_to_deg(asin(clampf(-up.z,-1.0,1.0))),rad_to_deg(atan2(up.x,up.y))],MUTED,19)
  if rows().size()>6:
   label(c,415,77,"‹ Prev",MUTED if cursor<6 else WHITE,20)
   label(c,503,77,"Next ›",MUTED if cursor==rows().size()-1 else WHITE,20)
  top=88
 elif page in ["Ship","Drive"]:
  panel_label(c,23,79,Orders.t("HULL  %d%%     SHIELD  %d%%     FUEL  %d")%[roundi(a.hull),roundi(a.shield),floori(a.fuel)],MINT,20,380)
  if rows().size()>6:
   panel_label(c,420,77,Orders.t("‹ Prev"),MUTED if cursor<6 else WHITE,18,81)
   panel_label(c,508,77,Orders.t("Next ›"),WHITE if cursor<rows().size()-1 else MUTED,18,81)
  top=88
 elif page=="Modules":
  label(c,18,75,"REACTOR   %d / %d MW"%[a.reactor_draw(),a.REACTOR_MW],NAV_BLUE,20);top=84
 elif page=="Flight service":
  var j:=service_details()
  if j.is_empty():return
  var escort:bool=j.kind=="escort"
  label(c,20,84,radio.TITLES.get(j.kind,"Flight service"),NAV_BLUE,30)
  label(c,20,120,j.get("name",radio.report.get("name","Vessel")),WHITE,24)
  var route:=radio_port(j.origin)
  if j.origin!=j.dest:route+="  →  "+radio_port(j.dest)
  if j.get("lot")!=null:route="Requested by "+radio_port(j.dest)
  label(c,20,154,route,WHITE,21)
  var status:String=j.get("status","offered")
  var line:="Stay within 650 m for 75% of the remaining leg" if escort else "Within 250 m · transfer %d units from port stock"%int(j.get("units",0))
  if status=="active":
   line=("In formation" if j.nearby else "Close the gap")+"  ·  leg %d%%"%roundi(100*j.progress) if escort else "Fuel aboard · waiting for departure"
  if j.kind in radio.ENCOUNTERS:line=rendezvous_line(j)
  if status not in ["offered","active"]:line={"completed":"Completed","lost":"Rendezvous window closed" if not escort else "Escort incomplete","expired":"Departure window expired","cancelled":"Cancelled"}.get(status,status.capitalize())
  label(c,20,192,line,MINT,20)
  label(c,20,226,("Paid" if status=="completed" else "Service fee")+"  ·  %d CR"%int(j.fee),WHITE,21)
  if radio.notice!="":label(c,20,253,radio.notice,NAV_BLUE,18)
  top=234 if radio.notice.is_empty() else 258
  height=33
 elif page=="Radio":
  var ship:Dictionary=f.traffic.tracks.get(traffic_id,{})
  var logbook:Dictionary=radio.report
  label(c,20,80,ship.get("name","Vessel"),NAV_BLUE,27)
  var task:=str(logbook.get("activity",""))
  var duty:String={"fulfill_delivery":"On delivery","trade_run":"Trading"}.get(task,task.capitalize())
  var cargo:Dictionary=logbook.get("cargo",{})
  var contents:Array=[]
  for item:String in cargo:
   if int(cargo[item])>0:contents.append("%d %s"%[int(cargo[item]),item.capitalize()])
  contents.sort()
  if not logbook.is_empty():
   label(c,20,112,(duty+"  ·  " if duty!="" else "")+("Cargo hold empty" if contents.is_empty() else str(contents[0])+(" +%d"%int(contents.size()-1) if contents.size()>1 else "")),MINT,19)
  var quote:Variant=logbook.get("offer")
  if quote is Dictionary:
   label(c,20,150,"Freight  ·  %s  ×%d"%[str(quote.good).capitalize(),int(quote.units)],WHITE,25)
   label(c,20,181,radio_port(quote.source)+"  →  "+radio_port(quote.dest),WHITE,20)
  if radio.notice!="":label(c,20,209,radio.notice,NAV_BLUE,19)
  top=224
 elif page=="Transponder":
  if not f.traffic.tracks.has(traffic_id):return
  var ship:Dictionary=f.traffic.tracks[traffic_id]
  var detail:="%s · %d m"%[ship.role,roundi(f.traffic.contact_position(traffic_id).distance_to(f.location))]
  if traffic_id==f.traffic.WORKSHOP_ID:
   panel_label(c,20,90,ship.name,NAV_BLUE,30,560)
   var status:String=ship.status
   var port:=int(ship.get("port",-1))
   var origin:=int(ship.get("origin",-1))
   var route:=""
   if port in a.Regions.PORT_CONTACT:
    var goal:String=a.Regions.CONTACTS[port].name
    if origin in a.Regions.PORT_CONTACT and origin!=port:
     route=a.Regions.CONTACTS[origin].name+" → "+goal
    elif status==goal or not status.contains(goal):route="→ "+goal
    if status==goal:status="On assignment"
   panel_label(c,20,127,status,WHITE,24,560)
   var line:=162
   if route!="":
    panel_label(c,20,line,route,WHITE,22,560)
    line+=32
   if ship.duration>0:detail+=" · %d s"%ceili(ship.duration)
   panel_label(c,20,line,detail,MINT,21,560)
   top=line+24
  else:
   label(c,20,90,ship.name,NAV_BLUE,30)
   label(c,20,130,ship.status,WHITE,24)
   label(c,20,165,detail,MINT,21)
   top=190
 elif page=="Contact":
  label(c,18,94,a.CATALOG[a.target].name,NAV_BLUE,32)
  if a.CATALOG[a.target].has("role"):label(c,362,94,a.CATALOG[a.target].role.to_upper(),MINT,19)
  top=121
 elif page=="Power":
  label(c,25,85,"BUS",MUTED,19);label(c,244,85,"CHARGE",MUTED,19)
  label(c,375,85,"6 POWER UNITS",MINT,19);top=101;height=54 if f.guidance.simple else 69
 var entries:=rows()
 if page=="Drive":shown_drive_rows=entries
 cursor=clampi(cursor,0,maxi(0,entries.size()-1))
 first_button=maxi(0,cursor-5)
 for i in range(first_button,mini(first_button+6,entries.size())):
  var r:=Rect2(14,top+(i-first_button)*height,571,height-2);buttons.append(r)
  if i==cursor:c.draw_rect(r,Color("2a474e"));c.draw_rect(Rect2(r.position,Vector2(4,r.size.y)),NAV_BLUE)
  var icon:=row_symbol(entries[i][2])
  var left:=25 if icon.is_empty() else 58
  var baseline:float=r.position.y+(36 if page=="Power" else 27)
  if not icon.is_empty():
   var tint:=RED if icon=="sos" else (accent if i==cursor or icon=="assigned" else MUTED)
   Symbols.draw(c,icon,Vector2(37,baseline-8),24,tint)
  var title:=str(entries[i][0])
  var available:float=(225 if page=="Power" else 322)-left
  panel_label(c,left,baseline,Orders.feedback(title) if side>0 else title,WHITE,23,available)
  if page=="Power" and i<3:
   label(c,245,r.position.y+36,"%d%%"%roundi([a.shield,a.engine,a.weapon][i]),MINT,21)
   label(c,342,r.position.y+38,"−",WHITE if a.pips[i]>0 else MUTED,30)
   for j in 4:c.draw_rect(Rect2(389+31*j,r.position.y+19,23,17),NAV_BLUE if j<a.pips[i] else Color("36494e"))
   label(c,536,r.position.y+38,"+",WHITE if a.pips[i]<4 else MUTED,30)
  else:
   var detail:=str(entries[i][1])
   panel_label(c,330,r.position.y+26,Orders.feedback(detail) if side>0 else detail,MINT,17,249)
 if a.incoming>0 or a.reply_time>0:
  c.draw_rect(Rect2(0,320,600,40),Color("243b40"))
  if a.incoming>0:
   panel_label(c,13,347,"MISSILE INBOUND  ·  %d s"%ceili(a.incoming),RED,19,574)
  else:
   var face:=Orders.L.font_for(Orders.L.current())
   radio_text.set_message(Orders.feedback(a.reply),face,574)
   for i in radio_text.lines.size():
    var baseline:=347 if radio_text.lines.size()==1 else 335+i*19
    c.draw_string(face,Vector2(13,baseline),radio_text.lines[i],HORIZONTAL_ALIGNMENT_LEFT,574,radio_text.px,NAV_BLUE)
 elif page=="Drive" and coach and not a.cruise and coach.ship.day.trial.active():
  # Only the requested checklist shows the two estimates. Never insert
  # rows into the control list or cover the radio and missile feedback.
  var card:Dictionary=coach.ship.day.trial.card()
  if card.get("action")=="cruise":
   panel_label(c,13,335,card.hint.get_slice("\n",0),MINT,17,574)
   panel_label(c,13,355,card.hint.get_slice("\n",1),NAV_BLUE,17,574)

func _landing_panel(c:Control)->void:
 var pad=f.landing
 var font:Font=pad.L.font_for(pad.L.current())
 var station:bool=a.CATALOG[a.target].kind=="station"
 var assigned:String=pad.t("Pad 01" if station else "Open pad")
 var occupied:bool=pad.busy(f,f.landing_point(f.destination))
 var tone:=RED if occupied else MINT
 buttons.clear();first_button=0
 c.draw_string(font,Vector2(19,34),assigned,HORIZONTAL_ALIGNMENT_LEFT,232,24,tone)
 c.draw_string(font,Vector2(243,34),f.NAMES[f.destination],HORIZONTAL_ALIGNMENT_RIGHT,237,21,WHITE)
 Symbols.draw(c,"clear",Vector2(555,26),25,MUTED)
 c.draw_line(Vector2(16,49),Vector2(584,49),Color("345159"),1.)
 var choices:=rows()
 for i in choices.size():
  var rect:=Rect2(13,62+i*65,574,61)
  buttons.append(rect)
  if cursor==i:
   c.draw_rect(rect,Color("254853"));c.draw_rect(Rect2(rect.position,Vector2(5,61)),NAV_BLUE)
  Symbols.draw(c,row_symbol(choices[i][2]),rect.position+Vector2(31,31),30,NAV_BLUE if i==cursor else MUTED)
  for j in 2:
   var value:String=choices[i][j]
   var px:=26 if j==0 else 21
   var width:=237. if j==0 else 261.
   var extent:=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
   var size:=mini(px,floori(px*width/maxf(1.,extent)))
   c.draw_string(font,rect.position+Vector2(59 if j==0 else 301,39),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,WHITE if j==0 else MINT)
 var tip:String=pad.t("Pad occupied. Hold clear and call again.") if occupied else pad.t("Confirm to begin. Cancel to keep flying.")
 if not occupied and cursor==0 and not f.in_approach(f.destination,f.MANUAL_WINDOW):tip=pad.t("Manual approach within 8 m and 9 m height")
 var px:=mini(22,floori(22.*548./maxf(1.,font.get_string_size(tip,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x)))
 c.draw_string(font,Vector2(23,309),tip,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)
 c.draw_line(Vector2(15,271),Vector2(584,271),Color("345159"),1.)
 var nearby:String=pad.cargo.summary(pad,a.target)
 if not nearby.is_empty():
  var small:=mini(18,floori(18.*552./maxf(1.,font.get_string_size(nearby,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x)))
  c.draw_string(font,Vector2(23,345),nearby,HORIZONTAL_ALIGNMENT_LEFT,-1,small,MUTED)
