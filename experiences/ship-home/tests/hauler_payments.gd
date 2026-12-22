# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const World=preload("res://scripts/region_director.gd")
var failures:=0

func check(ok:bool,label:String) -> void:
 if not ok:
  push_error(label);failures+=1

func _initialize() -> void:
 var w:=World.new()
 w.jobs.clear()
 var source:Dictionary=w.ports["15"]
 var buyer:Dictionary=w.ports["0"]
 buyer.stock=[6,2,0];source.stock[2]=18;w.ports["8"].stock[2]=0
 buyer.credits+=source.credits;source.credits=0
 var lot:=w.freight_offer(0,2,2)
 var id:=w.Board.freight_id(lot)
 var initial:int=buyer.credits
 w.jobs["0"]=lot
 check(lot.source==15 and lot.goods_value==32 and lot.fee==12,"Fund production through the purchase, not the pilot fee")
 check(w.reserve_freight("0",15,id) and w.release_freight("0",id),"Release unfetched cargo")
 check(source.credits==0 and buyer.credits==initial,"No money on quotes or cancellation")
 check(w.load_freight("0",15) and not w.unload_freight("0",15) and source.credits==0,"Wrong destination never pays")
 check(w.unload_freight("0",0) and not w.unload_freight("0",0),"Only one settlement")
 check(source.credits==32 and w.captain_credits==12 and buyer.credits==initial-44,"Exact receipt, no pilot unloading fee")
 check(World.valid_save(w.snapshot()),"Balanced ledger")
 source.stock[1]=0;buyer.stock[1]=18
 check(not w.freight_offer(15,1,2).is_empty(),"Producer can buy supplies again")
 var truck:Dictionary=w.ships["3"]
 var tank:int=w.HAULER_TANK*buyer.pump_price
 truck.credits=tank+3
 var money:int=buyer.credits
 check(w.pay_handling(truck,lot)==3 and truck.credits==tank and buyer.credits==money+3,"Leave a full tank in working capital")
 check(w.pay_handling(truck,lot)==0 and truck.credits==tank and buyer.credits==money+3,"Preserve fuel reserve")
 if not failures:print("PASS: producer recovery, cancellation, one settlement, full pilot fee and hauler fuel reserve")
 quit(int(failures>0))
