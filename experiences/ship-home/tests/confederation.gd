# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
var issues:Array[String]=[]

func check(valid:bool,message:String) -> void:
 if not valid:issues.append(message);push_error(message)

func _initialize() -> void:run.call_deferred()

func run() -> void:
 var home=load("res://main.tscn").instantiate()
 root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://test-confederation-"+str(Time.get_ticks_usec())
 home._load_profile("test");home._pause(false)
 var f=home.flight;var pc=home.computer
 var a=f.avionics;var w=a.world
 var roles:Dictionary={}
 var small:=0
 for id:int in f.Regions.ISLANDS:
  var info:Dictionary=w.districts[id]
  var port:Dictionary=f.Regions.CONTACTS[id]
  roles[info.id]=true
  check(w.PORTS[id]==[info.output,info.need],"Freight compatibility at "+port.name)
  check(info.main==f.Regions.AUTHORED_ISLANDS.has(id),"Plan type at "+port.name)
  var stock:=[0,0,0]
  stock[info.need]=4
  w.League.shift(info,stock,info.period,4,w.MAX_STOCK)
  check(stock[info.need]==4 and stock[info.output]==1,"Protected supplies at "+port.name)
  w.League.shift(info,stock,2*info.period,0,w.MAX_STOCK)
  check(stock[info.need]==4-w.League.shift_cost(info) and stock[info.output]==1+info.units,"Shift at "+port.name)
  if not info.main:
   small+=1
   var key:String=ShipLayoutStore.BERTH_KEYS[port.site]
   var plan:Dictionary=f.settlement_catalog[key]
   check(plan.plots.size() in [1,2,3] and plan.plots.front().kind=="depot","Compact port at "+key)
   check(info.id==port.district and info.people<=40,"Generated speciality at "+key)
  for route:Dictionary in w.trade_links(id):
   check(route.peer!=id and f.Regions.CONTACTS[route.peer].sector==port.sector,"Invalid destination at "+port.name)
  f.reset(port.site)
  pc.open_terminal();pc.open_service("news")
  check(pc.page==pc.LOCAL and pc.items[0].name==info.title,"Directory at "+port.name)
  var idx:int=pc.items.find_custom(func(entry):return entry.id=="trade-link")
  if idx>=0:
   pc.select(idx)
   var peer:int=pc.items[idx].peer
   pc.activate()
   check(a.target==peer,"Cannot track partner at "+port.name)
  pc.close()
 check(roles.size()==w.League.DISTRICTS.size() and small>0,"Missing district or outpost")
 f.reset(f.Regions.CONTACTS[f.Regions.BAZAAR_CONTACT].site)
 home._outside(true)
 await physics_frame
 var port=f.harbor
 check(port.crew.size()==3,"Port staff missing")
 for key:String in port.DESKS:
  if key=="quay_shuttle" and not pc.bazaar_installed():continue
  var approach:Vector3={"harbor_control":Vector3.LEFT*1.27,"quay_freight":Vector3.BACK,"quay_shuttle":Vector3.FORWARD}[key]
  home.walker.global_position=port.to_global(port.DESKS[key]+approach)
  check(home._station()==("island_depot" if key=="quay_shuttle" else key),"Unreachable "+key)
  if key=="quay_shuttle":continue
  home._interact()
  if key=="harbor_control":check(pc.visible and pc.page==pc.LOCAL,"Dispatch desk")
  else:check(pc.visible and pc.page in [pc.WAREHOUSE,pc.SHARED_FREIGHT],"Freight counter")
  pc.close()
 for p:Vector3 in [port.FREIGHT,port.SHUTTLE]:
  var world:Vector3=port.to_global(p+Vector3.RIGHT*4.7)
  var ray:=PhysicsRayQueryParameters3D.create(world+Vector3.UP,world-Vector3.UP,f.WALK_LAYER)
  var hit:Dictionary=port.get_world_3d().direct_space_state.intersect_ray(ray)
  check(hit.get("collider")==port.floor_body,"Missing landing surface at "+str(p))
 # Neither service craft may land on someone crossing an empty pad.
 port.set_process(false)
 port.berths[port.SHUTTLE].disabled=true
 var landing:Vector3=port.SHUTTLE+Vector3.UP*1.08
 home.walker.global_position=port.to_global(port.SHUTTLE)
 port.approach(port.SHUTTLE,port.shuttle,landing,.1)
 check(port.shuttle.position.y>=5.,"Shuttle landed on pedestrian")
 home.walker.global_position=port.to_global(port.DESKS.harbor_control)
 for tick in 20:
  port.approach(port.SHUTTLE,port.shuttle,landing,.1)
  await physics_frame
 check(not port.berths[port.SHUTTLE].disabled and port.shuttle.position.is_equal_approx(landing),"Shuttle failed to land after clearing the pad")
 if issues.is_empty():print("PASS: ",roles.size()," roles, ",small," small outposts, booked inputs, trade navigation, three harbor counters and two auxiliary pads")
 home.queue_free();await process_frame
 quit(0 if issues.is_empty() else 1)
