# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One regional waterworks, five real addresses. The layout is derived only
## from the public atlas. Visits, discoveries and jobs never move an anchor.
const Plan=preload("../atlas_region_plan.gd")
const Chart=Plan.Atlas
const Seed=Plan.Seed
const ROLES:=["port","garden","dam","drive","mine"]
const TASKS:=["garden","dam","mine","drive"]
const SALT:="sounding-v1/millrace/"
var region:=-1
var sites:Dictionary[String,int]={}
var seed:=0
var biome:=""
var basin:=""
var datum:=0
var turn:=1
var depth:=1
var target:=0

static func possible(chart:Chart,r:int)->bool:
 if r<4 or r>=chart.zones.size() or chart.zones[r]<0:return false
 var n:=Plan.echo_count(chart,r)
 if n<5:return false
 var islands:=0
 var ruins:=0
 for i in range(1,n):
  match Plan.kind_at(chart,r,i):
   "island":islands+=1
   "relic":ruins+=1
 return islands>=2 and ruins>=2

static func affinity(e:Dictionary,role:String)->int:
 # Never rename an existing industry or treat an ornamental exhibit as an
 # excavated hydraulic gate. Secondary sites get auxiliary rooms.
 match role:
  "garden":
   return 13*int(e.habitat.biome=="orchard")+8*int(e.district in ["council","nursery"])+2*int(e.land.form in ["ridge","delta"])
  "mine":
   return 13*int(e.district=="mine")+8*int(e.habitat.biome=="ember")+2*int(e.land.form in ["caldera","rift"])
  "dam":
   return 31*int(e.get("purpose",-1)==1)+5*int(e.style in ["reef","excavation"])
  "drive":
   return 23*int(e.style=="orrery")+3*int(e.decks>=2)+int(e.style=="archive")
 return 0

func _pair(plan:Plan,kind:String,left:String,right:String)->bool:
 var best:=-1
 for a in plan.echoes.size():
  var e:=plan.echoes[a]
  if e.kind!=kind:continue
  for b in plan.echoes.size():
   var f:=plan.echoes[b]
   if b==a or f.kind!=kind:continue
   var score:=affinity(e,left)+affinity(f,right)
   if score>best:
    sites[left]=region*6+a
    sites[right]=region*6+b
    best=score
 return best>=0

func _init(chart:Chart,r:int,known:Plan=null)->void:
 if not possible(chart,r):return
 var plan:=known if known and known.id==r else Plan.new(chart,r)
 if not plan.settled or plan.echoes.is_empty() or plan.echoes[0].kind!="station":return
 region=r
 sites.port=r*6
 if not _pair(plan,"island","garden","mine") or not _pair(plan,"relic","dam","drive"):
  region=-1;sites.clear();return
 biome=plan.echoes[sites.garden%6].habitat.biome
 basin=plan.echoes[sites.mine%6].habitat.biome
 seed=floori(Seed.sample(SALT+str(region))*268435456.)
 # A survey bearing and a signed correction on an eight-notch wheel.
 # Each clue belongs to one measurement the player can come back to.
 datum=seed&7
 turn=-1 if (seed&8)!=0 else 1
 depth=1+((seed>>4)%3)
 target=posmod(datum+turn*depth,8)

func ready()->bool:return region>=4 and sites.size()==ROLES.size()
func role(id:int)->String:
 if not ready():return ""
 for name:String in ROLES:
  if sites[name]==id:return name
 return ""

func mark(name:String)->int:
 match name:
  "garden":return datum
  "dam":return 6 if turn<0 else 2
  "mine":return depth
  "drive":return target
 return 0

func spec(entry:Dictionary,id:int,layer:int)->Dictionary:
 var name:=role(id)
 if name.is_empty() or entry.get("key","")!=Plan.VERSION+str(region)+"/"+Plan.LABELS[id%6]:return {}
 return {"role":name,"key":entry.key,"id":id,"biome":basin if name=="mine" else biome,
  "entry":entry,"layer":layer,"seed":seed,"target":target,"notch":mark(name)}

