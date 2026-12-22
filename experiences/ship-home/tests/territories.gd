# SPDX-License-Identifier: GPL-3.0-or-later
extends "relic_machine.gd"
const Wild=preload("res://scripts/field_fauna.gd")
const Ranges=Wild.Ranges
const T=Ranges.T
const Shore=preload("res://scripts/shared_shore.gd")
var visited:=0
var total:=0
var cuts:=0
var migrations:=0
var strains:={}
var payload:=0

func run()->void:
 await prepare_islands()
 cycles()
 for site in [1,5,9,3,11,15,12,10,13,14]:
  f.reset(site);h.store.berth=site;h._outside(true)
  w.global_position=f.to_global(f.BERTHS[site]+Vector3.UP*(f.GROUND_Y+.09))
  w.velocity=Vector3.ZERO;await frames(4)
  var wild:Wild=h.wildlife
  wild.tick(h,.016,null)
  check(wild.ranges!=null,"Active island "+str(site))
  if not wild.ranges:continue
  wild.ranges.plan.work(2000000)
  wild.tick(h,.016,null)
  explore_cells(wild)
  h._outside(false)
  check(not wild.ranges and not wild.group,"Clear rendering on boarding")
 var archive:Dictionary=h.wildlife.range_archive()
 check(visited==10 and archive.size()==10 and cuts==5,"Visited islands and forest cuts")
 check(strains.size()==3,"Every mutation visible in native populations")
 var store=preload("res://scripts/layout_store.gd").new()
 store.load_home("test-territories")
 store.territories=archive
 check(store.save([]),"Write habitat cache")
 store.load_home("test-territories")
 var clone:=Wild.new()
 clone.load_archive({},store.territories)
 check(JSON.stringify(clone.range_archive())==JSON.stringify(archive),"Per-pilot habitat roundtrip")
 check(Wild.valid_ranges({"x":[1,12],"y":["*",181],"z":["*",-1]}).is_empty(),"Reject damaged record")
 print("TERRITORIES ",visited," islands / ",total," cells / ",cuts," rescues / ",migrations," arrivals / ",strains," / max ",payload," bytes · ","PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)

func cycles()->void:
 var m:=T.new()
 m.key="links"
 for i in 12:
  m.add(Vector3.RIGHT*i*12.,1.,.7)
  if i>0:m.join(i-1,i,PackedVector3Array([m.points[i-1],m.points[i]]))
 m.begin(false)
 for c in m.cells:c.kind=T.NONE;c.pressure=0.
 m.cells[1].kind=T.SILK;m.cells[1].pressure=.99
 m.cells[2].kind=T.HIVE;m.cells[2].pressure=.76
 m.pulse()
 check(m.cells[0].kind==T.SILK and m.cells[2].pressure<.76,"Crossing border, web suppresses hive")
 m.cells[2].kind=T.DEN;m.cells[2].pressure=1.
 m.advance(52.)
 check(m.cells[1].kind!=T.SILK,"Dens contain web growth")
 m.disturb(0);m.advance(16.)
 check(not m.cells[0].kind and m.cells[0].rest,"Cut site rests")
 var row={"p":[3,0,1,0,0],"i":[1,[1,0,1]],"g":"abc","b":3,"w":[1,2,0],"silk":[60000,79]}
 check(Shore.valid_input(JSON.parse_string(JSON.stringify(row))),"Cut event crosses JSON")
 for bad in [[1,-1],[1,80],[0,1],[1,2,.5],[1,1.2]]:
  row.silk=bad;check(not Shore.valid_input(row),"Invalid web action")

func explore_cells(wild:Wild)->void:
 var land:=wild.ranges
 var m:=land.model
 visited+=1;total+=m.points.size()
 print("HABITAT ",m.key," ",m.points.size()," ",m.signature," ",hash(m.shelters))
 check(m.source>=0 and m.component(m.source).size()>=2,"Connected pasture "+m.key)
 if m.source<0:return
 var picked:={}
 for i in m.cells.size():
  var c:=m.cells[i]
  if c.kind and not picked.has(c.kind):picked[c.kind]=i
  if c.kind:check(m.shelters[i].distance_to(m.points[i])>4.,"Colony clear of herd")
  for j in m.links[i]:
   var path:PackedVector3Array=m.links[i][j]
   check(m.links[j].has(i) and path[0]==m.points[i] and path[-1]==m.points[j],"Reversible trail")
 check(picked.has(T.DEN) and picked.has(T.HIVE),"Local hive and den")
 for kind in [T.HIVE,T.DEN,T.SILK]:
  if not picked.has(kind):continue
  var cell:int=picked[kind]
  var at:=land.to_global(m.shelters[cell]+Vector3.UP*7.)
  for j in 11:land.tick(.05,at,null,null)
  check(land.built.has(cell) and land.den==cell and land.built.size()<=6,"Render nearest colony")
  check(land.residents.size()==[0,2,3,1][kind] and land.residents[0].get_meta("aim").key==land.residents[0].genes.key,"Scanner identity")
  for resident in land.residents:
   if resident.genes.has("strain"):strains[resident.genes.strain]=true
  if kind==T.SILK:
   for j in 7:
    if land.prey:break
    m.advance(4.);land.tick(.03,at,null,null)
   check(land.prey!=null,"Trapped pollinator")
   if not land.prey:continue
   var nest:Ranges.Colony=land.built[cell]
   var target:=nest.to_global(nest.hubs[1])
   var axis:=nest.basis*(nest.lanes[1][1]-nest.lanes[1][0]).normalized()
   var side:=land.global_basis*axis.cross(Vector3.UP).normalized()
   wild.shoot(target-side,target+side)
   land.tick(.03,at,null,null)
   check(land.prey and land.prey.behavior=="Escaped" and m.cells[cell].rest==18 and not land.built.has(cell),"Shot rescues prey")
   cuts+=1
 var near:=land.to_global(m.along(m.travelled)+Vector3.UP*7.)
 for j in 8:land.tick(.04,near,null,null)
 check(land.herd.size()==4 and land.herd[2].genes.body.growth<land.herd[0].genes.body.growth,"Herd with calves")
 land.tick(.04,land.to_global(m.along(m.travelled)),null,null)
 check(m.flight>0.,"Startled by visitor")
 m.advance(180.)
 check(m.visits>0,"Migrating herd "+m.key)
 migrations+=m.visits
 var encoded:=m.snapshot()
 if visited==1:exchange(land,encoded,near)
 payload=maxi(payload,encoded.length())
 var peer:=Ranges.Planner.new()
 peer.setup(f,land.contact);peer.work(2000000)
 check(peer.map.accept(encoded) and peer.map.snapshot()==encoded and encoded.length()<=336,"Compact rejoin "+m.key)
 var bad:=Marshalls.base64_to_raw(encoded)
 bad[5]=255
 check(not peer.map.accept(Marshalls.raw_to_base64(bad)) and not peer.map.accept("!".repeat(encoded.length())) and peer.map.snapshot()==encoded,"Malformed snapshot leaves herd intact")
 land.tick(.6,near+Vector3.UP*120.,null,null)
 check(land.herd.is_empty() and land.built.is_empty() and land.residents.is_empty(),"Cull distant wildlife")

# Drive both directions of the existing shore protocol without a live server.
class LocalShore extends Shore:
 var sent:={}
 func send_packet(id:String,packet:Dictionary):
  sent[id]=JSON.parse_string(JSON.stringify(packet))

func exchange(land:Ranges,encoded:String,near:Vector3)->void:
 var owner:=LocalShore.new()
 owner.h=h;owner.work.h=h;owner.me="one";owner.lead="one";owner.site=h.visit_berth()
 owner.actors={"one":{"g":""},"two":{"g":""}}
 owner.round_id=7
 check(not owner.sample().has("bio"),"No continuous island stream")
 owner.round_id=8
 var at:Vector3=f.to_local(near)-f.BERTHS[owner.site]
 owner.net={"poses":{"two":[2,owner.site,at.x,at.y,at.z,0,0]},"members":{"two":true}}
 var packet:=owner.sample()
 check(packet.get("bio")==encoded,"Leader publishes")
 var guest:=LocalShore.new()
 guest.h=h;guest.work.h=h;guest.me="two";guest.site=owner.site;guest.round_id=8
 var reply:=guest.sample()
 reply.bio="ignore guest"
 owner.register_peer("one",JSON.parse_string(JSON.stringify(packet)),42)
 owner.register_peer("two",JSON.parse_string(JSON.stringify(reply)),42)
 owner.route(42)
 check(owner.sent.has("two") and owner.sent.two.land.get("bio")==encoded and not owner.pending.has("bio"),"Only the leader owns this island")
 if not owner.sent.has("two"):return
 guest.accept(owner.sent.two.land);guest.physics()
 check(land.pending==encoded,"Shore hands snapshot to terrain")
 land.model.advance(2.)
 land.tick(0.,near,null,guest)
 check(land.model.snapshot()==encoded,"Follower converges")
