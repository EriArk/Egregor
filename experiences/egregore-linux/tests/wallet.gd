# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
## Exercise live ship menus and save files with a deterministic dispatch peer.
var feed
var client

func quote(balance:int,cursor:int):
 feed.ready_manifest=true;feed.spending=true;feed.balance=balance
 feed.exchange_quote={"cursor":cursor,"cost":100,"sparks":10,"limit":10,"policy":"carrier-v1"}

func receipt(order:Dictionary,balance:int,request_id:=""):
 client._packet({"id":request_id if request_id!="" else feed.ticket,"result":{"player_id":"pilot","balance":balance,
  "amount":order.amount,"operation_id":order.operation_id,"cursor":order.cursor+order.amount}})

func run():
 h=load("res://main.tscn").instantiate();root.add_child(h)
 client=h.avatar_client
 client.unavailable.disconnect(h._identity_lost);client.disconnect_host()
 h.store.directory="user://wallet-"+str(Time.get_ticks_usec());h._load_profile("trial");h._pause(false)
 await frames(5)
 var pc=h.computer
 var wallet=pc.wallet
 var a=h.flight.avionics
 var world=a.world
 h.flight.reset(0)
 var legacy:Dictionary=world.snapshot()
 legacy.erase("bank_inflow");legacy.erase("pending_debit")
 check(world.valid_save(legacy),"Save from before payments")
 check(world.pay_local(0,30)==30,"Earn from a port")
 pc.open(2,2)
 check(pc.action.disabled and "60" in pc.notice.text,"Offline shows shortfall")
 client.set_process(false);client.active=true;client.profile_id=h.profile
 client.boarding_authorized=true;client.dispatch_enabled=true;client.dispatch_player="pilot"
 client.inventory={"sparks":12};client.pending.clear()
 feed=pc.captain_freight
 feed.account_id="pilot";feed.profile=h.profile;feed.balance=260;feed.ready_manifest=true
 check(wallet.total()==30,"Old server offers no unsupported purchases")
 quote(260,0);feed.changed.emit()
 check(wallet.total()==290 and pc.account.text==wallet.caption(),"One balance")
 pc.activate()
 check("Confirm" in pc.action.text and client.pending.is_empty(),"Review before fitting")
 pc.activate();pc.activate()
 var order:Dictionary=world.pending_debit
 check(order.get("amount")==60 and client.pending.size()==1 and "scanner" not in a.installed,"Only the 60 credit difference leaves the account")
 if order.is_empty():quit(1);return
 check(client.pending[feed.ticket].method=="workshop.spend","Dedicated account dispatch request")
 client._packet({"id":feed.ticket,"error":{"code":"dispatch_timeout"}})
 check(wallet.pending() and not feed.exchange(1,0),"Unknown result remains reserved")
 var saved:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(h.store.path()))
 check(world.valid_save(saved.region_state),"Pending payment survives serialization")
 world.restore(saved.region_state)
 check(world.pending_debit.operation_id==order.operation_id,"Stable payment ID")
 wallet.retry_at=0;client.dispatch_player="another"
 check(not wallet.retry(),"Never replay on a different identity")
 client.dispatch_player="pilot"
 check(wallet.retry(),"Retry a lost receipt")
 h.store.writable=false
 receipt(order,200)
 check(wallet.pending() and world.bank_inflow==0 and world.captain_credits==30 and "scanner" not in a.installed,"Failed local delivery rolls back")
 h.store.writable=true;wallet.retry_at=0
 check(wallet.retry(),"Repeat delivery using the original order")
 var confirmed_id:String=feed.ticket
 receipt(order,200)
 check(not wallet.pending() and world.bank_inflow==60 and world.captain_credits==0 and "scanner" in a.installed,"Mixed purchase settles once")
 receipt(order,200,confirmed_id)
 check(world.valid_save(world.snapshot()) and world.bank_inflow==60 and client.inventory.sparks==12,"No duplicated deposit or Sparks")
 client.inventory.installed=["economiser"];client.workshop_changed.emit()
 check(a.installed==["economiser","scanner"],"Account kit and ship fitting coexist")
 pc.close()
 h._outside(true)
 quote(200,60)
 h.passage_action("buy",-1,0)
 order=world.pending_debit
 check(order.get("amount")==8,"Transit can run on confirmed earnings alone")
 if order.is_empty():quit(1);return
 receipt(order,192)
 check(world.passage.get("phase")=="booked","Paid ticket")
 h.passage_action("cancel",-1,0)
 quote(192,68)
 check(wallet.total()==200 and feed.balance==192 and world.valid_save(world.snapshot()),"Full fare refund without producing exchangeable credits")
 h._outside(false)
 a.fuel=20
 check(wallet.service_price()==20,"Fuel quote")
 a.service()
 order=world.pending_debit
 check(order.get("amount")==12,"Cockpit draws refunded credits first")
 if order.is_empty():quit(1);return
 client._packet({"id":feed.ticket,"error":{"code":"credit_quote_changed"}})
 check(not wallet.pending() and world.captain_credits==8 and a.fuel==20,"Stale price leaves ship unchanged")
 quote(192,68)
 a.service();receipt(world.pending_debit,180)
 check(a.fuel==a.TANK and world.valid_save(world.snapshot()),"Cockpit service paid")
 saved=JSON.parse_string(FileAccess.get_file_as_string(h.store.path()))
 a.fresh(saved.flight,saved.region_state)
 check(a.world.bank_inflow==80 and a.world.captain_credits==0 and "scanner" in a.installed and "economiser" in a.installed,"Reload keeps the paid fitting and debits")
 # Undocking while waiting must not repair in space or spend the shortfall twice.
 quote(180,80)
 a.fuel=60;a.service();order=a.world.pending_debit
 check(order.get("amount")==10,"Service before departure")
 if order.is_empty():quit(1);return
 h.flight.mode=h.flight.Mode.FLYING
 receipt(order,170)
 quote(170,90)
 check(a.fuel==60 and wallet.total()==180 and a.world.captain_credits==10 and a.world.valid_save(a.world.snapshot()),"Moved before receipt, no forced service or lost credits")
 h.flight.reset(0)
 a.service()
 check(a.fuel==a.TANK and a.world.captain_credits==0 and feed.ticket=="" and wallet.total()==170,"Settled credit available at the next dock")
 check(wallet.purpose_for("scanner")=="scanner" and wallet.purpose_for("radiator")=="outfitting","Retain the original receipt names")
 check("Update" in wallet.pay("radiator",0) and not wallet.pending() and feed.ticket=="","An older server cannot start an unsupported debit")
 feed.outfitting=true
 check(wallet.pay("radiator",0)==wallet.PENDING,"Fit from account earnings")
 order=a.world.pending_debit
 check(order.get("amount")==160 and order.get("purpose")=="radiator" and a.world.valid_save(a.world.snapshot()),"Account order remembers the exact local module")
 if order.is_empty():quit(1);return
 receipt(order,10)
 check(feed.balance==10 and not feed.ready_manifest,"Receipt updates balance and invalidates the old spending quote")
 quote(10,250)
 check("radiator" in a.installed and not wallet.pending() and wallet.total()==10 and a.world.valid_save(a.world.snapshot()),"Fit from confirmed account credits once")
 check(a.world.pay_local(0,450)==450,"Save toward the Bison")
 feed.vessels=true
 check(wallet.pay("bison",0)==wallet.PENDING,"Shipyard uses both balances")
 order=a.world.pending_debit
 if order.is_empty():quit(1);return
 client._packet({"id":feed.ticket,"error":{"code":"dispatch_timeout"}})
 saved=JSON.parse_string(FileAccess.get_file_as_string(h.store.path()))
 a.world.restore(saved.region_state)
 wallet.retry_at=0
 check(wallet.retry() and a.world.pending_debit.operation_id==order.operation_id,"Resume the same vessel purchase")
 receipt(order,0)
 check(h.store.parked.has("bison") and not wallet.pending() and a.world.captain_credits==0,"Reserve a single hull on receipt")
 client.disconnect_host()
 print("Wallet failures ",errors.size());quit(int(not errors.is_empty()))
