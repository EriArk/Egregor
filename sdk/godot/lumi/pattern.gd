# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Lumi retain their features while changing jobs. Slots are selected by
## name, so adding an accessory never changes a previously issued face.
## Each index is relative to its own lineage or trade, e.g. a short Astra
## fin, a six-rib Mare fan or a braided Lumen lure belong in the same slot.
const SIZES := {
 "crest":3, "fin":3, "eyes":3, "marks":3, "pigment":3,
 "cut":3, "gear":3, "trousers":2, "footwear":3,
 "palette":4, "fitting":3, "mantle":3, "carriage":4,
}
const PORTRAITS := [["Miri","wake"],["Seli","foam"],["Taro","reed"]]

static func pick(key:String,slot:String)->int:
 # Avalanche unsigned low bits as well. Sequential route ids should not
 # produce the same pairings of a cap, sleeves, and boot style.
 var v:=("lumi.1/"+slot+"/"+key).hash()&0x7fffffff
 v=((v^(v>>16))*0x45d9f3b)&0x7fffffff
 v=((v^(v>>16))*0x45d9f3b)&0x7fffffff
 return (v^(v>>16))%SIZES[slot]

static func assemble(branch:int,key:String,requested:Dictionary={})->Dictionary:
 if branch<0 or branch>=PORTRAITS.size():return {}
 for slot in requested:
  var value=requested[slot]
  if not SIZES.has(slot) or typeof(value)!=TYPE_INT or value<0 or value>=SIZES[slot]:return {}
 # The three harbour merchants and their study portraits are art-directed
 # instances of these very same parts. A caller can also pin any one part.
 var original:bool=key.is_empty() or key in PORTRAITS[branch]
 var parts:={}
 for slot in SIZES:
  parts[slot]=requested.get(slot,0 if original else pick(key,slot))
 parts.make_read_only()
 return parts
