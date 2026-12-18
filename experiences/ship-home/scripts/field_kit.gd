# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Activity=preload("res://scripts/activity_controls.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
## Island field kit. One SDK hand slot serves free exploration and pier fishing.
const Dig=preload("cluster_fields.gd")
const Scanner=preload("res://addons/avatar/items/field_scanner.tres")
const Rod=preload("res://addons/avatar/items/fishing_rod.tres")
const Pulse=preload("res://addons/avatar/items/pulse_sidearm.tres")
const Prism=preload("res://addons/avatar/items/prism.tres")
const Wand=preload("res://addons/avatar/items/tide_wand.tres")
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const WAND:=5
const ITEMS=[null,Scanner,Rod,Pulse,Prism,Wand]
const NAMES=["Hands","Scanner","Rod","Pulse","Prism","Wand"]
const ICONS=[preload("res://assets/field-kit/hands.svg"),preload("res://assets/field-kit/scanner.svg"),preload("res://assets/field-kit/rod.svg"),preload("res://assets/field-kit/pulse.svg"),preload("res://assets/field-kit/prism.svg"),preload("res://assets/field-kit/wand.svg")]
const IDS=["","ship-field-scanner","ship-field-rod","ship-field-pulse","ship-field-prism","ship-field-wand"]
const SCAN_SECONDS=1.65
const TRACK_SECONDS=0.55
const Catalogue=preload("res://scripts/field_catalogue.gd")
const Target=preload("res://scripts/scan_target.gd")
const FieldRhythm=preload("res://addons/avatar/fauna/rhythm.gd")
const WildAnimal=preload("res://addons/avatar/fauna/animal.gd")
const RANGE=6.0
const Tracks=preload("field_tracks.gd")
var hunt:=preload("field_hunt.gd").new()
var home
var slot:=0
var last_device:=1
var bound_visual:Node3D
var bar:=HBoxContainer.new()
var slots:Array[Button]=[]
var previous:=Button.new()
var following:=Button.new()
var weather_icon:=""
var weather_caption:=""
var readout:=Label.new()
var observation:=""
var current_mark:=Vector2.INF
var current_text:=""
var current_warning:=false
var current_action:=""
var current_ahead:=false
var animal_focus:Variant
var locked:=""
var progress:=0.0
var held:=false
var finger_scan:=""
const CELL_CAPACITY:=12
var pulses:=CELL_CAPACITY
var recharge:=0.0
var cooldown:=0.0
var reticle:=false
var display_progress:=-1
var trigger_latched:=false
var form:int=Spell.Form.FLOW
var element:int=Spell.Element.FROST
var wand_hint:=""
var mix_offset:=0
var forecast:=-1
var aim_delay:=0.
var reaction:=-1
var reaction_left:=0.
var charging:=false
var windup:=0.

func affinity() -> int:
 return Spell.Fields.blend(element,(element+mix_offset)%Spell.ELEMENTS.size())

func tint_wand() -> void:
 var wand:Node3D=home.walker.equipment.equipped_model()
 if wand and wand.has_method("tint"):wand.tint(Spell.Fields.COLORS[affinity()])

func tune(change:int) -> void:
 home.sound.cue("toggle",-12.,1. if change else 1.24)
 if charging and change==0:mix_offset=posmod(mix_offset+1,Spell.ELEMENTS.size())
 elif change==0:element=posmod(element+1,Spell.ELEMENTS.size())
 else:form=posmod(form+change,Spell.FORMS.size())
 if form!=Spell.Form.RING:home.echoes.clear_guide()
 forecast=-1;aim_delay=0.
 tint_wand();queue_redraw()

func show_reaction(kind:int) -> void:
 if slot!=WAND:return
 reaction=kind;reaction_left=1.6;queue_redraw()

func cancel_cast() -> void:
 if not charging:return
 home.sound.charge.stop()
 var wand:Node3D=home.walker.equipment.equipped_model()
 if wand and wand.has_method("focus"):wand.focus(0.)
 home.echoes.clear_guide()
 charging=false;windup=0.;forecast=-1;aim_delay=0.
 if mix_offset:
  mix_offset=0;tint_wand()
 queue_redraw()

func release_cast() -> void:
 var charge:=roundi(windup*100/Spell.MAX_HOLD)
 var kind:=affinity()
 cancel_cast()
 if slot!=WAND or not available() or home.foot.wheel or home.foot.ability_held:return
 home.echoes.cast_wand(form,kind,charge)


func configure(scene:Node,layer:CanvasLayer) -> void:
 home=scene;home.prompts.device_changed.connect(queue_redraw);layer.add_child(self);set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 mouse_filter=MOUSE_FILTER_IGNORE;bar.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(bar);bar.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
 bar.grow_horizontal=GROW_DIRECTION_BOTH;bar.grow_vertical=GROW_DIRECTION_BEGIN;bar.offset_bottom=-12
 bar.add_theme_constant_override("separation",5)
 bar.add_child(previous);previous.pressed.connect(cycle.bind(-1))
 for i in ITEMS.size():
  var button:=Button.new();button.text=NAMES[i];button.icon=ICONS[i];button.toggle_mode=true
  button.custom_minimum_size=Vector2(98,41);bar.add_child(button);slots.append(button)
  button.pressed.connect(select_slot.bind(i))
 bar.add_child(following);following.pressed.connect(cycle.bind(1))
 for button:Button in bar.get_children():
  button.focus_mode=FOCUS_NONE
  # Keep the full touch target, including for buttons whose icon is the only visible part.
  for state in ["normal","pressed","hover","hover_pressed"]:
   var chosen:bool=state!="normal"
   var shape:=Deck.frame(Color("123640ce") if chosen else Color("0a202a85"),Deck.AQUA if chosen else Color("c8fffc80"),10,4,3,0)
   shape.skew=Vector2(-.16,0)
   shape.border_width_bottom=3 if chosen else 1
   button.add_theme_stylebox_override(state,shape)
  button.add_theme_font_size_override("font_size",17)
  button.add_theme_constant_override("outline_size",3)
  button.add_theme_color_override("font_outline_color",Color("061623ee"))
  button.add_theme_color_override("font_pressed_color",Deck.AQUA)
  button.add_theme_color_override("icon_pressed_color",Deck.AQUA)
 add_child(readout);readout.mouse_filter=MOUSE_FILTER_IGNORE
 readout.set_anchors_and_offsets_preset(PRESET_CENTER)
 readout.offset_left=-180;readout.offset_right=180;readout.offset_top=26;readout.offset_bottom=55
 readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
 readout.add_theme_constant_override("outline_size",4);readout.add_theme_font_size_override("font_size",19)
 home.walker.equipment.used.connect(_used)
 hide()

func available(preview:=false) -> bool:
 return home!=null and home.outside and home.walker.parkour.mode=="" and home.visit_berth()>=0 and home.flight.mode==home.flight.Mode.BERTH and home.walker.can_explore() and not ((home.paused and not preview) or home.computer.visible or home.riding or home.transit_locked or home.editing or home.galley.visible or home.survey.visible or home.mine.active or home.garden.active or home.fishing.phase!=home.fishing.Phase.AWAY)

func cancel_use() -> void:
 cancel_cast()
 held=false;finger_scan="";locked="";progress=0
 if home!=null and slot in [1,3,4,WAND]:
  home.walker.field_aiming=false;home.walker.camera.fov=68

func stow() -> void:
 cancel_use()
 guided_sample=""
 slot=0;last_device=1;bound_visual=null
 if home!=null:
  home.walker.sight.shoulder=Vector2.ZERO
  home.walker.sight.offset_camera(home.walker)
 if home!=null and home.walker.equipment.definition in [Scanner,Pulse,Rod,Prism,Wand]:home.walker.equipment.unequip()
 if home!=null:home.walker.equipment.finish_switch()
 hide()

func swap() -> void:
 # Every field loadout must reach the wand, including a fresh landing.
 if not available():select_slot(0 if slot==WAND else WAND)
 elif slot==3:select_slot(4)
 elif slot==4:select_slot(WAND)
 elif slot==WAND:select_slot(last_device)
 else:select_slot(3)

func cycle(direction:int) -> void:
 select_slot(posmod(slot+direction,ITEMS.size()))

func select_slot(index:int) -> void:
 if index<0 or index>=ITEMS.size():return
 var field:=available()
 if not field and not (index in [0,WAND] and home._on_deck()):return
 cancel_use()
 var walker:ShipWalker=home.walker
 var item=ITEMS[index]
 if item==null:walker.equipment.unequip()
 elif not walker.equipment.equip(IDS[index],item,walker.skeleton,walker.guest_hand):
  home.notify("Tool unavailable on this avatar");return
 walker.sight.shoulder=Vector2(1.12,.3) if field and index==WAND else Vector2(.62 if index in [1,3,4] else 0.,0.)
 walker.sight.offset_camera(walker)
 if index in [1,2]:last_device=index
 if index!=1:guided_sample=""
 slot=index;bound_visual=walker.visual;queue_redraw()
 if index==WAND:tint_wand()
 reaction_left=0.
 for i in slots.size():slots[i].set_pressed_no_signal(i==slot)

func input_event(event:InputEvent) -> bool:
 # Avoid repeated casts from analogue jitter around the trigger dead zone.
 if slot==WAND and event is InputEventJoypadMotion and event.axis==JOY_AXIS_TRIGGER_RIGHT:
  if event.axis_value>.12 and (trigger_latched or event.axis_value<.4):return true
 if event.is_action_released("field_use"):
  trigger_latched=false;held=false
  if charging:release_cast();return true
 if event.is_action_released("field_aim"):home.walker.field_aiming=false
 if not available():
  if home._on_deck() and not home.foot.wheel and not home.foot.ability_held:
   if Activity.wheel(event) or event.is_action_pressed("field_prev") or event.is_action_pressed("field_next") or event.is_action_pressed("field_swap"):
    swap();return true
  return false
 if home.foot.wheel or home.foot.ability_held:return event.is_action("field_aim") or event.is_action("field_use")
 if event is InputEventMouseButton and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED and get_viewport().gui_get_hovered_control()!=null:return false
 if event.is_action("field_aim") and slot in [1,3,4,WAND]:
  home.walker.field_aiming=event.get_action_strength("field_aim")>0.35
  return true
 var scroll:=Activity.wheel(event)
 if scroll:cycle(scroll);return true
 if event.is_action_pressed("field_interact"):
  context_action();return true
 if event.is_action_pressed("field_swap"):
  swap();return true
 if event.is_action_pressed("field_jump") or event.is_action_pressed("field_crouch"):
  return true
 if event.is_action_pressed("field_prev"):cycle(-1);return true
 if event.is_action_pressed("field_next"):cycle(1);return true
 if event.is_action_pressed("field_use") and slot==0:
  if not trigger_latched:trigger_latched=true;home.echoes.melee(false)
  return true
 if event.is_action_pressed("field_use") and slot!=0:
  if not trigger_latched:
   trigger_latched=true;home.walker.equipment.use_item()
  return true
 return false

func context_action() -> void:
 if slot==3 and home._station()=="":reload_pulse()
 else:home._use_nearby()

func _used(_id:String,action:StringName) -> void:
 if not available():return
 match action:
  &"channel":
   var problem:String=home.echoes.moves.blocked(&"channel")
   if not problem.is_empty():home.notify(problem);return
   charging=true;windup=0.;reaction_left=0.;queue_redraw()
  &"scan":held=true
  &"cast":
   if home._station()=="fish":home.fishing.open_shore()
   else:home.notify("Use the rod at a fishing pier")
  &"attack":
   if slot==4:
    var camera:Camera3D=home.walker.camera
    home.echoes.ranged(&"prism",camera.global_position-camera.global_basis.z*18.)
   elif cooldown<=0:fire_pulse()

func reload_pulse() -> void:
 if slot!=3 or pulses==CELL_CAPACITY or recharge>0:return
 recharge=.80
 if home.walker.motion:home.walker.motion.action("Pistol_Reload")

func fire_pulse(charged:=false) -> void:
 if slot!=3 or not available() or cooldown>0 or recharge>0:return
 var cost:=3 if charged else 1
 if pulses<cost:
  reload_pulse();return
 var cam:Camera3D=home.walker.camera
 var centre:=size/2
 var origin:=cam.project_ray_origin(centre)
 var endpoint:=origin+cam.project_ray_normal(centre)*(26 if charged else 18)
 var hit:=obstruction(origin,endpoint)
 if not hit.is_empty():endpoint=hit.position
 if not home.echoes.ranged(&"surge" if charged else &"pulse",endpoint):return
 pulses-=cost
 cooldown=.65 if charged else .34
 if home.hare.is_visible_in_tree() and home.hare.animal.visible and home.walker.global_position.distance_to(home.hare.animal.global_position)<7:
  home.hare.spook()

func obstruction(origin:Vector3,end:Vector3,scan:=false) -> Dictionary:
 var walker:ShipWalker=home.walker
 var query:=PhysicsRayQueryParameters3D.create(origin,end,walker.collision_mask,[walker.get_rid()])
 var space:=walker.get_world_3d().direct_space_state
 var hit:=space.intersect_ray(query)
 while scan and not hit.is_empty() and hit.collider.is_in_group(&"scanner_glass"):
  var excluded:=query.exclude
  excluded.append(hit.rid);query.exclude=excluded
  hit=space.intersect_ray(query)
 return hit

func aim(key:String,at:Vector3,owner:Node3D) -> String:
 var walker:ShipWalker=home.walker
 if walker.global_position.distance_to(at)>RANGE or walker.camera.is_position_behind(at):return ""
 if walker.camera.unproject_position(at).distance_to(size/2)>size.y*0.085:return ""
 var hit:=obstruction(walker.camera.global_position,at,true)
 if not hit.is_empty() and not owner.is_ancestor_of(hit.collider) and at.distance_to(hit.position)>0.18:return ""
 return key

# Local guidance lasts only for the equipped scanner on this shore.
var guided_sample:=""
func local_sample(key:String)->Target:
 if key.is_empty() or not home.outside:return null
 var source=home.mine if key in Catalogue.Mine.ORES else home.garden
 if not source.is_visible_in_tree() or not source.scan_point or source.scan_point.key!=key:return null
 return source.scan_point

func exhausted(key:String)->bool:
 return home.mine.depleted(home.mine.mining_day) if key in Catalogue.Mine.ORES else home.garden.harvested()

func guide_to(key:String):
 if not local_sample(key) or exhausted(key):return
 if slot!=1:select_slot(1)
 if slot==1:guided_sample=key

var nearby:Vector3=Vector3.INF
var nearby_group:=""

func scan_target() -> String:
 nearby=Vector3.INF;nearby_group=""
 var nearest:=24.*24.
 observation="";animal_focus=null
 var best:=""
 var closest:=INF
 var camera:Camera3D=home.walker.camera
 for marker:Target in get_tree().get_nodes_in_group(Target.GROUP):
  if not marker.is_visible_in_tree() or not home.is_ancestor_of(marker):continue
  var at:=marker.global_position
  var distance:float=home.walker.global_position.distance_squared_to(at)
  # One local hint, sharing the reticle pass. The sample stays unidentified
  # until the usual range, sight line and hold checks all succeed.
  if distance<nearest and (marker.key in Catalogue.Mine.ORES or marker.key in Catalogue.Garden.PLANTS) and not known(marker.key):
   nearby=at;nearest=distance
   nearby_group="Ore vein" if marker.key in Catalogue.Mine.ORES else "Flowers"
  if distance>RANGE*RANGE or camera.is_position_behind(at):continue
  var offset:=camera.unproject_position(at).distance_squared_to(size/2)
  if offset<=closest and aim(marker.key,at,marker.surface if marker.surface!=null else marker)!="":
   closest=offset;best=marker.key
   var animal:=marker.get_parent() as WildAnimal
   observation=animal.behavior if animal else marker.observation
   if marker.key in Tracks.SIGNS:
    observation=marker.get_parent().bearing(camera)+" "+observation
   elif animal and animal.has_meta("adult") and animal.behavior in ["Sleeping","Sheltering","Drinking"]:
    observation=("Adult" if animal.get_meta("adult") else "Young")+" · "+animal.behavior
   elif animal and animal.has_meta("adult"):
    observation="Young · protected" if not animal.get_meta("adult") else ("Adult · Aim Pulse" if home.wildlife.ranges and home.wildlife.ranges.herd.find(animal)==1 else "Herd guardian")
   if animal and animal.genes.has("strain"):observation=animal.genes.strain+" · "+observation
   animal_focus=at if animal or not observation.is_empty() else null
 var hare=home.hare
 if not hare.is_visible_in_tree() or not hare.trail.visible:return best
 for mark in hare.tracks.values():
  var at:Vector3=mark.global_position+Vector3.UP*0.05
  if home.walker.global_position.distance_squared_to(at)>RANGE*RANGE or camera.is_position_behind(at):continue
  var offset:=camera.unproject_position(at).distance_squared_to(size/2)
  if offset<=closest and aim(mark.key,at,hare)!="":
   closest=offset;best=mark.key;animal_focus=null;observation=""
 return best

func known(key:String) -> bool:
 var i:int=home.field_camp.Trip.KEYS.find(key)
 if i>=0 and home.field_camp.visible:
  var e:Dictionary=home.flight.avionics.world.expedition
  if e.get("phase")=="field" and int(e.need)&(1<<i):return bool(int(e.samples)&(1<<i))
 if home.hare.tracks.has(key):return home.hare.tracks[key].identified
 if key==home.hare.SKU:return home.store.hare_note!=""
 return home.store.field_scans.has(key) or home.store.observations.has(key)

func record(key:String,region:int=-1) -> void:
 var stock:ShipLayoutStore=home.store
 var track=home.hare.tracks.get(key)
 var identity:="reedhare-prints" if track!=null else key
 if known(identity):
  if track!=null:track.identified=true
  return
 var entry:=Catalogue.entry(identity)
 if entry.is_empty():return
 var index:int=home.field_camp.Trip.KEYS.find(identity)
 var e:Dictionary=home.flight.avionics.world.expedition
 var previous_samples:=int(e.get("samples",0))
 var previous_region:int=stock.field_scans.get(identity,-1)
 if index>=0:
  if not home.field_camp.visible or e.get("phase")!="field" or not (int(e.need)&(1<<index)):return
  if home.walker.global_position.distance_to(home.field_camp.markers[index].global_position)>RANGE:return
  e.samples=previous_samples|(1<<index)
 var previous_port:String=stock.scan_ports.get(identity,"")
 var previous:=stock.last_scan
 stock.last_scan=identity
 if identity==home.hare.SKU:stock.hare_note="seen"
 else:
  var site:int=home.visit_berth()
  var valid_site:bool=site>=0 and site<stock.BERTH_KEYS.size() and site<home.flight.Regions.BERTH_CONTACT.size()
  var sector:int=home.flight.avionics.sector
  if valid_site:sector=home.flight.Regions.CONTACTS[home.flight.Regions.BERTH_CONTACT[site]].sector
  stock.field_scans[identity]=region if region>=0 else sector
  if valid_site and home.outside and sector==stock.field_scans[identity]:
   stock.scan_ports[identity]=stock.BERTH_KEYS[site]
  else:stock.scan_ports.erase(identity)
 if not stock.save(home.rows):
  stock.last_scan=previous
  if previous_port.is_empty():stock.scan_ports.erase(identity)
  else:stock.scan_ports[identity]=previous_port
  if identity==home.hare.SKU:stock.hare_note=""
  elif previous_region>=0:stock.field_scans[identity]=previous_region
  else:stock.field_scans.erase(identity)
  if index>=0:e.samples=previous_samples
  home.notify(stock.error);return
 if track!=null:track.identified=true
 home.sound.cue("ping")
 home.walker.behavior.discover()
 if identity.begins_with("dig-"):
  var site=home.island_trail()
  if site is Dig and identity in site.traces:
   site.sync(stock.field_scans)
   var at:Vector3=site.frame.to_local(home.walker.global_position)
   site.direct(site.stops.crown if site.complete() else site.next_layer(),at)
   home.notify("Fold online  ·  Cross to pier" if site.complete() else site.title)
   return
 if index>=0:home.notify("Sample recorded · "+str(entry[1])+(" · Return to the field desk" if e.samples==e.need else ""))
 elif Catalogue.product(identity)!="":home.notify("Field atlas   ·   "+str(entry[1])+"   →   "+Catalogue.product(identity)+" cartridge")
 else:home.notify("Field atlas   ·   "+str(entry[1]))

# Only advertise reload if the same interaction will not activate a station.
func present_action(station:String) -> bool:
 if home.foot.wheel or home.foot.ability_held:return false
 if slot==1 and locked!="" and (not known(locked) or home.crew.bridge.field.rescan()):
  var caption:="Hold to read tracks" if home.hare.tracks.has(locked) or locked in Tracks.SIGNS else "Hold to scan"
  if known(locked):caption="Hold to scan for crew"
  home.prompts.show_focus("field/scan/"+locked,caption,"tool_primary",true)
  return true
 if slot==3 and not station and hunt.action and not current_warning:
  home.prompts.show_focus("field/hunt",hunt.caption,hunt.action)
  return true
 if slot==3 and station=="" and recharge<=0 and pulses<=3:
  home.prompts.show_focus("field/reload","Reload Pulse","field_interact" if home.prompts.gamepad else "tune_tool")
  return true
 return false

# A bearing appears only while using the scanner or trying to free prey.
# Keep the actual scan reticle clear and never disclose an undiscovered port.
func current_bearing(focused:String)->void:
 if current_mark.is_finite():queue_redraw()
 current_mark=Vector2.INF;current_action="";current_warning=false
 if slot!=1 and slot!=3:return
 var land=home.wildlife.ranges
 if slot==1 and guided_sample!="" and not (land and land.initialized and land.model.migration.fate==land.model.migration.CAUGHT):
  var marker:=local_sample(guided_sample)
  if not marker or exhausted(guided_sample):guided_sample=""
  elif focused.is_empty() or focused==guided_sample:
   if home.walker.global_position.distance_to(marker.global_position)>2.0:
    show_bearing(marker.global_position,guided_sample.capitalize())
   return
 if not land or not land.initialized:
  if slot==1 and focused.is_empty() and nearby.is_finite():show_bearing(nearby,nearby_group)
  return
 var tide=land.model.migration
 current_warning=tide.fate==tide.CAUGHT
 if slot==3 and not current_warning:return
 if focused and not current_warning:return
 var point:Vector3=land.signal_point()
 var patrol=land.model.hunt
 var notice:=""
 if not current_warning and slot==1:
  var sign=land.tracks.nearest
  if patrol.raid and patrol.target in land.model.families.homes and patrol.danger(land.model,patrol.target):
   var nest:Vector3=land.to_global(patrol.path[-1])
   if home.walker.global_position.distance_to(nest)<42.:
    point=nest
    notice="Stand guard" if patrol.time(land.model)<36. else ("Cache raided" if patrol.fed else "Nest safe")
  if notice=="" and sign and sign.visible:
   point=sign.global_position
   notice="Herd tracks" if sign.mark.key=="herd-trail" else "Hunter tracks"
  if not point.is_finite() and land.rhythm.activity()!="":
   var spring:bool=land.rhythm.activity()=="Drinking"
   var site:int=land.rhythm.spring if spring else land.rhythm.bower
   if site>=0:
    point=land.to_global(land.model.points[site]+Vector3.UP)
    notice="Spring" if spring else "Rain bower"
 if not current_warning and nearby.is_finite() and (not point.is_finite() or (notice.is_empty() and home.walker.global_position.distance_squared_to(nearby)<home.walker.global_position.distance_squared_to(point))):
  show_bearing(nearby,nearby_group);return
 if point.is_finite():show_bearing(point,notice,land)

func show_bearing(point:Vector3,notice:String,land=null)->void:
 var cam:Camera3D=home.walker.camera
 var d:float=home.walker.global_position.distance_to(point)
 if d>300.:return
 var relative:=cam.get_camera_transform().affine_inverse()*point
 var dir:=Vector2(relative.x,-relative.y)
 if relative.z>0.:dir=Vector2(-1. if relative.x<0. else 1.,0.)
 current_ahead=relative.z<0. and dir.length()<-relative.z*.085
 if current_ahead or dir.length_squared()<.0001:dir=Vector2.UP
 var radius:=minf(119.,size.y*.21)
 current_mark=size*.5+dir.normalized()*radius
 if current_warning:
  var tide=land.model.migration
  var seconds:=ceili((9-tide.phase())*4.-float(land.model.since))
  if d>17.:
   current_text="Trapped   ·   %d m   ·   %d s"%[roundi(d),seconds]
  else:
   current_action="field_swap" if slot==1 else "tool_primary"
   current_text=("Equip Pulse" if slot==1 else "Cut web")+"   ·   %d s"%seconds
 elif notice:
  if notice=="Stand guard":
   var patrol=land.model.hunt
   current_text=("Guarding" if d<5. else "Guard young · %d m"%roundi(d))+" · %d s"%ceili(36.-patrol.time(land.model))
  else:current_text=notice+"   %d m"%roundi(d)
 else:
  current_text=("Lumi flock" if home.flight.avionics.world.lumi else "Light trail")+"   %d m"%roundi(d)
 queue_redraw()

func draw_current()->void:
 var ink:=Color("ffba80") if current_warning else Color("89ffe0")
 var front:=(current_mark-size*.5).normalized()
 var side:=front.orthogonal()
 var path:=PackedVector2Array([current_mark+side*9.,current_mark+front*6.,current_mark-side*9.])
 if not current_ahead:
  draw_polyline(path,Deck.BG,5.,true);draw_polyline(path,ink,2.,true)
 var font:=ThemeDB.fallback_font
 var width:=font.get_string_size(current_text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
 var label:String=home.prompts.glyph(current_action) if current_action else ""
 var span:=maxf(27.,font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+10.) if label else 0.
 var badge:=span+8. if label else 0.
 var mid:=current_mark+Vector2(0.,29. if front.y>=0 else -29.)
 var at:=(mid+Vector2((badge-width)*.5,6.)).round()
 if current_warning:
  var extent:=Vector2(width+badge+21.,36.)
  draw_style_box(Deck.frame(Color("0a202aeb"),Color(ink,.52),8,3,10),Rect2(mid-extent*.5,extent))
 if label:
  var center:=at-Vector2(8.+span*.5,6.)
  if home.prompts.gamepad:Deck.Icons.pad_button(self,label,center,ink,Deck.BG)
  else:
   draw_style_box(Deck.frame(ink,Deck.BG,6,1,1),Rect2(center-Vector2(span*.5,13),Vector2(span,26)))
   draw_string(font,center+Vector2(-span*.5,5),label,HORIZONTAL_ALIGNMENT_CENTER,span,15,Deck.BG)
 draw_string_outline(font,at,current_text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,5,Deck.BG)
 draw_string(font,at,current_text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)

func tick(delta:float) -> void:
 if recharge>0:
  recharge=maxf(0,recharge-delta)
  if recharge==0:pulses=CELL_CAPACITY
 cooldown=maxf(0,cooldown-delta)
 visible=available()
 if not visible:
  trigger_latched=false;cancel_use();return
 if not is_instance_valid(bound_visual) or bound_visual!=home.walker.visual or ITEMS[slot]!=home.walker.equipment.definition:select_slot(slot)
 previous.visible=not home.prompts.gamepad;following.visible=previous.visible
 previous.text=home.desktop_input.caption(0,12) if home.desktop_input else "Q"
 following.text=home.desktop_input.caption(0,13) if home.desktop_input else "E"
 home.walker.camera.fov=lerpf(home.walker.camera.fov,49.0 if home.walker.field_aiming else 68.0,1-exp(-14.0*delta))
 var key:=scan_target() if slot==1 else ""
 current_bearing(key)
 var icon:=""
 if slot==1:survey_spoor(home.wildlife.ranges)
 var is_track:bool=home.hare.tracks.has(key)
 if slot==3:hunt.cue(home)
 var duration:=TRACK_SECONDS if is_track or key in Tracks.SIGNS else (1.10 if "scanner" in home.flight.avionics.installed else SCAN_SECONDS)
 if key!=locked:locked=key;progress=0
 if finger_scan!="" and (finger_scan!=key or not home.prompts.holding("field/scan/"+key)):
  finger_scan="";held=false
 if key!="" and finger_scan=="" and home.prompts.holding("field/scan/"+key):
  if home.walker.equipment.use_item():finger_scan=key
 if held and key!="" and (not known(key) or home.crew.bridge.field.rescan()):
  if progress==0:home.walker.react("concentrate")
  progress+=delta
  if progress>=duration:
   if not known(key):record(key)
   var team=home.crew.bridge.field
   if known(key) and team.rescan():
    team.record(team.SCAN);home.notify("Crew survey  ·  Scan logged")
   progress=0;held=false
 else:progress=0
 match slot:
  1:
   if key=="":
    var land=home.wildlife.ranges
    if land and land.initialized:
     var r:FieldRhythm=land.rhythm
     icon="rain" if r.rain>.08 else ("moon" if r.day<.18 else "sun")
     readout.text=conditions(r,land.forecast())
    else:readout.text="Aim at an object"
   elif is_track:
    if known(key):readout.text=home.hare.track_reading(home.hare.tracks[key],home.walker.camera)
    elif held:readout.text="Reading tracks   %d%%"%roundi(100*progress/duration)
    else:readout.text=""
   elif key in Tracks.SIGNS and known(key):readout.text=observation
   elif known(key) and (key in Catalogue.Mine.ORES or key in Catalogue.Garden.PLANTS):
    readout.text=str(Catalogue.entry(key)[1])+"  ·  "+("Mine" if key in Catalogue.Mine.ORES else "Pick")+" for "+Catalogue.product(key)
   elif known(key):readout.text=str(Catalogue.entry(key)[1])+" · "+("Recorded" if observation.is_empty() else observation)
   elif held:readout.text="Scanning   %d%%"%roundi(100*progress/duration)
   else:readout.text=""
  3:
   readout.text="Recharging…" if recharge>0 else "%d / %d"%[pulses,CELL_CAPACITY]
   if hunt.caption and not hunt.action and not current_warning:readout.text=hunt.caption
  4:readout.text="Low energy" if home.walker.vitals.energy<5 else ""
  WAND:
   if charging:windup=minf(Spell.MAX_HOLD,windup+delta)
   if reaction_left>0:
    reaction_left=maxf(0.,reaction_left-delta)
    if reaction_left==0.:queue_redraw()
   readout.text=""
   var hint:=""
   if charging:
    var charge:=roundi(windup*100/Spell.MAX_HOLD)
    aim_delay-=delta
    if aim_delay<=0.:
     aim_delay=.1
     var incoming:int=home.echoes.preview_wand(form,affinity(),charge)
     if forecast!=incoming:forecast=incoming;queue_redraw()
    var extent:=Spell.extent(form,charge)
    hint="%.1f %s"%[extent,"s" if form==Spell.Form.LINK else "m"]
    var wand:Node3D=home.walker.equipment.equipped_model()
    if wand and wand.has_method("focus"):wand.focus(windup/Spell.MAX_HOLD)
   else:
    var left:float=home.echoes.moves.cooldowns.get(&"channel",0.)
    hint="%.1f s"%left if left>0 else ("Hold" if home.walker.vitals.mana>=8 else "8 mana")
   if wand_hint!=hint:wand_hint=hint;queue_redraw()
  _:readout.text=""
 var next_reticle:=slot in [1,3,4,WAND]
 var percent:=roundi(100*windup/Spell.MAX_HOLD) if charging else roundi(100*progress/duration)
 if slot==1:home.walker.sight.level=progress/duration
 elif slot==3:home.walker.sight.level=float(pulses)/CELL_CAPACITY
 if icon!=weather_icon or (icon and weather_caption!=readout.text):
  weather_icon=icon;weather_caption=readout.text
  readout.offset_left=-166 if icon else -180
  queue_redraw()
 if next_reticle!=reticle or percent!=display_progress:
  reticle=next_reticle;display_progress=percent;queue_redraw()

static func conditions(r:FieldRhythm,ahead:=0)->String:
 var minutes:=floori(r.hour*60.+.000001)%1440
 var sky:="Rain" if r.rain>.08 else ("Cloudy" if r.cloud>.58 else ("Hot" if r.heat>.67 else "Clear"))
 if ahead>0:sky=("Dry in %d s" if r.rain>.08 else "Rain in %d s")%ahead
 var phase:="Night" if r.day<.18 else ("Day" if r.day>.76 else ("Dawn" if r.hour<12. else "Dusk"))
 return "%02d:%02d   ·   %s   ·   %s"%[minutes/60,minutes%60,phase,sky]

func wand_keys() -> Array:
 var keys:=[]
 for action in ["tune_tool","heavy_tool","tool_primary"]:
  var label:String=home.prompts.glyph(action)
  keys.append({"Middle":"MMB","Mouse 4":"M4","Mouse 5":"M5"}.get(label,label))
 return keys

# A few chevrons on nearby tracks remain visible above the grass. Keep
# the middle of the scanner clear and do not project through a ridge.
var signs:=[]
func survey_spoor(land)->void:
 var had_signs:=not signs.is_empty()
 signs.clear()
 if not land:
  if had_signs:queue_redraw()
  return
 var cam:Camera3D=home.walker.camera
 for k in 2:
  var line:Array=land.tracks.lines[k]
  for sign in line:
   if not sign.visible:continue
   var pos:Vector3=sign.mark.global_position
   var d:=pos.distance_to(home.walker.global_position)
   if d>9. or cam.is_position_behind(pos):continue
   var screen:=cam.unproject_position(pos)
   if screen.distance_to(size*.5)<35. or not Rect2(Vector2.ZERO,size).has_point(screen):continue
   var front:=cam.unproject_position(pos+sign.global_basis.z*.26)-screen
   if front.length_squared()<1. or not obstruction(cam.global_position,pos,true).is_empty():continue
   var ink:=Color("ffd591" if k else "8afada",.88-.6*smoothstep(4.,9.,d))
   var arrow:=front.normalized()*6.
   var side:=arrow.orthogonal()
   var shape:=PackedVector2Array([screen-side,screen+arrow,screen+side])
   signs.append([shape,ink])
 if signs or had_signs:queue_redraw()

func draw_sky()->void:
 var font:=readout.get_theme_font("font")
 var width:=font.get_string_size(readout.text,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
 var at:=size*.5+Vector2(-width*.5-9.,41.)
 for outline in [true,false]:
  var tone:=Deck.BG if outline else (Color("ffde8b") if weather_icon=="sun" else Deck.AQUA)
  var line:=4. if outline else 1.75
  match weather_icon:
   "sun":
    draw_arc(at,4.,0,TAU,20,tone,line,true)
    for j in 8:
     var dir:=Vector2.from_angle(TAU*j/8.)
     draw_line(at+dir*6.,at+dir*9.,tone,line,true)
   "moon":
    draw_arc(at,8.,-.25,4.21,24,tone,line,true)
    draw_arc(at+Vector2(4.,-5.),5.9,.65,3.59,18,tone,line,true)
   "rain":
    for j in [-1,0,1]:
     var p:=at+Vector2(6*j,3*abs(j)-2)
     draw_line(p+Vector2(2.,-5.),p+Vector2(-2.,5.),tone,line,true)

func _draw() -> void:
 if not reticle:return
 if slot==1:
  if weather_icon:draw_sky()
  for sign in signs:
   draw_polyline(sign[0],Color(Deck.BG,sign[1].a),4.,true)
   draw_polyline(sign[0],sign[1],1.8,true)
 if current_mark.is_finite() and slot in [1,3]:draw_current()
 var c:=size/2
 draw_arc(c,12,0,TAU,36,Color("#12282edd"),4,true)
 if slot==WAND:
  var kind:=affinity()
  var ink:Color=Spell.Fields.COLORS[kind]
  var at:=Vector2(c.x,size.y-76)
  var keys:=wand_keys()
  var style:=Deck.frame(Color("0a202ae9"),Color(ink,.46),10,3,1)
  style.skew=Vector2(-.15,0)
  var width_bar:=438 if charging else 372
  draw_style_box(style,Rect2(at-Vector2(width_bar*.5,19),Vector2(width_bar,38)))
  var font:=ThemeDB.fallback_font
  if charging:
   Deck.Icons.pad_button(self,keys[0],at+Vector2(-196,0),ink,Deck.BG)
   draw_string(font,at+Vector2(-177,6),Spell.FORMS[form],HORIZONTAL_ALIGNMENT_LEFT,51,16,Deck.INK)
   Deck.Icons.pad_button(self,keys[1],at+Vector2(-110,0),ink,Deck.BG)
   draw_string(font,at+Vector2(-91,6),"Mix",HORIZONTAL_ALIGNMENT_LEFT,40,16,Deck.INK)
   for i in Spell.ELEMENTS.size():
    var pos:=at+Vector2(-43+i*32,0)
    if i==mix_offset:
     draw_circle(pos,14,Color(ink,.17))
     draw_arc(pos,14,0,TAU,32,ink,1.7,true)
    if i==0:draw_line(pos+Vector2(-6,0),pos+Vector2(6,0),Deck.INK,2,true)
    else:_sigil(pos,(element+i)%Spell.ELEMENTS.size())
   Deck.Icons.pad_button(self,keys[2],at+Vector2(123,0),ink,Deck.BG)
   draw_string(font,at+Vector2(142,6),wand_hint,HORIZONTAL_ALIGNMENT_LEFT,73,16,Deck.INK)
  else:
   var labels:=[Spell.FORMS[form],Spell.ELEMENTS[element],wand_hint]
   for i in 3:
    var key_at:=at+Vector2([-163,-57,89][i],0)
    Deck.Icons.pad_button(self,keys[i],key_at,ink,Deck.BG)
    if i==1:_sigil(key_at+Vector2(30,0),element)
    draw_string(font,key_at+Vector2(46 if i==1 else 20,6),labels[i],HORIZONTAL_ALIGNMENT_LEFT,85,16,Deck.INK)
  if charging or reaction_left>0.:
   var detail:=at+Vector2(0,-40)
   var surface:=charging and forecast>=0 and forecast!=kind
   var shown:=forecast if surface else (kind if charging else reaction)
   var colors:=Spell.Fields.parts(shown)
   var caption:String=("Ground   ·   " if surface else "")+Spell.Fields.NAMES[shown]+"   ·   "+Spell.Fields.NOTES[shown]
   var width:=ceilf(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
   var icons:=34 if colors.y<0 else 76
   var half:=(width+icons+16)*.5
   draw_style_box(style,Rect2(detail-Vector2(half,16),Vector2(half*2,32)))
   var begin:=detail+Vector2(19-half,0)
   _sigil(begin,colors.x)
   if colors.y>=0:
    draw_string(font,begin+Vector2(14,6),"+",HORIZONTAL_ALIGNMENT_LEFT,17,16,Deck.INK)
    _sigil(begin+Vector2(41,0),colors.y)
   draw_string(font,detail+Vector2(icons-half,6),caption,HORIZONTAL_ALIGNMENT_LEFT,width+2,16,Spell.Fields.COLORS[shown])
  draw_arc(c,12,0,TAU,36,ink,1.6,true)
  match form:
   Spell.Form.FLOW:draw_polyline(PackedVector2Array([c+Vector2(-5,3),c+Vector2(0,-4),c+Vector2(5,3)]),ink,2,true)
   Spell.Form.LINK:
    for dir in [-1,1]:draw_arc(c+Vector2(3*dir,0),4,0,TAU,16,ink,1.6,true)
   Spell.Form.RING:draw_arc(c,6,0,TAU,24,ink,1.6,true)
 else:draw_arc(c,12,0,TAU,36,Color("#d4e4d7"),1.4,true)
 if display_progress>0:draw_arc(c,16,-PI/2,-PI/2+TAU*display_progress/100,48,Color("#75edce"),3,true)

func _sigil(p:Vector2,kind:int) -> void:
 var ink:Color=Spell.Fields.COLORS[kind]
 match kind:
  Spell.Element.FROST:
   for i in 6:
    var axis:=Vector2.UP.rotated(i*TAU/6)
    draw_line(p,p+axis*10,ink,1.7,true)
    draw_line(p+axis*5,p+axis*7+axis.orthogonal()*2,ink,1.5,true)
  Spell.Element.ARC:
   draw_colored_polygon(PackedVector2Array([p+Vector2(5,-10),p+Vector2(-7,1),p+Vector2(-1,1),p+Vector2(-4,10),p+Vector2(7,-2),p+Vector2(2,-2)]),ink)
  Spell.Element.FIRE:
   draw_colored_polygon(PackedVector2Array([p+Vector2(-7,3),p+Vector2(-5,-4),p+Vector2(-2,-1),p+Vector2(1,-10),p+Vector2(7,1),p+Vector2(6,6),p+Vector2(0,10),p+Vector2(-5,7)]),ink)
   draw_circle(p+Vector2(0,4),3,Deck.BG)
  Spell.Element.WIND:
   for i in 2:
    var q:=p+Vector2(1+4*i,-4+i*8)
    draw_arc(q,3,-PI,PI/2,16,ink,1.8,true)
    draw_line(q+Vector2(0,3),q+Vector2(-10,3),ink,1.8,true)
  Spell.Element.GROWTH:
   draw_colored_polygon(PackedVector2Array([p+Vector2(-6,5),p+Vector2(-6,-2),p+Vector2(-2,-6),p+Vector2(8,-9),p+Vector2(6,1),p+Vector2(2,5)]),ink)
   draw_line(p+Vector2(-8,9),p+Vector2(-3,3),ink,2,true)
   draw_line(p+Vector2(-5,5),p+Vector2(4,-5),Deck.BG,1.6,true)
