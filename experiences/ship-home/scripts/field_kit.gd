# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
const Traits = preload("res://scripts/pilot_traits/effects.gd")
const Activity=preload("res://scripts/activity_controls.gd")
const Deck=preload("res://addons/avatar/deck_ui.gd")
const Channel=preload("res://scripts/field_channel.gd")
const Shore=preload("shore_text.gd")
const Outfit=preload("school_suit/outfit.gd")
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
const FieldOrders=preload("expedition_duty/orders.gd")
const WildAnimal=preload("res://addons/avatar/fauna/animal.gd")
const RANGE=6.0
const Tracks=preload("field_tracks.gd")
var hunt:=preload("field_hunt.gd").new()
var works:=preload("harbour_works/survey.gd").new()
var home
var slot:=0
var last_device:=1
var bound_visual:Node3D
var badge:=Button.new()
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
 if slot!=WAND or not _equipped():return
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
 if slot!=WAND or not _equipped():cancel_cast();return
 if home.study.release_cast():cancel_cast();return
 var charge:=roundi(windup*100/Spell.MAX_HOLD)
 var kind:=affinity()
 cancel_cast()
 if slot!=WAND or not available() or home.foot.wheel or home.foot.ability_held:return
 home.echoes.cast_wand(form,kind,charge)


func configure(scene:Node,layer:CanvasLayer) -> void:
 home=scene;home.prompts.device_changed.connect(queue_redraw);layer.add_child(self);set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 mouse_filter=MOUSE_FILTER_IGNORE
 badge.focus_mode=FOCUS_NONE;badge.mouse_filter=MOUSE_FILTER_IGNORE
 add_child(badge)
 badge.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT)
 badge.offset_left=-172;badge.offset_right=-110;badge.offset_top=-137;badge.offset_bottom=-75
 badge.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
 badge.icon=ICONS[0]
 badge.add_theme_stylebox_override("normal",Deck.frame(Color("081f30ed"),Color("77e1dc"),0,0,28,2))
 add_child(readout);readout.mouse_filter=MOUSE_FILTER_IGNORE
 if home.desktop_input:Shore.L.apply_font(readout)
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
 slot=0;last_device=1;bound_visual=null;badge.icon=ICONS[0]
 if home!=null:
  home.walker.sight.shoulder=Vector2.ZERO
  home.walker.sight.offset_camera(home.walker)
 if home!=null and home.walker.equipment.definition in [Scanner,Pulse,Rod,Prism,Wand]:home.walker.equipment.unequip()
 if home!=null:home.walker.equipment.finish_switch()
 hide()

func has_wand() -> bool:
 return is_instance_valid(home) and home.get(&"study")!=null and home.study.wand_available()

# The SDK uses one model ID per kind. Resolve the carried instance again
# on use: storing an item or ending a loan can precede the next physics tick.
func tool_id(index:int) -> String:
 if index<=0 or index>=ITEMS.size() or not is_instance_valid(home):return ""
 if index==WAND:return IDS[index] if has_wand() else ""
 var day=home.get(&"day")
 var p=day.pilot if day else null
 if not p:
  # Standalone shores without a campaign still use the original field kit.
  return IDS[index] if home.store.pilot==null and home.store.writable else ""
 if not day.ready() or p!=home.store.pilot or p.profile!=home.profile:return ""
 if home.walker.avatar_owner not in ["",p.profile]:return ""
 var gear=p.gear
 if gear.in_range():
  # Only the court scanner is presented by the SDK. The range owns its
  # weapons, ammunition and hand transitions, even for Pulse and Prism.
  if index!=1:return ""
  var loan:Dictionary=gear.current()
  if loan.get("sku")=="scanner" and loan.source=="loan" and loan.condition>0:return loan.id
  return ""
 var sku:String=IDS[index].trim_prefix("ship-field-")
 var id:String=gear.first(sku)
 if id=="":return ""
 if index in [1,2]:
  return id if gear.item(id).condition>0 else Outfit.personal(gear,IDS[index])
 # A purchased weapon in hand can share a model with a different
 # instance on the belt. Leave the fighter's chosen copy in place.
 if gear.hand()!=id and gear.hand()!="hands":
  var current:Dictionary=gear.current()
  if current.get("sku")==sku:return current.id
 return id

func can_select(index:int) -> bool:
 return index==0 or tool_id(index)!=""

func quick_names() -> Array[String]:
 var names:Array[String]=[]
 for i in NAMES.size():
  if can_select(i):names.append(NAMES[i])
 return names

func _matches_slot() -> bool:
 var w=home.walker
 return bound_visual==w.visual and w.equipment.definition==ITEMS[slot] and w.equipment.instance_id==IDS[slot]

func _equipped() -> bool:
 return slot>0 and can_select(slot) and _matches_slot()

func swap() -> void:
 if not available():
  if has_wand():select_slot(0 if slot==WAND else WAND)
  return
 var order:=[3,4,WAND,last_device,3-last_device]
 var start:=order.find(slot)+1 if slot in [3,4,WAND] else 0
 for step in order.size():
  var target:int=order[(start+step)%order.size()]
  if target!=slot and can_select(target):
   select_slot(target);return
 select_slot(0)

func cycle(direction:int) -> void:
 for step in range(1,ITEMS.size()):
  var target:=posmod(slot+step*signi(direction),ITEMS.size())
  if can_select(target):
   select_slot(target);return

func select_slot(index:int) -> void:
 if not can_select(index):return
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
 badge.icon=ICONS[slot]

func badge_press(event:InputEvent)->bool:
 if not badge.is_visible_in_tree() or not home.foot.available():return false
 var touch:=event is InputEventScreenTouch
 if not touch and not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED):return false
 if not event.pressed or not badge.get_global_rect().has_point(event.position):return false
 home.foot.open_gear(-1)
 if touch:home.foot.touch_id=event.index
 return true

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
  if not trigger_latched and _equipped():
   trigger_latched=true;home.walker.equipment.use_item()
  return true
 return false

func context_action() -> void:
 if slot==3 and home._station()=="":reload_pulse()
 else:home._use_nearby()

func _used(id:String,action:StringName) -> void:
 if not available() or not _equipped() or id!=IDS[slot] or action!=ITEMS[slot].action:return
 match action:
  &"channel":
   var problem:String=home.echoes.moves.blocked(&"channel")
   if not problem.is_empty():home.notify(Channel.blocked(problem,&"channel",home.echoes.moves));return
   charging=true;windup=0.;reaction_left=0.;queue_redraw()
  &"scan":held=true
  &"cast":
   if home._station()=="fish":home.fishing.open_shore()
   else:home.notify(Shore.t(home,"Use the rod at a fishing pier"))
  &"attack":
   if slot==4:
    var camera:Camera3D=home.walker.camera
    home.echoes.ranged(&"prism",camera.global_position-camera.global_basis.z*18.)
   elif cooldown<=0:fire_pulse()

func reload_pulse() -> void:
 if home.weapons.managed():return
 if slot!=3 or not _equipped() or pulses==CELL_CAPACITY or recharge>0:return
 recharge=.80
 if home.walker.motion:home.walker.motion.action("Pistol_Reload")

func fire_pulse(charged:=false) -> void:
 if home.weapons.managed():return
 if slot!=3 or not available() or not _equipped() or cooldown>0 or recharge>0:return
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
 if not can_select(1) or not local_sample(key) or exhausted(key):return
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
   nearby_group=Shore.t(home,"Ore vein") if marker.key in Catalogue.Mine.ORES else Shore.t(home,"Flowers","mission")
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
    if not animal.get_meta("adult"):observation="Young · protected"
    elif home.wildlife.ranges and home.wildlife.ranges.herd.find(animal)==1:
     if can_select(3):observation="Adult · Aim Pulse"
    else:observation="Herd guardian"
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
 # Flight instruments supply their sector. A campaign reading on foot
 # must still have the scanner when the hold completes.
 if region<0 and home.get(&"day") and (home.day.pilot or home.store.pilot) and (slot!=1 or not _equipped()):return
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
 var deed = preload("pilot_deeds/deeds.gd").watch(home,"scan",key)
 var previous_samples:=int(e.get("samples",0))
 var previous_region:int=stock.field_scans.get(identity,-1)
 if index>=0 and not FieldOrders.reading(home,index):return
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
 if not deed.save():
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
   home.notify(Shore.L.t("The fold is open. You can cross back to the pier.","relic") if site.complete() else site.title)
   return
 var label:=scan_name(entry[1])
 if index>=0 and e.has("duty"):
  home.field_camp.sync(home)
  home.notify(FieldOrders.Copy.hint(e))
 elif index>=0:home.notify(Shore.t(home,"Sample recorded · %s")%label+(" · "+Shore.t(home,"Return to the field desk") if e.samples==e.need else ""))
 elif Catalogue.product(identity)!="":
  var cartridge:=Shore.t(home,"%s cartridge","voyage")%Shore.product(home,Catalogue.product(identity))
  home.notify(Shore.t(home,"Library   ·   %s")%label+"   →   "+cartridge)
 else:home.notify(Shore.t(home,"Library   ·   %s")%label)

func scan_name(source:String)->String:
 return Shore.t(home,Shore.t(home,source,"goods"))

# Only advertise reload if the same interaction will not activate a station.
func present_action(station:String) -> bool:
 if home.foot.wheel or home.foot.ability_held:return false
 if home.study.prompt(station):return true
 if works.prompt(self):return true
 if slot==1 and locked!="" and (not known(locked) or home.crew.bridge.field.rescan()):
  var caption:="Hold to read tracks" if home.hare.tracks.has(locked) or locked in Tracks.SIGNS or locked in ["field-search/boot","field-search/animal"] else "Hold to scan"
  if known(locked):caption="Hold to scan for crew"
  home.prompts.show_focus("field/scan/"+locked,Shore.t(home,caption),"tool_primary",true)
  return true
 if slot==3 and not station and hunt.action and not current_warning:
  home.prompts.show_focus("field/hunt",hunt.caption,hunt.action)
  return true
 if slot==3 and station=="" and recharge<=0 and pulses<=3:
  home.prompts.show_focus("field/reload",Channel.t("Reload Pulse"),"field_interact" if home.prompts.gamepad else "tune_tool")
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
    show_bearing(marker.global_position,scan_name(guided_sample.capitalize()))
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
  if d>17. or (slot==1 and not can_select(3)):
   current_text=Shore.t(home,"Caught in a web · %d m · %d s")%[roundi(d),seconds]
  else:
   current_action="field_swap" if slot==1 else "tool_primary"
   current_text=Shore.t(home,"Draw Pulse · %d s" if slot==1 else "Cut the web · %d s")%seconds
 elif notice:
  if notice=="Stand guard":
   var patrol=land.model.hunt
   var seconds:=ceili(36.-patrol.time(land.model))
   current_text=Shore.t(home,"On watch · %d s")%seconds if d<5. else Shore.t(home,"Guard the young · %d m · %d s")%[roundi(d),seconds]
  else:
   var domain:="field-catalogue" if notice in ["Herd tracks","Rain bower"] else ("grass-journal" if notice=="Spring" else "shore")
   current_text=Shore.t(home,notice,domain)+"   "+Shore.t(home,"%d m","mission")%roundi(d)
 elif land and land.flock.members.is_empty() and not current_ahead and not home.walker.field_aiming:
  # Outside the flock's own draw range, leave a bearing until the player
  # looks that way or aims. A task, scan or rescue always takes priority.
  current_text=""
 else:
  current_text=Shore.t(home,"Lumi flock" if home.flight.avionics.world.lumi else "Light trail")+"   "+Shore.t(home,"%d m","mission")%roundi(d)
 queue_redraw()

# Keep the bearing arrow on its true azimuth. Only the caption yields
# to the reticle, scan percentage and weather line on small screens.
static func caption_center(mark:Vector2,front:Vector2,extent:Vector2,screen:Vector2,reading:Rect2)->Vector2:
 var mid:=mark+Vector2(0.,29. if front.y>=0 else -29.)
 var edge:=extent*.5
 mid.x=clampf(mid.x,edge.x+6.,screen.x-edge.x-6.)
 if reading.has_area() and Rect2(mid-edge,extent).intersects(reading.grow(5.)):
  var below:=reading.end.y+edge.y+6.
  var above:=minf(reading.position.y,screen.y*.5-16.)-edge.y-6.
  mid.y=below if front.y>0. and below+edge.y<screen.y-64. else above
 return mid

func draw_current()->void:
 var ink:=Color("ffba80") if current_warning else Color("89ffe0")
 var front:=(current_mark-size*.5).normalized()
 var side:=front.orthogonal()
 var path:=PackedVector2Array([current_mark+side*9.,current_mark+front*6.,current_mark-side*9.])
 if not current_ahead:
  draw_polyline(path,Deck.BG,5.,true);draw_polyline(path,ink,2.,true)
 if current_text.is_empty():return
 var font:=Shore.L.font_for(Shore.L.current()) if home.desktop_input else ThemeDB.fallback_font
 var width:=font.get_string_size(current_text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
 var label:String=home.prompts.glyph(current_action) if current_action else ""
 var span:=maxf(27.,font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+10.) if label else 0.
 var badge:=span+8. if label else 0.
 var extent:=Vector2(width+badge+21.,36.)
 var reading:=readout.get_rect() if readout.visible and not readout.text.is_empty() else Rect2()
 var mid:=caption_center(current_mark,front,extent,size,reading)
 var at:=(mid+Vector2((badge-width)*.5,6.)).round()
 if current_warning:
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
 if not can_select(slot):stow()
 if recharge>0:
  recharge=maxf(0,recharge-delta)
  if recharge==0:pulses=CELL_CAPACITY
 cooldown=maxf(0,cooldown-delta)
 var field:=available()
 visible=field or (slot==WAND and home._on_deck())
 badge.visible=visible and not home.foot.wheel and not home.foot.ability_held
 if not field:
  readout.hide();reticle=false;trigger_latched=false;cancel_use();return
 if not is_instance_valid(bound_visual) or not _matches_slot():
  select_slot(slot)
  if slot>0 and not _matches_slot():stow()
 if home.foot.wheel:
  readout.hide();reticle=false;queue_redraw();return
 readout.show()
 home.walker.camera.fov=lerpf(home.walker.camera.fov,49.0 if home.walker.field_aiming else 68.0,1-exp(-14.0*delta))
 if home.study.scanner(delta):return
 var key:=scan_target() if slot==1 else ""
 current_bearing(key)
 if works.scan(self,delta,key):return
 if slot==1 and home.get(&"search_scene"):key=home.search_scene.scan_key(self,key)
 var icon:=""
 if slot==1:survey_spoor(home.wildlife.ranges)
 var is_track:bool=home.hare.tracks.has(key)
 if slot==3:hunt.cue(home)
 var duration:=TRACK_SECONDS if is_track or key in Tracks.SIGNS or key in ["field-search/boot","field-search/animal"] else (1.10 if "scanner" in home.flight.avionics.installed else SCAN_SECONDS)
 if key!=locked:locked=key;progress=0
 if finger_scan!="" and (finger_scan!=key or not home.prompts.holding("field/scan/"+key)):
  finger_scan="";held=false
 if key!="" and finger_scan=="" and home.prompts.holding("field/scan/"+key):
  if home.walker.equipment.use_item():finger_scan=key
 if held and key!="" and (not known(key) or home.crew.bridge.field.rescan()):
  if progress==0:home.walker.react("concentrate")
  progress+=delta
  if progress>=duration:
   if key.begins_with("field-search/"):
    home.search_scene.finish_scan(self,key)
   else:
    if not known(key):record(key)
    if key in ["rain-bower","herd-spring"] and home.get(&"search_scene"):
     home.search_scene.finish_scan(self,key)
    var team=home.crew.bridge.field
    if known(key) and team.rescan():
     team.record(team.SCAN);home.notify(Shore.t(home,"Crew survey  ·  Scan logged"))
   progress=0;held=false
 else:progress=0
 match slot:
  1:
   if key=="":
    var land=home.wildlife.ranges
    if land and land.initialized:
     var r:FieldRhythm=land.rhythm
     icon="rain" if r.rain>.08 else ("moon" if r.day<.18 else "sun")
     readout.text=conditions(r,land.forecast(),home)
    else:readout.text=Shore.t(home,"Aim at an object")
   elif is_track:
    if known(key):readout.text=home.hare.track_reading(home.hare.tracks[key],home.walker.camera)
    elif held:readout.text=Shore.t(home,"Reading tracks   %d%%")%roundi(100*progress/duration)
    else:readout.text=""
   elif key in Tracks.SIGNS and known(key):readout.text=observation
   elif known(key) and (key in Catalogue.Mine.ORES or key in Catalogue.Garden.PLANTS):
    var recipe:="Mine for %s" if key in Catalogue.Mine.ORES else "Pick for %s"
    readout.text=scan_name(Catalogue.entry(key)[1])+"  ·  "+Shore.t(home,recipe)%Shore.product(home,Catalogue.product(key))
   elif known(key):readout.text=scan_name(Catalogue.entry(key)[1])+" · "+(Shore.t(home,"Recorded") if observation.is_empty() else observation)
   elif held:readout.text=Shore.t(home,"Scanning   %d%%")%roundi(100*progress/duration)
   else:readout.text=""
  3:
   readout.text="Recharging…" if recharge>0 else "%d / %d"%[pulses,CELL_CAPACITY]
   if hunt.caption and not hunt.action and not current_warning:readout.text=hunt.caption
  4:readout.text="Low energy" if home.walker.vitals.energy<5 else ""
  WAND:
   if charging:
    var held_dt:=Traits.inverse(Traits.current(home),"magic","form_drain",delta) if form==Spell.Form.LINK else delta
    windup=minf(Spell.MAX_HOLD,windup+held_dt)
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
    hint=Channel.gauge(true,form,extent,0.,0.)
    var wand:Node3D=home.walker.equipment.equipped_model()
    if wand and wand.has_method("focus"):wand.focus(windup/Spell.MAX_HOLD)
   else:
    var left:float=home.echoes.moves.cooldowns.get(&"channel",0.)
    hint=Channel.gauge(false,form,0.,left,home.walker.vitals.mana)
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

static func conditions(r:FieldRhythm,ahead:=0,ship=null)->String:
 var minutes:=floori(r.hour*60.+.000001)%1440
 var sky:="Rain" if r.rain>.08 else ("Cloudy" if r.cloud>.58 else ("Hot" if r.heat>.67 else "Clear"))
 if ahead>0:sky=Shore.t(ship,"Dry in %d s" if r.rain>.08 else "Rain in %d s")%ahead
 else:sky=Shore.t(ship,sky)
 var phase:="Night" if r.day<.18 else ("Day" if r.day>.76 else ("Dawn" if r.hour<12. else "Dusk"))
 return "%02d:%02d   ·   %s   ·   %s"%[minutes/60,minutes%60,Shore.t(ship,phase),sky]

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
 var track_range:=Traits.inverse(Traits.current(home),"biology","track_threshold",9.)
 for k in 2:
  var line:Array=land.tracks.lines[k]
  for sign in line:
   if not sign.visible:continue
   var pos:Vector3=sign.mark.global_position
   var d:=pos.distance_to(home.walker.global_position)
   if d>track_range or cam.is_position_behind(pos):continue
   var screen:=cam.unproject_position(pos)
   if screen.distance_to(size*.5)<35. or not Rect2(Vector2.ZERO,size).has_point(screen):continue
   var front:=cam.unproject_position(pos+sign.global_basis.z*.26)-screen
   if front.length_squared()<1. or not obstruction(cam.global_position,pos,true).is_empty():continue
   var ink:=Color("ffd591" if k else "8afada",.88-.6*smoothstep(4.,track_range,d))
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
  var font:=Shore.L.font_for(Shore.L.current())
  var labels:=[Channel.form_name(form),Channel.t("Mix") if charging else Channel.element(element),wand_hint]
  var slots:=Channel.columns(font,labels,charging)
  var width_bar:=slots.x+slots.y+slots.z+16.
  draw_style_box(style,Rect2(at-Vector2(width_bar*.5,19),Vector2(width_bar,38)))
  var edge:=at+Vector2(8.-width_bar*.5,0)
  for i in 3:
   var key_at:=edge+Vector2(13,0)
   Deck.Icons.pad_button(self,keys[i],key_at,ink,Deck.BG)
   var single:=i==1 and not charging
   if single:_sigil(key_at+Vector2(31,0),element)
   draw_string(font,key_at+Vector2(48 if single else 21,6),labels[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16,Deck.INK)
   edge.x+=slots[i]
   if i!=1 or not charging:continue
   for j in Spell.ELEMENTS.size():
    var pos:=edge+Vector2(-152+j*32,0)
    if j==mix_offset:
     draw_circle(pos,14,Color(ink,.17))
     draw_arc(pos,14,0,TAU,32,ink,1.7,true)
    if j==0:draw_line(pos+Vector2(-6,0),pos+Vector2(6,0),Deck.INK,2,true)
    else:_sigil(pos,(element+j)%Spell.ELEMENTS.size())
  if charging or reaction_left>0.:
   var detail:=at+Vector2(0,-40)
   var surface:=charging and forecast>=0 and forecast!=kind
   var shown:=forecast if surface else (kind if charging else reaction)
   var colors:=Spell.Fields.parts(shown)
   var caption:=Channel.caption(shown,surface)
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
