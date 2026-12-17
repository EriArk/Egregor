# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A species has a stable catalogue key. A brood belongs to one habitat.
## Never advance the gameplay random stream when changing a visual trait.
const VERSION:=1

static func unit(key:String,locus:String)->float:
 return (key+"/"+locus).sha256_text().left(8).hex_to_int()/4294967296.

# Adapted from Infinigen interp_creature_node / interp_part_tree (see NOTICE).
# Parts are matched by anatomical name, independent of array order. Mirrored
# organs share one gene. Only the nearer parent's unmatched parts survive.
static func inherit(a:Dictionary,b:Dictionary,t:float)->Dictionary:
 var near:=a if t<.5 else b
 var out:=near.duplicate(true)
 for k in near:
  if not (a.has(k) and b.has(k)):continue
  if a[k] is Dictionary and b[k] is Dictionary:out[k]=inherit(a[k],b[k],t)
  elif a[k] is float and b[k] is float:out[k]=lerpf(a[k],b[k],t)
  elif a[k] is Color and b[k] is Color:out[k]=a[k].lerp(b[k],t)
 return out

static func parent(spec:Dictionary,key:String)->Dictionary:
 var tone:Color=spec.pigment
 var shine:Color=spec.light
 return {
  "body":{"length":.90+.2*unit(key,"length"),"width":.91+.21*unit(key,"width"),
   "height":.93+.16*unit(key,"height"),"crest":unit(key,"crest")},
  "coat":{"tone":tone.lightened(.15*unit(key,"fade")),"shine":shine,
   "bands":3.+5.*unit(key,"bands"),"pattern":"flecks" if unit(key,"spots")<.5 else "stripes"},
  "timid":.7+unit(key,"timid")*.7,"activity":.32+.65*unit(key,"activity")}

static func create(spec:Dictionary,site:String,ordinal:int)->Dictionary:
 var lineage:="fauna/%d/%s/%s"%[VERSION,spec.key,site]
 var key:=lineage+"/"+str(ordinal)
 var genes:=inherit(parent(spec,lineage+"/a"),parent(spec,lineage+"/b"),unit(key,"mix"))
 genes.key=spec.key
 genes.identity=key
 genes.rig=spec.rig
 if spec.get("alternate",false):genes.alternate=true
 genes.body.growth=float(spec.get("size",1.))*(.85+.28*unit(key,"size"))
 genes.coat.phase=unit(key,"pattern")*TAU
 genes.flight_distance=float(spec.get("shy",2.))*genes.timid
 genes.meal=float(spec.get("meal",.5))*(.85+.3*genes.activity)
 express(genes,float(spec.get("exposure",0.)))
 return genes

# The genome keeps its catalogue key. Elevated field exposure changes the
# phenotype of a lineage, never a per-frame dice roll or a new loot ID.
static func express(dna:Dictionary,power:float)->void:
 if power<.47 or unit(dna.identity,"exposure")>smoothstep(.47,.84,power)*.89:return
 var branch:=floori(unit(dna.identity,"strain")*3.)
 dna.strain=["Aurora","Briar","Comet"][branch]
 var jewel:Color=[Color("76ffec"),Color("ffb77c"),Color("dba3ff")][branch]
 dna.coat.tone=dna.coat.tone.lerp([Color("237e91"),Color("a3485d"),Color("68509a")][branch],.48)
 dna.coat.shine=jewel
 match branch:
  0:dna.flight_distance*=1.42
  1:dna.body.growth*=1.12
  2:dna.meal*=.75
