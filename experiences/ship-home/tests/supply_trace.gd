# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const World=preload("res://scripts/region_director.gd")
var errors:=0

func check(ok:bool,label:String) -> void:
 if ok:return
 push_error(label)
 errors+=1

func yard(samples:=0,provisions:=4):
 var w:=World.new()
 w.jobs.clear()
 w.ports["0"].stock=[provisions,4,samples]
 w.ports["15"].stock[2]=18
 # Keep the same supplier even on the second short lot.
 w.ports["8"].stock[2]=0
 return w

func deliver(w,count:int,carrier:int) -> String:
 var job:Dictionary=w.freight_offer(0,2,count)
 var key:String=w.Board.freight_id(job)
 var sender:Dictionary=w.ports[str(job.source)]
 var recipient:Dictionary=w.ports["0"]
 var prior:int=sender.credits
 var budget:int=recipient.credits
 var fee:int=w.captain_credits
 w.jobs["0"]=job
 check(w.claim_freight(job,carrier),"Claim")
 check(w.freight_held(0)==w.purchase_total(job) and recipient.credits==budget,"Hold stays within the port balance")
 check(w.pay_local(0,budget-w.freight_held(0)+1)==0,"Cannot spend the hold")
 check(w.collect_lot(job,carrier,job.source),"Load")
 var stale:=job.duplicate()
 check(not w.supply.lots.has(key) and not w.settle_freight(stale,carrier,0),"Loading and stale copies cannot produce a receipt")
 if carrier==w.CAPTAIN:
  check(w.unload_freight("0",0,"bison"),"Unload")
  check(w.captain_credits==fee+job.fee and w.supply.lots[key].hull=="bison","Actual hull and fee")
 else:
  check(w.settle_freight(job,carrier,0),"NPC unload")
  w.jobs.erase("0")
  check(w.captain_credits==fee,"No captain fee for NPC delivery")
 check(not w.settle_freight(stale,carrier,0) and not w.unload_freight("0",0),"No replay")
 check(sender.credits==prior+job.goods_value and recipient.credits==budget-job.goods_value-job.fee,"One transfer for goods and freight")
 check(World.valid_save(w.snapshot()) and w.bank_inflow==0,"Balanced local payment")
 if count==2 and carrier==w.CAPTAIN:
  print("QUOTE ",[job.source,job.dest,count,job.fee,job.goods_value,recipient.credits,sender.credits,w.captain_credits])
 return key

func credited(w) -> int:
 return w.news.filter(func(row):return row.text.contains("with supplies you delivered")).size()

func _initialize() -> void:
 var w=yard()
 var first:=deliver(w,1,World.CAPTAIN)
 check(w.news.back().text.contains("Still need 1"),"Real shortage")
 w.advance(30,0)
 check(w.ports["0"].batch_due==0 and w.supply.lots[first].left==1 and credited(w)==0,"Partial lot waits for the next input")
 # A new posted order is still open at this checkpoint. Replace the
 # unclaimed quote with a short, funded NPC load for the same recipient.
 w.jobs.erase("0")
 var second:=deliver(w,1,3)
 w.advance(30,0)
 var shift:Dictionary=w.supply.batch(0,60)
 check(shift.get("done")==-1 and shift.inputs.size()==2 and credited(w)==0,"Mixed shift starts without premature output")
 var saved:Dictionary=JSON.parse_string(JSON.stringify(w.snapshot()))
 check(World.valid_save(saved),"JSON in mid-production")
 var copy:=World.new();copy.restore(saved)
 copy.advance(60,2)
 var done:=copy.supply.batch(0,60)
 check(done.get("done")==120 and done.made==4 and done.inputs.size()==2,"Two lots, one release")
 check(done.inputs[0].lot==first and done.inputs[1].lot==second and credited(copy)==1,"Carrier order and one effect")
 check(World.valid_save(copy.snapshot()),"Reloaded shift balances")
 var corrupt:=saved.duplicate(true)
 corrupt.supply_lots[0].runs[0].used=2
 check(not World.valid_save(corrupt),"Excess withdrawal rejected")
 corrupt=saved.duplicate(true);corrupt.supply_lots.append(corrupt.supply_lots[0])
 check(not World.valid_save(corrupt),"Duplicate lot rejected")
 saved.erase("supply_lots")
 check(World.valid_save(saved),"Old profiles still load")
 copy.restore(saved);copy.advance(60,2)
 check(copy.supply.lots.is_empty() and credited(copy)==0,"No invented legacy provenance")
 w=yard(1)
 var split:=deliver(w,3,World.CAPTAIN)
 w.advance(90,0)
 check(w.supply.lots[split].runs[0].used==1 and w.supply.lots[split].runs[1].used==2,"Older stock first and same-tick restart")
 w.advance(60,1)
 check(credited(w)==2 and World.valid_save(w.snapshot()),"One receipt can supply two different shifts")
 w=yard()
 deliver(w,2,3);w.advance(90,2)
 check(credited(w)==0 and w.supply.batch(0,30).made==4,"NPC-only production")
 w=yard()
 var moved:=deliver(w,2,World.CAPTAIN)
 w.ports["0"].stock[2]-=2;w.supply.draw(0,2,2)
 w.advance(90,2)
 check(w.supply.lots[moved].moved==2 and credited(w)==0 and World.valid_save(w.snapshot()),"Export is not production")
 # A visiting team starts the batch, then leaves. Keep the trip as
 # it stood when the inputs were actually withdrawn.
 w=yard()
 deliver(w,2,World.CAPTAIN)
 var team:Dictionary=w.Service.departure(15,0)
 check(team.dest==0,"Shift origin")
 w.departures["15"]=team.slot
 w.duty["0"]={"origin":15,"slot":team.slot,"seats":team.seats,"until":45}
 w.advance(60,1)
 var fast:Dictionary=w.supply.batch(0,30)
 check(fast.get("origin")==15 and fast.get("slot")==team.slot and fast.done==60 and w.duty.is_empty(),"Workforce attributed at start")
 var log:Dictionary=JSON.parse_string(JSON.stringify(w.snapshot()))
 check(World.valid_save(log),"Finished shift with a team")
 log.supply_lots[0].runs[0].origin=1
 check(not World.valid_save(log),"Reject invented workforce")
 if errors==0:print("PASS: receipt, shortage, mixed and split shifts, price, re-export, reload and duplicate rejection")
 quit(int(errors>0))
