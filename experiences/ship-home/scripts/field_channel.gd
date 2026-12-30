# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Names here are display strings only. Combat and the network use the
## unchanged indices in the SDK. Keep Nevi's names for the five elements.
const L=preload("game_language.gd")
const Spell=preload("res://addons/avatar/items/spell_motion.gd")
const Combat=preload("res://addons/avatar/character_combat.gd")
const COST:=int(Combat.MOVES.channel.mana)

static func t(source:String)->String:
 return L.t(source,"field-channel")

static func form_name(index:int)->String:
 return t("Ring" if index==Spell.Form.RING else Spell.FORMS[index])

static func element(kind:int)->String:
 var key:String=Spell.Fields.NAMES[kind]
 if kind<Spell.ELEMENTS.size():return L.t(key,"school-range")
 if kind==Spell.Element.POLLEN:return L.t(key,"goods")
 return t(key)

static func caption(kind:int,surface:bool)->String:
 var prefix:=t("Ground")+"  ·  " if surface else ""
 return prefix+element(kind)+"  ·  "+t(Spell.Fields.NOTES[kind])

static func gauge(holding:bool,form:int,extent:float,delay:float,mana:float)->String:
 if holding:return t("%.1f s" if form==Spell.Form.LINK else "%.1f m")%extent
 if delay>0.:return t("%.1f s")%delay
 return t("Hold") if mana>=COST else t("%d mana")%COST

static func blocked(problem:String,move:StringName,moves)->String:
 if problem=="Unavailable":return L.t(problem,"kit-folio")
 if problem=="Recovering":return t(problem)
 if problem.begins_with("Ready in "):return t("Ready in %.1f s")%moves.cooldowns.get(move,0.)
 if problem.begins_with("Need ") and Combat.MOVES.has(move):
  var spec:Dictionary=Combat.MOVES[move]
  if problem.ends_with(" mana") and spec.has("mana"):return t("Need %d mana")%spec.mana
  if problem.ends_with(" energy") and spec.has("energy"):return t("Need %d energy")%spec.energy
 return problem

# Width per action includes its pad icon, label and gutter. When charging
# the middle action also owns the five elemental glyphs.
static func columns(font:Font,labels:Array,charging:bool)->Vector3:
 var widths:=Vector3.ZERO
 for i in 3:
  var space:=ceilf(font.get_string_size(labels[i],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)
  widths[i]=45.+space
 widths.y+=166. if charging else 27.
 # Keep the right key still as the charge or the cooldown changes.
 widths.z=maxf(widths.z,130.)
 return widths
