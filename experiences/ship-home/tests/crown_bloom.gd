# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Garden=preload("res://scripts/crown_bloom.gd")
const Store=preload("res://scripts/layout_store.gd")
var g:Garden

func cast_at(model:Garden,id:int,peer:String) -> void:
 var p:Vector3=model.entities[id].p-Vector3.UP
 model.pilots[peer]=p
 var n:=int(model.actions.get(peer,[0])[0])+1
 model.tick+=15
 model.commands(peer,p,[1,[n,1,id,id]])
 model.commands(peer,p,[1,[n,1,id,id]])

func grow(model:Garden,where:Vector3,count:int) -> void:
 for i in count:
  check(model.spawn(where,false),"Spawn a wild moth")
  var id:=model.serial
  for j in 4:
   if not model.entities.has(id):break
   cast_at(model,id,"solo")

func verify_clock() -> void:
 var t:=Garden.new()
 var pos:=Vector3(-40,0,0)
 check(t.spawn(pos,false),"Creature")
 var id:=t.serial
 t.commands("solo",pos+Vector3.UP*99,[1,[1,1,id]])
 check(t.entities[id].hp==48,"Distant hit rejected")
 cast_at(t,id,"solo")
 check(t.entities[id].hp==2,"One hit despite retransmission")
 cast_at(t,id,"solo")
 grow(t,pos,t.GOAL-2)
 check(t.buds==0,"Threshold not yet reached")
 grow(t,pos,t.GOAL+1)
 check(t.buds==2 and t.kills==10,"Two independent sealed flowers")
 var raw:=JSON.stringify(t.snapshot())
 var other:=Garden.new()
 check(other.restore(JSON.parse_string(raw)),"Restore checkpoint")
 check(other.buds==2 and other.kills==10,"Transfer unresolved flowers on host change")
 var bad:Dictionary=JSON.parse_string(raw)
 bad.e[0][1]=8
 check(not other.restore(bad) and other.buds==2,"Reject malformed row without partial mutation")
 grow(other,pos,(other.CAP-1)*other.GOAL)
 check(other.buds==other.CAP,"Saturated garden")
 id=other.entities.keys()[0]
 cast_at(other,id,"solo");cast_at(other,id,"solo")
 check(other.harvested==1 and other.buds==other.CAP and not other.entities.has(id),"Redeem overflow after a slot clears")
 var peer:="11111111-2222-3333-4444-555555555555"
 var poses:={}
 for i in 4:
  var key:=peer.left(35)+str(i)
  var cmd:=[1,7]
  for k in 24:cmd.append(123456+k)
  poses[key]=[2,12,1.0,0.,0.,1.,1,[1,cmd]]
  other.actions[key]=[121,150,0,0,0,0]
  other.spells[key]=Garden.Spell.new(1,1,100,Vector3(212.31,46,138),Vector3(-4,4,4),1)
  other.wand_ready[key]=other.tick+70
 for j in other.MAX_FOES:other.spawn(pos,false)
 other.opened=[]
 for j in other.CAP:other.opened.append([j+1,[15322,111,1050],poses.keys(),800])
 for j in Garden.Spell.Fields.CAP:
  other.fields.beds.append({"kind":14,"left":198,"p":other.floor_point(Vector2(214+j*3,138))+Vector3.UP*.09})
 var bytes:=JSON.stringify({"poses":poses,"state":{"crown":other.snapshot()}}).to_utf8_buffer().size()
 check(bytes<7900,"Shared frame budget")
 print("CROWN saturated frame ",bytes)
 check(Garden.valid_input(JSON.parse_string("[1,[1,2,3]]")) and not Garden.valid_input([1,[1,19,3]]),"Move index and JSON input")
 check(gap(t)>75.,"Substantial elevation")
 var prev:=t.floor_point(Vector2.ZERO)
 var steep:=0.
 for metre in range(1,356):
  var now:=t.floor_point(Vector2(metre,0))
  steep=maxf(steep,absf(now.y-prev.y));prev=now
 print("EAST RAMP ",prev.y," m, max grade ",steep)
 check(prev.y>74. and steep<tan(deg_to_rad(46.)),"Contiguous eastern climb from harbour")
 var visit:=[2,t.SITE,0,0,0,0,0,[1]]
 var viewer:=[2,t.SITE,0,0,0,0,0,[2]]
 var spectator:=Garden.new()
 spectator.advance(.1,{"traveller":viewer,"captain":visit})
 check(spectator.nearby.size()==2 and spectator.pilots.size()==1,"Reading map keeps proximity without receiving attacks")

func gap(model:Garden) -> float:
 var highest:=0.
 for i in 24:
  for radius in range(40,481,5):
   var p:=model.floor_point(Vector2.RIGHT.rotated(TAU*i/24.)*radius)
   if p.is_finite():highest=maxf(highest,p.y)
 return highest

func place(p:Vector3) -> void:
 w.global_position=r.to_global(p+Vector3.UP*.07);w.velocity=Vector3.ZERO
 w.reset_physics_interpolation()

func run() -> void:
 verify_clock()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-crown-"+str(Time.get_ticks_usec())
 h._load_profile("trial");h._pause(false)
 w=h.walker;r=h.echoes;g=h.region_session.garden
 var descriptor:=OS.get_environment("SHIP_TEST_DESCRIPTOR")
 if not descriptor.is_empty():w.install_avatar(JSON.parse_string(FileAccess.get_file_as_string(descriptor)))
 await frames(6)
 var f=h.flight
 f.reset(g.SITE);h._outside(true)
 var flat:=Vector2(-42,-16)
 var p:=g.floor_point(flat)
 place(p)
 h.message_time=0
 await frames(6)
 check(r.on_crown() and g.entities.size()>0,"Continuous play without opening a gate")
 check(absf(r.to_local(w.global_position).y-p.y)<.25,"Physics and room heights agree")
 var high:=g.floor_point(Vector2(355.,0))
 place(high);await frames(8)
 check(w.is_on_floor() and absf(r.to_local(w.global_position).y-high.y)<.15,"Collision at the top terrace")
 for k in range(5,356,5):
  var v:=g.floor_point(Vector2(k,0))
  var ray:=PhysicsRayQueryParameters3D.create(r.to_global(v+Vector3.UP*4),r.to_global(v-Vector3.UP*4),f.WALK_LAYER)
  var hit:Dictionary=r.get_world_3d().direct_space_state.intersect_ray(ray)
  check(not hit.is_empty() and hit.normal.y>=cos(w.floor_max_angle) and absf(r.to_local(hit.position).y-v.y)<.14,"Walk ramp collider "+str(k))
 place(p);await frames(6)
 h.kit.select_slot(3)
 grow(g,p,15)
 var ids:=[]
 for n in g.entities:
  if g.entities[n].kind==2:ids.append(n)
 check(ids.size()==3,"Three blooms in the running scene")
 if ids.size()!=3:quit(2);return
 var bud:Dictionary=g.entities[ids[0]]
 var stand:=g.floor_point(g.xz(bud.p)+Vector2(.4,6.8))
 place(stand);await frames(2);face(r.to_global(bud.p));await frames(45)
 await shot("crown-closed")
 if out!="":
  var center:=Vector3.ZERO
  for id in ids:
   center+=g.entities[id].p/3.
   print("BUD ",id," ",g.entities[id].p)
  var view:=Camera3D.new()
  h.add_child(view)
  for layer in h.find_children("*","CanvasLayer",true,false):layer.hide()
  view.global_position=r.to_global(center+Vector3(1.5,4.1,12.))
  view.look_at(r.to_global(center));view.make_current()
  await frames(2);await shot("crown-grove")
  w.camera.make_current();view.queue_free()
  for layer in h.find_children("*","CanvasLayer",true,false):layer.show()
 h._open_walk_menu();await frames(4)
 check(h.computer.visible and h.computer.page==h.computer.PORT_MAP and h.computer.port_chart.crown.points.size()==4,"Map includes all three buds and pad")
 await shot("crown-map")
 h.computer.activate();await frames(3)
 check(r.tracked==ids[0] and not h.computer.visible,"Select a specific bloom")
 place(g.floor_point(g.xz(bud.p)+Vector2(0,1.9)))
 await frames(6)
 check(w.is_on_floor(),"Approach on foot")
 tap(JOY_BUTTON_RIGHT_STICK);await frames(41)
 tap(JOY_BUTTON_RIGHT_STICK);await frames(8)
 check(not g.entities.has(ids[0]) and g.buds==2,"Break one without consuming the other two")
 await shot("crown-loot")
 await frames(32)
 var saved:=Store.new();saved.directory=h.store.directory;saved.load_home("trial")
 var bag:Array=saved.bloom_pack
 check(bag[0]+bag[1]+bag[2]==3 and saved.ore.size()+saved.botany.size()==1,"Exactly one field sample and a persistent pack")
 w.vitals.health=10;w.vitals.mana=0;w.vitals.shield=0
 r.use_reserve()
 check(h.store.bloom_pack[0]+h.store.bloom_pack[1]+h.store.bloom_pack[2]==2,"Real suit consumes a reserve")
 w.vitals.refill()
 if out!="":
  var eye:=Camera3D.new();h.add_child(eye)
  for layer in h.find_children("*","CanvasLayer",true,false):layer.hide()
  eye.far=3000;eye.global_position=r.to_global(Vector3(98,119,154))
  eye.look_at(r.to_global(Vector3(8,12,-65)));eye.make_current()
  await frames(3)
  f.update_air(f.to_local(eye.global_position))
  await shot("crown-overlook")
 print("CROWN ", "PASS" if errors.is_empty() else str(errors))
 h.queue_free();await process_frame
 quit(0 if errors.is_empty() else 1)
