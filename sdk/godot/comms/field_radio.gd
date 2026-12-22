# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A team radio is a dedicated Fluxer group call. Knowing a channel's name
## never grants access. Match the leader AND the exact accepted roster.
const PATH="/users/@me/channels"
const NAMES={"party":"Egregore · Party","crew":"Egregore · Crew"}
const MAX_AGE=45000
var link
var teams:={}
var rooms:={}
var active:=""
var pending:=""
var notice:=""
var _revision:=0
var _snapshot:=0
var _unfinished:={}

func clear():
 _revision+=1;pending="";active="";notice="";_snapshot=0
 teams={};rooms={};_unfinished={}

func _team(rows:Array,kind:String)->Dictionary:
 var owner=""
 var group=""
 var ids:Array=[]
 var labels={}
 for r in rows:
  if r.get("kind")!=kind:continue
  if not r.get("group_id") or (group and group!=r.group_id):return {}
  group=r.group_id
  var id=r.get("peer")
  if not link.snowflake(id) or id in ids or r.me!=(id==link.account):return {}
  if r.captain:
   if owner:return {}
   owner=id
  ids.append(id)
  labels[id]=str(r.name)
 if not owner or link.account not in ids or ids.size()<2 or ids.size()>4:return {}
 ids.sort()
 return {"owner":owner,"ids":ids,"labels":labels}

func update(rows:Array,stamp:int):
 var next={}
 for kind in NAMES:
  var team=_team(rows,kind)
  if team:next[kind]=team
 _snapshot=stamp
 for kind in NAMES:
  var old=teams.get(kind,{})
  var fresh=next.get(kind,{})
  if old.get("owner")==fresh.get("owner") and old.get("ids")==fresh.get("ids"):continue
  if kind==pending:cancel()
  if kind==active:
   teams=next
   link.hang_up("Team changed. Rejoin voice with the new roster.")
   return
 teams=next

func fresh()->bool:
 return _snapshot>0 and Time.get_ticks_msec()-_snapshot<MAX_AGE

func cancel():
 _revision+=1;pending="";notice=""

func channel(c:Dictionary)->Dictionary:
 if c.get("type")!=3 or not link.snowflake(c.get("id")) or not link.snowflake(c.get("owner_id")):return {}
 if not c.get("recipients") is Array:return {}
 var ids=[link.account]
 for peer in c.recipients:
  if not peer is Dictionary or not link.snowflake(peer.get("id")) or peer.id in ids:return {}
  ids.append(peer.id)
 ids.sort()
 return {"channel":c.id,"owner":c.owner_id,"ids":ids,"group":true,"name":c.get("name","")}

func matches(room:Dictionary,team:Dictionary)->bool:
 return not room.is_empty() and not team.is_empty() and room.owner==team.owner and room.ids==team.ids

func room_for(kind:String,catalogue:Dictionary)->String:
 var team=teams.get(kind,{})
 var best=""
 for id in catalogue:
  var c=catalogue[id]
  if c.name==NAMES.get(kind) and matches(c,team):
   if not best or id.length()<best.length() or (id.length()==best.length() and id<best):best=id
 return best

func catalogue(channels:Array)->Dictionary:
 var result={}
 for c in channels:
  if not c is Dictionary or not NAMES.values().has(c.get("name")):continue
  var room=channel(c)
  if room:result[c.id]=room
 return result

func sync(channels:Array):
 rooms=catalogue(channels)
 if active and (not matches(rooms.get(link.voice,{}),teams.get(active,{})) or rooms[link.voice].name!=NAMES[active]):
  link.hang_up("Voice roster changed. Reopen your team.")

func membership_event(op:String,d:Dictionary):
 var id=d.get("channel_id",d.get("id",""))
 if active and id==link.voice:
  if op in ["CHANNEL_DELETE","CHANNEL_RECIPIENT_ADD","CHANNEL_RECIPIENT_REMOVE"] or (op=="CHANNEL_UPDATE" and not matches(channel(d),teams[active])):
   link.hang_up("Voice roster changed. Reopen your team.")
 if pending and op in ["CHANNEL_DELETE","CHANNEL_RECIPIENT_ADD","CHANNEL_RECIPIENT_REMOVE"]:
  if rooms.has(id):cancel()

func _stop(reason:String,status:=0):
 cancel()
 if status==401:link._error(status,"");return
 notice="Fluxer is busy. Try again shortly." if status==429 else reason
 link.changed.emit()

func _current(epoch:int)->bool:
 if epoch!=_revision:return false
 if not fresh() or not link.online or link.state!="linked":
  _stop("Refresh your team before joining voice.")
  return false
 return true

func join(kind:String,create:=false):
 if not teams.has(kind) or pending or active==kind or not fresh() or not link.online or link.state!="linked":return
 var team=teams[kind]
 if create and team.owner!=link.account:return
 _revision+=1
 var epoch=_revision
 pending=kind;notice="Checking "+kind+" voice…";link.changed.emit()
 # Never open a private call using a stale local channel listing.
 var r=await link._request(HTTPClient.METHOD_GET,PATH)
 if not _current(epoch):return
 if r[0]!=200 or not r[1] is Array:_stop("Could not verify the voice channel.",r[0]);return
 var found=catalogue(r[1])
 var id=room_for(kind,found)
 if not id:
  if not create:
   rooms=found
   _stop("The leader needs to set up voice for this roster.");return
  var recipients=team.ids.duplicate()
  recipients.erase(link.account)
  var key=kind+":"+str(team.ids)
  # A failed rename can be retried without creating another group.
  for existing in r[1]:
   if existing is Dictionary and existing.get("id")==_unfinished.get(key) and not existing.get("name") and matches(channel(existing),team):
    id=existing.id;break
  if not id:
   r=await link._request(HTTPClient.METHOD_POST,PATH,{"recipients":recipients})
   if not _current(epoch):return
   if r[0] not in [200,201] or not r[1] is Dictionary or not matches(channel(r[1]),team) or r[1].get("name"):
    _stop("Check Fluxer friendship and group permissions.",r[0]);return
   id=r[1].id;_unfinished[key]=id
  r=await link._request(HTTPClient.METHOD_PATCH,"/channels/"+id,{"name":NAMES[kind]})
  if not _current(epoch):return
  if r[0]!=200 or not r[1] is Dictionary or r[1].get("id")!=id or r[1].get("name")!=NAMES[kind] or not matches(channel(r[1]),team):
   _stop("Voice channel not ready. Refresh before retrying.",r[0]);return
  _unfinished.erase(key)
  found[id]=channel(r[1])
 pending="";notice=""
 if link.voice:link.hang_up()
 rooms=found;active=kind
 link._start_call(id)
