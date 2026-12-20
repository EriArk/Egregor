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
 return key+"  "+t("Exit cruise" if a.cruise else "Engage cruise")

static func charging(a)->String:
 return t("Charging %d%%")%clampi(floori(a.charge*100./a.SHIFT_CHARGE_SECONDS),0,99)
