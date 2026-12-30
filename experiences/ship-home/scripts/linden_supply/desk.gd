# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Private correspondence in the existing album. The paper and the
## current order have separate identities. Only the board takes a job.
const Proof=preload("proof.gd")
const Schedule=preload("../linden_plans/schedule.gd")
const L=Schedule.L
const KEY:="linden-supply"
const HUB:=Proof.HUB
const WAIT:={"storage":"No storage space","supply":"No stock for export","budget":"Over budget",
 "busy":"Carriers busy","fuel":"Fuelling problem","margin":"Trip would not pay"}

static func t(key:String)->String:
 return L.t(key,"linden-supply")

static func name_at(site:int)->String:
 return Proof.R.CONTACTS[site].name

static func carrier(w,who:int)->String:
 return L.t("Your ship","voyage") if who==w.CAPTAIN else name_at(who)

static func card(part:String,title:String,sub:String,body:String,cta:="")->Dictionary:
 return {"id":KEY+"/"+part,"key":KEY,"letter":part,"name":title,"measure":sub,
  "body":body,"cta":cta,"symbol":"chat","choice":-1,"step":-1,"quay":true,"correspondence":true}

# Quantity belongs to the cargo. Keep the place names on the route line.
static func waybill(job:Dictionary,caption:="Parts for the archive · %d")->String:
 return t(caption)%job.units+"\n"+name_at(job.source)+" → "+name_at(HUB)

static func letter(note:Dictionary)->Dictionary:
 var text:=t("I was still waving Iris off to the atoll with our records when the storekeeper hollered we were short of parts for the next shift. Going our way? Ask dispatch if they still need a lift.")+"\n"+waybill(note)
 if note.credit!="":text=t("Thanks for helping with Linden.")+" "+text
 return card("letter",t("From the archive quay"),name_at(HUB)+"  ·  "+Schedule.clock_text(note.posted),text)

static func inbox(pc)->void:
 var note:Variant=pc.ship.flight.avionics.world.get("linden_supply")
 if not note is Dictionary or not note.has("posted"):return
 var row:=letter(note)
 row.merge({"rank":2,"tag":"Linden","sender":row.name,"port":name_at(HUB),"withdrawn":false})
 # The shelf is an index. Keep the full letter for its reading spread.
 row.body=waybill(note)+"\n"+t("Quay log")+"  ·  "+Schedule.clock_text(note.sent)+"\nIris → "+name_at(Proof.ATOLL)
 row.cta=L.t("Read letter","services-paper")
 pc.items.append(row)

static func slip(note:Dictionary)->Dictionary:
 var body:=t("Iris → Glass Atoll · %s\nArchive crates · %d")%[Schedule.clock_text(note.sent),note.crates]
 body+="\n"+t("Parts used · %d\nRecords packed · %d")%[note.used,note.made]
 body+="\n"+t("Parts order")+"  ·  "+Schedule.clock_text(note.born)+"\n"+waybill(note)
 return card("slip",t("Quay log"),Schedule.t(Proof.Line.PLANS[note.plan].title)+"  ·  "+Schedule.clock_text(note.posted),body)

static func after(w,note:Dictionary)->Dictionary:
 var title:=t("After the letter")
 if not note.has("shift"):
  return card("shift",title,name_at(HUB),t("We haven’t packed records with a full set of parts since the letter."))
 var shift:Dictionary=note.shift
 var body:=t("First shift with a full set.\nRecords packed · %d\nParts used · %d")%[shift.made,Proof.cost(w)]
 var left:=Proof.cost(w)
 for item:Dictionary in shift.inputs:
  body+="\n"+carrier(w,item.carrier)+"  ·  "+name_at(item.source)+" × "+str(item.used)
  left-=item.used
 if left>0:body+="\n"+t("Other stock")+" × "+str(left)
 return card("shift",title,Schedule.clock_text(shift.at)+"  ·  "+name_at(HUB),body)

static func at_board(pc,w,job:Dictionary)->bool:
 if job.is_empty() or pc.ship.crew.bridge.guest or pc.visiting() or pc.access.local_only() or pc.use_shared_freight():return false
 var port:int=pc.freight_port()
 if port not in [job.source,HUB] or pc.local_port()!=port:return false
 if job.owner==w.CAPTAIN:return w.cargo_contract()==str(HUB)
 if job.phase!="open" or w.cargo_contract()!="" or w.trade_office.aboard() or w.workshop.aboard():return false
 return w.available_credits(HUB,true)>=w.purchase_total(job)

static func current(pc,w,note:Dictionary)->Dictionary:
 var port:Dictionary=w.ports[str(HUB)]
 var job:=Proof.order(w)
 var available:=Proof.free_parts(w)
 var need:=Proof.cost(w)
 var body:=t("Parts · %d in stock, %d free, %d per shift.")%[port.stock[Proof.PARTS],available,need]
 var ferry:int=w.transit.incoming(HUB,Proof.PARTS)
 if ferry>0:body+="\n"+t("Parts on the ferry · %d")%ferry
 var other:int=w.trade_office.incoming(HUB,Proof.PARTS)+w.company.incoming(HUB,Proof.PARTS,w.PORTS)+w.workshop.incoming(HUB,Proof.PARTS,w.PORTS)
 if other>0:body+="\n"+t("Parts on other orders · %d")%other
 var sub:=t("Short by %d")%(need-available) if available<need else t("Enough parts for a shift")
 if job.is_empty():
  var wait:Dictionary=port.get("freight_wait",{})
  body+="\n"+t("No parts order on the board.")
  if wait.get("good")==Proof.PARTS and WAIT.has(wait.reason):body+="\n"+t(WAIT[wait.reason])
  return card("now",t("Local dispatch"),sub,body)
 var same:bool=job.source==note.source and job.born==note.born and job.units==note.units
 body+="\n"+waybill(job,"Parts on the original order · %d" if same else "Parts on the new order · %d")
 if job.phase=="open":body+="\n"+t("Open for pickup")
 else:
  var status:=t("Reserved" if job.phase=="claimed" else "On board")
  if w.ships.get(str(job.owner),{}).get("phase")=="distress":status=t("Distress call")
  body+="\n"+status+"  ·  "+carrier(w,job.owner)
 var row:=card("now",t("Local dispatch"),sub,body,t("View order") if at_board(pc,w,job) else "")
 row.offer=[w.Board.freight_id(job),job.phase,job.owner,job.units,job.fee,job.goods_value]
 return row

static func read(pc)->bool:
 var w=pc.ship.flight.avionics.world
 var note:Variant=w.get("linden_supply")
 if not note is Dictionary or not note.has("posted"):return false
 pc.latest_label.text=name_at(HUB)+"  ·  "+t("Local records")
 pc.items.append(letter(note))
 pc.items.append(current(pc,w,note))
 pc.items.append(slip(note))
 pc.items.append(after(w,note))
 return true

# The album calls this only while reading this letter. Do not rebuild the
# book or move the cursor on an ordinary clock tick.
static func refresh(pc)->void:
 if pc.items.size()!=4 or not pc.items[0].get("quay",false):return
 var w=pc.ship.flight.avionics.world
 var note:Dictionary=w.linden_supply
 if pc.ship.crew.bridge.guest or not note.has("posted"):
  pc.refresh()
  return
 var live:=current(pc,w,note)
 var result:=after(w,note)
 if live==pc.items[1] and result==pc.items[3]:return
 pc.items[1]=live
 pc.items[3]=result
 pc.draw_selection()

static func activate(pc,row:Dictionary)->void:
 var w=pc.ship.flight.avionics.world
 if pc.ship.crew.bridge.guest or not w.linden_supply.has("posted"):return
 if pc.page==pc.LETTERS and row.letter=="letter":
  pc.reply_back=pc.page
  pc.letter_key=KEY
  pc.memory[pc.REPLY]=0
  pc.select_page(pc.REPLY)
 elif pc.page==pc.REPLY and pc.letter_key==KEY and row.letter=="now" and row.cta!="":
  if row!=current(pc,w,w.linden_supply):
   refresh(pc)
   return
  pc.remember_service(pc.BOARD)
  pc.open_deck_station("freight-"+str(HUB))
