# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A temporary basket for one counter and one account. Only confirmed receipts
## remove units. An uncertain response must go through the host's recovery flow.
const LIMIT=24
const PATH="EGREGORE_CART"
var lines:Dictionary={}
var phase:="browse"
var message:=""
var request:=""
var token:=""
var player:=""
var received:=0
var deadline:=0
var legacy_key:=""
var plans:=false
var stall:=0

func reset():
 if request!="" and phase in ["quoting","review"]:command("cancel")
 lines.clear();request="";token="";player="";received=0;phase="browse"
 legacy_key="";message="";plans=false;stall=0

func units()->int:
 var n:=0
 for row in lines.values():n+=row.count
 return n

func total()->int:
 var n:=0
 for row in lines.values():n+=row.price*row.count
 return n

static func repeatable(row:Dictionary)->bool:
 return row.kind in ["food","material","upgrade"]

static func same(a:Dictionary,b:Dictionary)->bool:
 for key in ["id","sku","kind","title","price"]:
  if a.get(key)!=b.get(key):return false
 return true

func change(offer:Dictionary,step:int)->bool:
 if phase!="browse":return false
 message=""
 var key:String=offer.id
 var n:int=lines.get(key,{}).get("count",0)+step
 if n<=0:lines.erase(key);return true
 if step>0:
  if offer.get("owned",false) or int(offer.price)<=0:return false
  if units()>=LIMIT or n>9:
   message="Up to 9 of each item and 24 per order.";return false
  if n>1 and not repeatable(offer):return false
  if offer.kind=="garment":
   var sku:String=offer.sku
   for other in lines.values():
    if other.sku.get_slice(".",0)==sku.get_slice(".",0) and (sku.ends_with(".set") or other.sku.ends_with(".set")):
     message="Buy the outfit as a set or piece by piece.";return false
 if not lines.has(key):lines[key]=offer.duplicate(true)
 lines[key].count=n
 return true

func reconcile(items:Array):
 if phase!="browse":return
 for key in lines.keys():
  var i:=items.find_custom(func(r):return r.id==key)
  if i<0 or items[i].get("owned",false) or not same(items[i],lines[key]):
   lines.erase(key)
   message="Stock changed. See what’s left in your basket."

func command(op:String):
 var cmd={"id":request,"op":op}
 if op=="quote":
  var items:=[]
  for line in lines.values():
   var row={"offer":line.id,"count":line.count,"price":int(line.price),"title":line.title,"kind":line.kind}
   if line.has("sku"):row.sku=line.sku
   if stall>0:
    row.revision=line.revision;row.after=line.after
   items.append(row)
  if stall>0:cmd.slot=stall
  cmd.merge({"items":items,"player":player})
 elif op=="buy":cmd.merge({"token":token,"total":total()})
 print("egregore/basket "+JSON.stringify(cmd))

func start(id:String,blueprints:bool):
 if lines.is_empty() or phase!="browse" or id=="":return
 plans=blueprints;player=id;message="";received=0
 if plans or OS.get_environment(PATH)=="":phase="review";return
 request=Crypto.new().generate_random_bytes(12).hex_encode()
 phase="quoting";deadline=Time.get_ticks_msec()+20000
 command("quote")

func cancel():
 if phase not in ["review","quoting"]:return
 if request!="":command("cancel")
 request="";token="";phase="browse";message=""

func buy():
 if phase!="review":return
 phase="sending";deadline=Time.get_ticks_msec()+120000
 if request!="":command("buy")

func poll()->bool:
 if request.is_empty() or phase=="browse":return false
 if Time.get_ticks_msec()>deadline:
  if phase=="sending":phase="uncertain"
  else:cancel();message="Quote expired. Check the price again."
  return true
 var file:=FileAccess.open(OS.get_environment(PATH),FileAccess.READ)
 if not file:return false
 var reply=JSON.parse_string(file.get_as_text())
 if not reply is Dictionary:return false
 return accept_state(reply)

func accept_state(reply:Dictionary)->bool:
 if request=="" or reply.get("id")!=request:return false
 var state:String=reply.get("state","")
 if phase=="quoting" and state=="ready":
  token=reply.get("token","")
  if token=="" or int(reply.total)!=total():cancel();message="The price changed. Check the total again.";return true
  phase="review";deadline=Time.get_ticks_msec()+90000;return true
 if state not in ["sending","done","failed"]:return false
 var delivered:Array=reply.get("delivered",[])
 var before:=received
 if phase=="sending":
  for i in range(received,delivered.size()):
   if not acknowledge(delivered[i]):phase="uncertain";return true
  if received>before:deadline=Time.get_ticks_msec()+120000
 if state=="sending":return received!=before
 token="";request=""
 if state=="done" and lines.is_empty():phase="complete"
 elif reply.get("error")=="checkout_pending":phase="uncertain"
 else:phase="stopped";message=reason(reply.get("error",""))
 return true

func acknowledge(id:String)->bool:
 if not lines.has(id):return false
 received+=1;lines[id].count-=1
 if lines[id].count==0:lines.erase(id)
 return true

static func reason(code:String)->String:
 return {"offer_changed":"Stock or price changed. Check your order.","already_owned":"Already owned.",
  "market_closed":"This shop is offline.","quote_expired":"Quote expired. Check the price again.",
  "insufficient_sparks":"Not enough Sparks.","checkout_busy":"Another purchase is in progress.",
  "review_cancelled":"Order cancelled.","identity_changed":"Account changed."}.get(code,"Order stopped. Check the basket.")
