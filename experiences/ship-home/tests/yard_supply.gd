# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Director:=preload("res://scripts/region_director.gd")
var failures:Array[String]=[]
func check(ok:bool,why:String) -> void:
 if not ok:failures.append(why);push_error(why)

func press(key:int) -> void:
 for down in [true,false]:
  var e:=InputEventJoypadButton.new();e.button_index=key;e.pressed=down;root.push_input(e,true)

func _initialize() -> void:run.call_deferred()
func run() -> void:
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 home.avatar_client.unavailable.disconnect(home._identity_lost);home.avatar_client.disconnect_host()
 home.store.directory="user://yard-"+str(Time.get_ticks_usec());home._load_profile("wright");home._pause(false)
 preload("cargo_fixture.gd").fit(home)
 var f=home.flight;var w=f.avionics.world;var pc=home.computer
 # Create a real shortage at a yard, with only two unreserved samples nearby.
 w.jobs.clear()
 var port:Dictionary=w.ports["0"];port.stock=[9,4,0]
 for site:int in w.PORTS:
  if w.R.CONTACTS[site].sector==0 and w.PORTS[site][0]==2:w.ports[str(site)].stock[2]=0
 w.ports["15"].stock[2]=2;w.post_jobs()
 var j:Dictionary=w.jobs["0"]
 check(j.good==2 and j.source==15 and j.units==2 and w.reserved_exports(15,2)==2,"Order is limited by unreserved stock")
 var id:String=w.Board.freight_id(j)
 w.post_jobs();check(w.Board.freight_id(w.jobs["0"])==id and w.supply_gap(0,2)==8,"Posted shipment counts once against demand")
 f.reset(w.R.CONTACTS[15].site);pc.open_deck_station("freight-0")
 check(pc.description.text.contains("2 units"),"Freight card quotes actual short lot")
 press(JOY_BUTTON_B)
 check(w.manifest()=="0" and w.ports["15"].stock[2]==0 and w.reserved_exports(15,2)==0,"Captain loads exactly two")
 f.reset(0);pc.open_deck_station("yard-production")
 check(pc.description.text.contains("2 in transit"),"Receiver distinguishes goods on the way")
 w.advance(30,0);pc.update_dispatch()
 check(port.batch_due==0 and port.stock[0]==9 and pc.figures.text=="Waiting for supplies","No partial consumption when an input is missing")
 pc.open_deck_station("freight-0");press(JOY_BUTTON_B)
 check(port.stock[2]==2 and w.deliveries.back().units==2,"Actual delivery reaches the factory and receipt")
 w.advance(30,0);pc.open_deck_station("yard-production")
 check(port.batch_due==120 and port.stock[0]==7 and port.stock[2]==0 and pc.figures.text.contains("60 s"),"One funded batch starts")
 var batches:int=port.batches
 check(home.store.save(home.rows),"Save mid-batch")
 home._load_profile("wright");home._pause(false);w=f.avionics.world;port=w.ports["0"]
 check(w.now==60 and port.batch_due==120 and port.stock[2]==0,"Reload retains deadline without charging twice")
 w.advance(59,2)
 var before:int=port.stock[1]
 check(port.batches==batches,"No early output")
 w.advance(1,2)
 check(port.batches==batches+1 and port.stock[1]==before+4,"Complete batch at exact deadline outside observed region")
 var small:=Director.new();small.jobs.clear()
 small.ports["0"].stock=[9,8,10];small.post_jobs()
 check(small.jobs["0"].units==1 and small.supply_gap(0,0)==0,"Only order one unit for a one-unit shortage")
 var full:Dictionary={"stock":[10,31,10],"batch_due":0,"batches":0}
 w.Yard.tick(full,30,w.MAX_STOCK)
 check(full.batch_due==0 and full.stock==[10,31,10],"Output capacity checked before consuming inputs")
 var ambient:=Director.new();ambient.ports["0"].stock[2]=0
 ambient.advance(10800,3)
 check(ambient.ports["0"].batches>0 and ambient.ports["2"].batches>0 and ambient.ports["11"].batches>0,"NPC deliveries restart depleted yard without captain")
 var legacy:=Director.new()
 var key:String=legacy.jobs.keys()[0];var job:Dictionary=legacy.jobs[key]
 legacy.load_freight(key,job.source)
 var old:Dictionary=JSON.parse_string(JSON.stringify(legacy.snapshot()));old.schema=2
 for row:Dictionary in old.jobs.values():row.erase("units")
 for row:Dictionary in old.ports.values():row.erase("batches");row.erase("batch_due")
 var upgraded:=Director.upgrade_save(JSON.parse_string(JSON.stringify(old)))
 check(Director.valid_save(upgraded) and old.schema==2,"Migrate untouched previous snapshot")
 small.restore(upgraded)
 check(small.manifest()==key and small.jobs[key].units==4 and small.ports["0"].batch_due==0,"Legacy loaded lot and warehouse retained")
 upgraded.jobs[key].erase("units");check(not Director.valid_save(upgraded),"New save rejects missing cargo quantity")
 if failures.is_empty():print("PASS: short lot through ship computer, in-transit stock, blocked recipe, timed production across reload, background NPC supply and old manifest migration.")
 quit(0 if failures.is_empty() else 1)
