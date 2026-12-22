# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const T=preload("../fauna/territory.gd")
const Tide=preload("../fauna/migration.gd")
const Web=preload("../fauna/food_web.gd")
const Gene=preload("../fauna/genome.gd")
const Habitat=preload("../fauna/habitat.gd")
var failures:=0
func check(ok:bool,why:String)->void:
 if not ok:
  failures+=1
  push_error(why)

func species(key:String)->Dictionary:
 return {"key":key,"rig":key,"pigment":Color.PURPLE,"light":Color.CYAN,
  "diet":"seed","basal":.5,"motion":.3,"cap":2}

func _initialize()->void:
 call_deferred("test")

# Compare poses WITHIN each action. Two static clips with different first
# frames can still pass a check that only looks at a change of state.
const CONTACTS:={
 "fox":["fpawL","fpawR","hpawL","hpawR"],"crow":["tarsusL","tarsusR"],
 "spider":["tarsus1L","tarsus1R","tarsus4L","tarsus4R"],
 "snake":["spine30"],"fish":["caudal2"]
}

func check_clips(kind:String,player:AnimationPlayer)->void:
 var actions:=["rest","move"]
 if kind in ["fox","crow"]:actions.append("feed")
 for action in actions:
  check(player.has_animation(action),kind+" missing "+action)
  if not player.has_animation(action):continue
  var clip:=player.get_animation(action)
  var motion:={}
  for track in clip.get_track_count():
   if clip.track_get_type(track)!=Animation.TYPE_POSITION_3D:continue
   var first:=clip.position_track_interpolate(track,0.)
   var span:=0.
   for j in range(1,32):
    span=maxf(span,first.distance_to(clip.position_track_interpolate(track,clip.length*j/32.)))
   if span>.002:motion[clip.track_get_path(track).get_subname(0)]=span
  check(not motion.is_empty(),kind+" is static during "+action)
  if action=="move":
   for part in CONTACTS[kind]:
    check(motion.get(part,0.)>.035,kind+" frozen "+part)
  if action=="feed":check(motion.get("head",0.)>.08,kind+" head stays still during feeding")

func orchard()->T:
 var m:=T.new()
 m.key="route"
 for i in 3:
  m.add(Vector3.RIGHT*i*13.,1.,1. if i==0 else 0.)
  if i>0:m.join(i-1,i,PackedVector3Array([m.points[i-1],m.points[i]]))
 m.begin(false)
 for c in m.cells:c.kind=T.NONE;c.pressure=0.;c.food=.2
 m.cells[0].kind=T.SILK;m.cells[0].pressure=.91;m.cells[0].food=.94
 m.migration.seed(m,Tide.travel(m.key))
 return m

func outcomes()->void:
 var m:=orchard()
 var tide:=m.migration
 m.advance(12.)
 check(tide.fate==Tide.CAUGHT and tide.first==0 and tide.second==1,"Strong web holds the young")
 var other:=orchard()
 var snapshot:=m.snapshot()
 check(other.accept(snapshot) and other.snapshot()==snapshot,"Snare survives saving")
 for i in [12,13,14,15]:
  var bad:=Marshalls.base64_to_raw(snapshot)
  bad[i]=255
  check(not other.accept(Marshalls.raw_to_base64(bad)) and other.snapshot()==snapshot,"Bad crossing rejected atomically")
 m.disturb(0)
 tide.seed(m,Tide.travel(m.key)+11.9)
 check(tide.fate==Tide.SAVED and tide.phase()==3,"Resuming does not rewind a rescue")
 for test in [m,other]:
  test.advance(44.)
  test.cells[1].food=.32
  test.cells[2].kind=T.HIVE;test.cells[2].pressure=.78
  test.advance(4.)
 check(tide.fate==Tide.SAVED and other.migration.fate==Tide.LOST,"Different fates")
 check(m.cells[1].food>other.cells[1].food+.15 and m.cells[1].kind==T.HIVE and other.cells[1].kind==T.NONE,"Full delivery creates a hive, half does not")
 var once:=m.snapshot()
 tide.seed(m,Tide.travel(m.key)+60.)
 check(once==m.snapshot(),"Delivery only once")
 var legacy:=Marshalls.base64_to_raw(snapshot).slice(0,12)
 legacy[0]=1
 for i in 3:legacy.append_array(PackedByteArray([64+31,123,0]))
 check(other.accept(Marshalls.raw_to_base64(legacy)) and other.migration.index==-1 and other.cells[0].kind==T.SILK,"Previous save version")
 for i in [1,2,3]:
  var meadow:=orchard()
  var c:=meadow.cells[0]
  c.kind=T.HIVE if i==1 else T.NONE;c.pressure=.28;c.food=.18
  meadow.migration.seed(meadow,Tide.travel(meadow.key)+Tide.PERIOD*i)
  for j in 5:meadow.migration.turn(meadow)
  if i==1:check(c.pressure>.5,"Bells strengthen the hive")
  if i==2:check(c.food>.45 and meadow.cells[1].food>.27,"Dew reaches neighbours")
  if i==3:check(c.food>.44,"Spore deposition")

func meadow(n:=3)->T:
 var m:=T.new()
 m.key="meadow"
 for i in n:
  var p:=Vector3.RIGHT*i*16.
  m.add(p,.5,.5)
  m.shelters[i]=p+Vector3.BACK*4.85
  m.families.sites[i]=true
  if i:m.join(i-1,i,PackedVector3Array([m.points[i-1],p]))
 m.begin(false)
 for c in m.cells:c.kind=T.NONE;c.food=1.;c.pressure=0.
 return m

func households()->void:
 var m:=meadow()
 var clan:=m.families
 # One vacant plot, equal habitats. The older pair has larger food stores.
 for i in [0,2]:
  var f:=clan.pair(i/2,clan.next_id())
  f.age=14;f.young=clan.next_id();f.stores=14-i*4
  clan.homes[i]=f
 clan.turn(m)
 check(clan.bound=={1:0} and clan.homes[2].steps==1,"Only one claim wins")
 check(not clan.recruit(m,clan.NEST,2),"A passer-by cannot occupy a reserved plot")
 var child:int=clan.homes[0].young
 var other:=meadow()
 var snap:=m.snapshot()
 check(other.accept(snap) and other.snapshot()==snap,"Restore an active crossing")
 var data:=Marshalls.base64_to_raw(snap)
 var base:=16+2*m.cells.size()+2
 for edit in [[base,127],[base+5,0],[base+6,3],[base+7,255],[base+8,1],[18,64]]:
  var bad:=data.duplicate()
  bad[edit[0]]=edit[1]
  check(not other.accept(Marshalls.raw_to_base64(bad)) and other.snapshot()==snap,"Atomic rejection of invalid family or route")
 for k in clan.duration(m,0,1):clan.turn(m)
 check(clan.homes[1].parent==child and clan.bound.is_empty() and clan.homes[0].young==0,"Young founds one new family")
 for k in clan.INHERIT:clan.turn(m)
 check(clan.homes[2].parent==4,"No free land, next generation inherits")
 m.cells[1].food=0.;clan.homes[1].stores=1
 clan.turn(m)
 check(not clan.homes.has(1) and m.cells[1].rest==8,"Hungry family vacates the site")
 m.cells[1].food=.96
 check(not clan.recruit(m,clan.BURROW,1),"Fallow site cannot be taken early")
 m.cells[1].rest=0
 check(clan.recruit(m,clan.BURROW,1),"Recovered meadow can be recolonised")
 var old:=data.slice(0,base-2)
 old[0]=2
 check(other.accept(Marshalls.raw_to_base64(old)) and other.families.homes.size()==2,"Seed families on pre-family save")
 var full:=meadow(T.LIMIT)
 for i in clan.MAX_PAIRS:full.families.homes[i]=clan.pair(i%2,full.families.next_id())
 var peer:=meadow(T.LIMIT)
 var packet:=full.snapshot()
 check(packet.length()<=336 and peer.accept(packet) and peer.snapshot()==packet,"Full island fits the existing shore packet")

func pursuits()->void:
 var m:=meadow(4)
 var hunt:=m.hunt
 m.cells[0].kind=T.DEN;m.cells[0].pressure=.83
 var clan:=m.families
 var f:=clan.pair(clan.NEST,clan.next_id())
 f.young=clan.next_id();f.age=3;f.stores=6
 clan.homes[1]=f
 m.source=3;m.destination=3;m.beat=1
 hunt.choose(m)
 check(hunt.den==0 and hunt.target==1 and hunt.raid,"Survey an occupied nursery")
 var a:=hunt.along(hunt.distance_at(26.))
 check(a==hunt.along(hunt.distance_at(31.)) and hunt.length-hunt.distance_at(31.)>4. and a.distance_to(hunt.path[-1])>2.,"Hold the ambush before lunging")
 check(hunt.along(hunt.distance_at(64.)).is_equal_approx(hunt.path[0]),"Return by the same safe trail")
 m.beat=8
 var encoded:=m.snapshot()
 var data:=Marshalls.base64_to_raw(encoded)
 for edit in [[-1,255],[-1,128],[-2,128],[-2,4],[16,0]]:
  var bad:=data.duplicate()
  bad[edit[0]]=edit[1]
  check(not m.accept(Marshalls.raw_to_base64(bad)) and m.snapshot()==encoded,"Invalid hunter update rejected before touching homes")
 var prior:=data.slice(0,data.size()-2)
 prior[0]=3
 var peer:=meadow(4)
 check(peer.accept(Marshalls.raw_to_base64(prior)) and peer.families.homes==clan.homes and peer.hunt.den==-1,"Version three homes survive")
 check(peer.accept(encoded) and peer.snapshot()==encoded and peer.hunt.path==hunt.path,"Rebuild active hunt from a single link")
 hunt.guard=true
 m.pulse();peer.pulse()
 check(not hunt.fed and peer.hunt.fed and peer.families.homes[1].stores<f.stores,"Protect the family reserve")
 check(m.accept(encoded),"Return to unguarded den")
 f=clan.homes[1];f.stores=10
 m.pulse()
 check(not hunt.fed and f.young and f.stores==9,"Fed parents resist a raid")
 clan.homes.clear()
 m.source=1;m.destination=1;m.flight=2.
 hunt.trace(m,0,1,false)
 hunt.resolve(m)
 check(not hunt.fed and hunt.size()==4,"Running herd escapes")
 m.flight=0.
 hunt.resolve(m)
 check(hunt.fed and hunt.size()==3 and not hunt.harvest(m),"Predation depletes the same herd as a player hunt")
 m.source=3;m.destination=3;m.flight=0.
 m.cells[3].food=.1
 for i in 60:hunt.turn(m)
 check(hunt.size()==3,"Depleted pasture delays recovery")
 m.cells[3].food=1.
 for i in 60:hunt.turn(m)
 check(hunt.harvest(m) and hunt.size()==3 and not hunt.harvest(m),"Recover on good pasture, spare the breeding group")
 m.cells[1].kind=T.HIVE;m.cells[1].pressure=.65
 hunt.resolve(m)
 check(hunt.fed and m.cells[1].pressure<.65,"Hunting workers reduces colony strength")
 m.cells[1].kind=T.SILK;m.cells[1].pressure=.8
 hunt.resolve(m)
 check(hunt.fed and m.cells[1].pressure<.8,"Patrol removes a web")

func circadian()->void:
 var r:=T.Rhythm.new()
 r.worker="bee";r.hunter="owl"
 r.observe(12.,.09,0.,Vector2.RIGHT,false)
 check(r.activity()=="Drinking" and r.rest("owl")=="Sleeping" and r.rest("moth")=="Sleeping","Midday heat")
 var day:=r.workers()
 var dry:=r.moisture
 var area:=Habitat.new()
 var points:Array[Vector3]=[]
 for i in 7:points.append(Vector3.RIGHT.rotated(Vector3.UP,i*TAU/7.)*2.5)
 area.populate("dew",[species("bee")],"seed",3.,points,1,.05,true)
 area.ecology.rhythm=r
 var bee:=area.animals[0]
 var far:=Vector3.ONE*16.
 for j in 130:area.step(.1,far,false)
 check(area.food.meals>0,"Day shift feeds")
 r.observe(13.,.96,1.,Vector2.RIGHT,false)
 check(r.moisture>dry and r.workers()<day and r.blooms.z>.98,"Rain suppresses visits and waters soil")
 for j in 140:area.step(.1,far,false)
 check(bee.behavior=="Sheltering" and bee.form.settled>.96 and area.food.consumers[0].meal<0,"Wet wings fold at shelter")
 r.observe(23.,.22,0.,Vector2.ZERO,false)
 for j in 70:area.step(.1,far,false)
 check(bee.behavior=="Sleeping" and bee.form.sleeping>.96 and r.rest("owl")=="" and r.rest("moth")=="","Night shift change")
 area.step(.1,bee.position,true)
 check(bee.behavior=="Fleeing","Alarm interrupts sleep")
 var meals:=area.food.meals
 r.observe(8.,.14,0.,Vector2.ZERO,false)
 for j in 180:area.step(.1,far,false)
 check(area.food.meals>meals and bee.form.sleeping==0.,"Wake and forage")
 area.free()

func test()->void:
 circadian()
 pursuits()
 outcomes()
 households()
 var lhs:={"arm":{"length":.8},"fin":true}
 var rhs:={"arm":{"length":1.2},"ears":2}
 check(Gene.inherit(lhs,rhs,.25).has("fin") and Gene.inherit(lhs,rhs,.75).has("ears"),"Matched parts")
 check(is_equal_approx(Gene.inherit(lhs,rhs,.25).arm.length,.9),"Continuous trait")
 var fox:=species("fox")
 var bird:=species("crow")
 check(Gene.create(fox,"a",0)==Gene.create(fox,"a",0),"Stable traits")
 check(Gene.create(fox,"a",0)!=Gene.create(fox,"a",1),"Individual variation")
 check(Web.population("a",[bird,fox],{"insects":50.},8).is_empty(),"Unsuitable food")
 for i in 128:
  var key:=str(i)
  var food:={"seed":float(i)/28.}
  var a:=Web.population(key,[fox,bird],food,3)
  check(a==Web.population(key,[bird,fox],food,3),"Order independent "+key)
  var sum:=0.
  for g in a:sum+=g.demand
  check(sum<=food.seed+.0001 and a.size()<=3,"No repeated energy "+key)
 var sites:Array[Vector3]=[Vector3.ZERO,Vector3.RIGHT*2.,Vector3.BACK*2.,Vector3.LEFT*2.]
 var web:=Web.new()
 for p in sites:web.add_food(p,"seed",.09)
 web.seed_population("d",[bird,fox],{"seed":4.},3)
 var meal:=web.choose(0,sites[1])
 check(meal!=web.choose(1,sites[1]),"One visitor per food")
 check(not web.feed(0,sites[3]),"No remote consumption")
 check(web.feed(0,sites[1]) and not web.feed(0,sites[1]),"Reserve and eat once")
 var depleted:float=web.patches[meal].stock
 var data:=web.sample(10.,0)
 web.grow(100.)
 web.resume(data,10.,0.)
 check(is_equal_approx(depleted,web.patches[meal].stock),"No free refresh")
 web.resume(data,1000.,0.)
 check(web.patches[meal].stock<=1. and web.patches[meal].stock>=depleted,"Coarse regeneration")
 for kind in Habitat.Animal.BODIES:
  var area:=Habitat.new()
  root.add_child(area)
  area.populate("test",[species(kind)],"seed",2.,sites,2,.16)
  var actor=area.animals[0]
  var rig:Skeleton3D=actor.rig
  check_clips(kind,actor.gait)
  var before:=rig.get_bone_pose(1)
  var surface:MeshInstance3D=rig.get_node("Surface")
  check(surface.mesh==area.animals[1].rig.get_node("Surface").mesh,"Shared geometry")
  check(rig.get_bone_count()==surface.skin.get_bind_count() and rig.get_bone_count()>=20,"Bind count")
  for j in 420:
   area.step(1./30.,Vector3.ONE*14.,false)
   if j==28:check(not before.is_equal_approx(rig.get_bone_pose(1)),"Pose changes "+kind)
   for k in rig.get_bone_count():
    if not rig.get_bone_pose(k).is_finite():check(false,"Invalid pose "+kind);break
  check(area.food.meals>0,"Feeding "+kind)
  area.step(.1,actor.position,true)
  check(actor.behavior=="Fleeing","Flee "+kind)
  area.free()
 print("SDK WILDLIFE ", "PASS" if failures==0 else str(failures))
 quit(int(failures!=0))
