# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The pilot sees local words and the physical shortcut. Keep all action IDs,
## rejection strings and sector names used by the simulation unchanged.
const L=preload("game_language.gd")
const Deck=preload("deck_labels.gd")

static func t(source:String)->String:
 if source in ["Stow hardpoints","Recover the spacewalker first","Recover the fighter first","Power thrusters in Engineering","Request pad","Cancel landing","Landing options","Approach within 850 m"]:
  return L.t(source,"landing")
 if source in ["Launch first","Launch Kite"]:return Deck.t(source)
 return L.t(source,"helm")

static func stand(h)->String:
 if h.prompts and h.prompts.gamepad:return t("Hold %s to stand")%h._pilot_button(JOY_BUTTON_A)
 if h.prompts and h.prompts.touch:return ""
 return "Esc  "+t("Stand")

static func feedback(source:String)->String:
 if L.current()=="en":return source
 for prefix:String in ["Shifting","Arrived","Course plotted","Target locked","Tracking"]:
  if source.begins_with(prefix+" · "):return t(prefix)+source.substr(prefix.length())
 if source.begins_with("At ") and source.ends_with(" · holding above the pad"):
  return t("At %s · holding above the pad")%source.trim_prefix("At ").trim_suffix(" · holding above the pad")
 if source.begins_with("Holding position  ·  "):return t("Holding position  ·  %s")%source.trim_prefix("Holding position  ·  ")
 if source.begins_with("Thrusters only · "):return t("Thrusters only · %s")%source.trim_prefix("Thrusters only · ")
 if source.begins_with("Autopilot · "):return t("Autopilot")+source.trim_prefix("Autopilot")
 if source.begins_with("Refuel · need "):return t("Refuel · need %d")%source.get_slice(" ",3).to_int()
 if source.begins_with("Drive cooling  ·  "):return t("Drive cooling")+source.trim_prefix("Drive cooling")
 if source.begins_with("Fit below deck · ") or source.contains(" module offline · Fit at "):
  var names:=PackedStringArray()
  for id in Deck.Slots.POWER:
   if source.contains(Deck.Slots.NAMES[id]):names.append(Deck.name_for(id))
  if names:return t("Fit below deck · %s")%", ".join(names)
 return t(source)

static func blocked(h,reason:String)->String:
 var action:=""
 match reason:
  "Stow hardpoints","Deploy hardpoints":action="arms"
  "Power thrusters","Power shift drive","Power emitter bank","Power comms","Power sensors","Power thrusters in Engineering":action="systems"
  "Disengage cruise","Exit cruise":action="cruise"
  "Cancel shift charge":action="jump"
  "Plot a route first":action="chart"
 var label:=feedback(reason)
 if action.is_empty():return label
 var key:String=h.shortcut(action)
 return key+"  "+label if key!="" else label

static func departure(h)->String:
 var f=h.f
 var reason:String=f.launch_blocker()
 var preflight:bool=reason!="" and not f.avionics.world.devices.missing_power().is_empty() and not f.get_parent().crew.bridge.guest
 var instruction:=blocked(h,reason) if reason!="" else t("Launch")
 if reason=="" or preflight:instruction=h.shortcut("land")+"  "+instruction
 var exit_key:=stand(h)
 return exit_key+"    ·    "+instruction if exit_key!="" else instruction

static func drive(h,jump:bool)->String:
 var a=h.a
 var action:="jump" if jump else "cruise"
 var key:String=h.shortcut(action)
 var reason:String=a.blocker(action)
 if not reason.is_empty():return blocked(h,reason)
 if jump:
  return key+"  "+t("Cancel charge" if a.charge>0 else "Jump")
 if a.cruise:return key+"  "+t("Exit cruise")
 # The assisted glass also calls drive() directly, alongside its autopilot
 # button. Keep the actual toggle available, but don't advise re-engaging
 # on short final, even outside radio range.
 var f=h.f
 if f.mode==f.Mode.FLYING and a.route<0 and f.autopilot.mark_sector!=a.sector and a.target==f.Regions.BERTH_CONTACT[f.destination] and a.CATALOG[a.target].sector==a.sector:
  var delta:Vector3=f.landing_point(f.destination)-f.location
  var span:=delta.slide(Vector3.UP).length()
  if span<f.Regions.CRUISE_BRAKE_AT*2.0 and absf(delta.y)<=f.Regions.CRUISE_BRAKE_AT:
   if f.velocity.length()>f.Regions.NORMAL_SPEED+1.0:return t("Slow to %d m/s")%roundi(f.Regions.NORMAL_SPEED)
   if not f.guiding_to_pad():return t("Approach within 850 m")
   return f.pad_step()
 return key+"  "+t("Engage cruise")

static func charging(a)->String:
 return t("Charging %d%%")%clampi(floori(a.charge*100./a.SHIFT_CHARGE_SECONDS),0,99)
