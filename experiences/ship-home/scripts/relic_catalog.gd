# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Append only. Surface geography, freight ports and passenger lines stay separate.
const SITES:=[
 {"key":"meridian-engine","name":"Meridian Engine","sector":0,"p":Vector3(7300,46,5700),"decks":4,"style":"orrery"},
 {"key":"inverted-archive","name":"Inverted Archive","sector":1,"p":Vector3(-11300,-130,3800),"decks":5,"style":"archive"}]
const REVISION:=1

static func contacts(first:int) -> Array:
 var out:=[]
 for spec in SITES:
  var entry:Dictionary=spec.duplicate()
  entry.merge({"kind":"relic","site":first+out.size()})
  out.append(entry)
 return out

static func keys() -> Array:
 return SITES.map(func(spec):return spec.key)

static func valid(records:Variant) -> bool:
 if not records is Dictionary:return false
 for key in records:
  var index:=keys().find(key)
  if index<0:return false
  var row:Variant=records[key]
  if not row is Dictionary or row.get("revision")!=REVISION:return false
  var links:Variant=row.get("links")
  if typeof(links) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(links) or links<0 or links>2*SITES[index].decks-1 or links!=int(links):return false
 return true
