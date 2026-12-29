# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The room host routes by verified berth, even while piloting elsewhere.
## One visitor with loaded collision drives each rift and each occupied meadow.
## Peers never send scene paths, inventory entries, damage values or grants.
const Campus=preload("campus_net/campus.gd")
const B=preload("crown_bloom.gd")
const Rift=preload("rift_link.gd")
const Work=preload("shore_work.gd")
const INTERVAL=125
const EXPIRE=1800
var campus:=Campus.new()
var h
var net
var instance:=""
var host:=""
var crew:=false
var epoch:=""
var trip:=0
var site:=-1
var me:=""
var lead:=""
var grid_lead:=""
var actors:={}
var pending:={}
var members:={}
var drivers:={}
var next_send:=0
var last:=0
var round_id:=0
var stamp:=0
var rift=Rift.new()
var work=Work.new()
var fright:=0
var played:={}
var bell:=[0,0]
var rings:={}
var routed:=0

func setup(home):
 h=home;work.h=h
 for channel in [h.region_session.link,h.crew.net]:
  channel.records.received.connect(receive.bind(channel))

func reset_site(where:int):
 campus.reset()
 work.leave()
 var previously=lead;lead=""
 if previously and h.hare.visible:h.hare.reset_trail()
 if previously and h.garden.visible:h.garden.prepare_flowers()
 if previously and h.mine.visible:h.mine.sync_deposit()
 site=where;lead="";grid_lead="";actors={};pending={}
 rift=Rift.new();rift.r=h.echoes
 last=0;played.clear();rings.clear();bell=[0,0];fright=0;next_send=0

func update():
 var team=h.crew.bridge.field
 var private_land=team.site>=0 and (team.bridge.guest or team.bridge.crew.captain)
 var channel=h.crew.net if private_land else h.region_session.link
 var number=int(team.trip) if private_land else 0
 if not channel.admitted or channel.legacy or channel.releasing or not channel.linked or channel.members.size()<2 or (not private_land and (h.crew.bridge.guest or h.region_session.mode=="Solo")):
  channel=null;number=0
 if channel and h.get("echoes") and h.echoes.get("watch") and h.echoes.watch.active():
  h.echoes.watch.interrupt(h.echoes)
 if net!=channel or (net and (epoch!=net.generation or trip!=number or me!=net.visit or instance!=net.instance or host!=net.host)):
  reset_site(-1);members.clear();drivers.clear();work.reset()
  net=channel;epoch=net.generation if net else "";me=net.visit if net else ""
  instance=net.instance if net else "";host=net.host if net else ""
  trip=number;crew=private_land;stamp=0;round_id=0
 if not net:return
 var where=h.visit_berth() if h.outside and not h.fold_space and not h.riding and not h.eva.active else -1
 if crew and where!=team.site:where=-1
 if where!=site:reset_site(where)
 var now=Time.get_ticks_msec()
 if last and now-last>EXPIRE:reset_site(site)
 if work.kind and now>=work.until:work.leave();h.notify("Connection lost · try again")
 if now<next_send:return
 next_send=now+INTERVAL
 if site>=0:
  round_id+=1
  var up=sample()
  if net.is_host():register_peer(me,up,now)
  else:send_packet(net.host,{"shore":up})
 elif net.is_host():members.erase(me)
 if net.is_host():route(now)

func grid()->String:
 return ("fauna3/"+h.wildlife.grid_id).sha256_text().left(16) if h.wildlife.group and h.wildlife.berth==site else ""

func sample()->Dictionary:
 var playing=h.kit.available() and h.walker.vitals.health>0
 var flags=int(playing)+2*int(h.walker.is_on_floor())+4*int(h.walker.velocity.length_squared()>4.62)+8*int(h.paused)
 var area=grid()
 var packet={"b":site,"n":round_id,"g":area,"p":[flags,fright,rift.open_id]+bell,"i":rift.input(playing),"w":work.input()}
 if area and h.wildlife.cut_lane>=0 and Time.get_ticks_msec()<h.wildlife.cut_until:packet.cut=[h.wildlife.cut_serial,h.wildlife.cut_lane]
 var land=h.wildlife.ranges
 if land and land.initialized and h.wildlife.berth==site:
  if land.struck and Time.get_ticks_msec()<land.strike_until:packet.silk=land.struck
  if me==lead and actors.size()>1 and round_id%8==0:packet.bio=land.model.snapshot()
 if me==lead and actors.size()>1:
  if h.hare.visible:packet.h=h.hare.snapshot()
  if h.echoes.gate and not h.echoes.stage_pending:packet.r=rift.frame()
  if h.flight.ranch and site==h.flight.ranch_berth:
   var ranch=h.flight.ranch
   packet.y=[ranch.flocks[0].snapshot(ranch.clock),ranch.flocks[1].snapshot(ranch.clock)]
 if area and me==grid_lead:
  for id in actors:
   if id!=me and actors[id].g==area:
    packet.f=h.wildlife.snapshot()
    break
 campus.capture(self,packet)
 return packet

func at_site(id:String,where:int)->bool:
 if id==me:return site==where
 if not net.members.has(id):return false
 if crew:
  var p=h.crew.bridge.field.shore_pose(id)
  return p and where==h.crew.bridge.field.site and int(p[10][0])==trip
 var p=net.poses.get(id,[])
 return p.size()>=7 and p[0]==2 and int(p[1])==where and (p.size()==7 or where==B.SITE)

func point(id:String)->Vector3:
 if id==me:return h.walker.global_position
 if crew:
  var p=h.crew.bridge.field.shore_pose(id)
  if p:return Vector3(p[1],p[2],p[3])
 else:
  var p=net.poses.get(id,[])
  if p.size()>=7 and p[0]==2 and p[1]==site:
   return h.flight.to_global(h.flight.BERTHS[site]+Vector3(p[2],p[3],p[4]))
 return Vector3.INF

func send_packet(id:String,packet:Dictionary):
 var io=net.records.links.get(id)
 if not io or not io.connected or io.credit>=2:return
 packet.epoch=epoch;packet.trip=trip
 var raw=JSON.stringify(packet).to_utf8_buffer()
 # Drop cosmetic details before an input, claim or combat acknowledgement.
 var body=packet.get("land",packet.get("shore"))
 # actor_rows is shared by all recipients, including the local driver.
 if raw.size()>8192 and body.get("b")==Campus.Channel.BERTH:
  body=body.duplicate()
  if packet.has("land"):
   packet.land=body
   body.a=body.a.duplicate()
   for peer in body.a:
    body.a[peer]=body.a[peer].duplicate()
    body.a[peer].erase("c")
    body.a[peer].erase("badge")
  else:
   packet.shore=body
   body.erase("c")
   body.erase("badge")
  raw=JSON.stringify(packet).to_utf8_buffer()
 for key in ["bio","f","y","h","r"]:
  if raw.size()<=8192:break
  if body.erase(key):raw=JSON.stringify(packet).to_utf8_buffer()
 if raw.size()<=8192:net.records.send(id,Marshalls.raw_to_base64(raw))

func receive(id:String,packet:Dictionary,channel):
 if not net or channel!=net or not net.admitted or net.releasing or net.legacy or not net.linked:return
 if id==me or me!=net.visit or epoch!=net.generation or instance!=net.instance or host!=net.host:return
 if packet.get("epoch")!=epoch or packet.get("trip")!=trip or not net.members.has(id):return
 if net.is_host():
  if packet.get("shore") is Dictionary:register_peer(id,packet.shore,Time.get_ticks_msec())
 elif id==net.host and packet.get("land") is Dictionary:
  accept(packet.land)

static func valid_input(a)->bool:
 if not a is Dictionary or not B.integers(a.get("p"),5) or a.p[3]<0 or a.p[4]<0 or a.p[4]>1 or a.p[0]<0 or a.p[0]>15 or a.p[1]<0 or a.p[2]<0:return false
 if not B.valid_input(a.get("i")) or not Work.valid(a.get("w")):return false
 if a.has("silk") and (not B.integers(a.silk,2) or a.silk[0]<1 or a.silk[0]>60000 or a.silk[1]<0 or a.silk[1]>=80):return false
 if a.has("cut") and (not B.integers(a.cut,2) or a.cut[0]<1 or a.cut[0]>60000 or a.cut[1]<0 or a.cut[1]>3):return false
 return a.get("g") is String and a.g.length()<=16

func register_peer(id:String,a:Dictionary,now:int):
 if not B.integers([a.get("b"),a.get("n")],2) or a.b<0 or a.b>=h.flight.BERTHS.size() or a.n<=0:return
 if not at_site(id,int(a.b)) or not valid_input(a):return
 if members.has(id) and members[id].n>=a.n:return
 # Only forward bounded pieces, and only from the elected driver.
 var row={"b":int(a.b),"n":int(a.n),"at":now,"i":a.i,"p":a.p,"g":a.g,"w":a.w}
 if a.has("cut"):row.cut=a.cut
 if a.has("silk"):row.silk=a.silk
 if a.get("bio") is String and a.bio.length()<=336:row.bio=a.bio
 const LIMITS={"h":1800,"r":3900,"f":600,"y":800}
 for k in LIMITS:
  var chunk=a.get(k)
  if chunk==null:continue
  if k=="r" and not chunk is Dictionary:continue
  if k!="r" and not chunk is Array:continue
  if JSON.stringify(chunk).to_utf8_buffer().size()<=LIMITS[k]:row[k]=chunk
 Campus.relay(row.b,a,row,crew and id!=net.host,Campus.PassShow.group(net) if a.has("badge") else "")
 members[id]=row

func elect(key:String,ids:Array,chosen:Dictionary)->String:
 var owner=drivers.get(key,"")
 if owner not in ids or (int(members[owner].p[0])&8):
  owner=ids[0]
  for id in ids:
   if not (int(members[id].p[0])&8):owner=id;break
 chosen[key]=owner
 return owner

func route(now:int):
 var sites={}
 for id in members.keys():
  var row=members[id]
  if now-row.at>EXPIRE or not at_site(id,row.b):members.erase(id);continue
  if not sites.has(row.b):sites[row.b]=[]
  sites[row.b].append(id)
 var chosen={}
 routed+=1
 work.expire(now,members)
 for berth in sites:
  var ids=sites[berth]
  var owner=elect(str(berth),ids,chosen)
  var actor_rows={}
  var cells={}
  for id in ids:
   var row=members[id]
   actor_rows[id]={"p":row.p,"i":row.i,"g":row.g,"w":row.w}
   Campus.relay(berth,row,actor_rows[id],false,Campus.PassShow.group(net) if row.has("badge") else "")
   if row.has("silk"):actor_rows[id].silk=row.silk
   if row.has("cut"):actor_rows[id].cut=row.cut
   if row.g:
    if not cells.has(row.g):cells[row.g]=[]
    cells[row.g].append(id)
  var tasks=work.assign(berth,actor_rows,now)
  var flock={}
  for key in cells:flock[key]=elect(str(berth)+"/"+key,cells[key],chosen)
  for id in ids:
   var key=members[id].g
   var animal=flock.get(key,"")
   var down={"b":berth,"t":routed,"l":owner,"a":actor_rows,"w":tasks,"g":animal}
   if owner!=id:
    for tag in ["r","h","y","bio"]:
     if members[owner].has(tag):down[tag]=members[owner][tag]
   if animal and animal!=id and members[animal].has("f"):down.f=members[animal].f
   if id==me:accept(down)
   else:send_packet(id,{"land":down})
 drivers=chosen

func accept(d:Dictionary):
 if site<0 or d.get("b")!=site or not B.integers([d.get("t")],1) or d.t<=stamp:return
 if not d.get("a") is Dictionary or d.a.size()>4 or not d.a.has(me) or not d.a.has(d.get("l")):return
 var rows:Dictionary=d.a.duplicate()
 for id in d.a:
  if not id is String or id.length()>40 or not valid_input(d.a[id]):return
  if d.a[id].has("c") or d.a[id].has("badge"):
   rows[id]=d.a[id].duplicate()
   rows[id].erase("c")
   rows[id].erase("badge")
   if net and net.members.has(id):
    Campus.relay(site,d.a[id],rows[id],crew and id!=net.host,Campus.PassShow.group(net) if d.a[id].has("badge") else "")
 if not d.get("g") is String or (d.g and not d.a.has(d.g)) or not Work.valid_result(d.get("w")):return
 stamp=int(d.t);last=Time.get_ticks_msec()
 var first=not lead
 if lead!=d.l:
  played.clear();rings.clear()
  for id in d.a:
   played[id]=int(d.a[id].p[1]);rings[id]=int(d.a[id].p[3])
 lead=d.l;grid_lead=d.g;actors=rows
 if first and h.hare.visible and not h.hare.animal.visible:h.hare.reset_trail()
 pending=d.duplicate();pending.a=rows

func physics():
 if site<0 or not lead or site!=h.visit_berth() or not h.outside:return
 if pending:
  var d=pending;pending={}
  if me!=lead:
   if d.get("bio") is String and d.bio.length()<=336 and h.wildlife.ranges:h.wildlife.ranges.pending=d.bio
   if h.hare.visible and d.get("h") is Array:h.hare.follow(d.h)
   if h.echoes.gate and d.get("r") is Dictionary:rift.follow(d.r)
   if h.flight.ranch and site==h.flight.ranch_berth and d.get("y") is Array and d.y.size()==2:
    for i in 2:h.flight.ranch.flocks[i].follow(d.y[i],h.flight.ranch.clock)
  if grid_lead and me!=grid_lead and d.a[me].g==grid() and d.get("f") is Array:
   h.wildlife.follow(d.f)
  work.apply(d.w)
  if me==lead and h.flight.ranch and site==h.flight.ranch_berth:
   var ranch=h.flight.ranch
   for id in actors:
    var a=actors[id].p
    if int(a[3])<=rings.get(id,0):continue
    rings[id]=int(a[3])
    var action=ranch.Plan.CALL[int(a[4])]
    var p=point(id)
    if p.is_finite() and p.distance_to(ranch.target(action))<3.:
     ranch.ring(h,action,true)
 if me==lead and h.hare.visible:
  for id in actors:
   if id==me:continue
   var p=point(id)
   if not p.is_finite():continue
   var a=actors[id].p
   var startled=int(a[1])>int(played.get(id,0))
   played[id]=int(a[1])
   if (int(a[0])&4 or startled) and h.hare.animal.global_position.distance_to(p)<4.6:
    h.hare.spook(p)
