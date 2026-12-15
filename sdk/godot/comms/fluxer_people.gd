# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local by default. Only an explicit ID lookup or a confirmed relationship
## action leaves the client. Neither grants chat, call or invitation access.
const FRIEND=1
const BLOCKED=2
const INCOMING=3
const OUTGOING=4
const LIMIT=40
var link
var own_tag:=""
var contacts:Dictionary={}
var pending:=0
var busy:=false
var looking:=""
var notice:=""
var found:Dictionary={}
var _revision:=0
var _lookup:=0
var _tags:Dictionary={}

static func tag(user:Dictionary)->String:
 var name=str(user.get("username",""))
 var suffix=str(user.get("discriminator",""))
 return name+"#"+suffix if name and suffix.length()==4 else name

static func valid_tag(value:String)->bool:
 var halves=value.split("#")
 if halves.size()!=2 or halves[0].length() not in range(1,33) or halves[1].length()!=4:return false
 for c in halves[0].to_lower():
  if c not in "abcdefghijklmnopqrstuvwxyz0123456789_":return false
 for c in halves[1]:
  if c not in "0123456789":return false
 return true

static func query(text:String)->String:
 return text.strip_edges().trim_prefix("@").to_lower()

func cancel_lookup():
 _lookup+=1;looking="";found={};notice=""

func reset():
 _revision+=1;cancel_lookup()
 contacts.clear();_tags.clear();pending=0;own_tag="";busy=false

func _row(user:Dictionary,id:String,kind:int)->Dictionary:
 return {"id":id,"name":link.label(user),"tag":tag(user),"kind":kind}

func index(relationships:Array,channels:Array):
 contacts.clear();_tags.clear();pending=0
 for rel in relationships:
  if not rel is Dictionary or not link.snowflake(rel.get("id")) or rel.id==link.account:continue
  var kind:=int(rel.get("type",0))
  var user=rel.get("user")
  if kind not in [FRIEND,INCOMING,OUTGOING,BLOCKED]:continue
  if not user is Dictionary or user.get("id",rel.id)!=rel.id:
   if kind!=BLOCKED:continue
   user={}
  var row=_row(user,rel.id,kind)
  if rel.get("nickname"):row.alias=str(rel.nickname)
  if kind==INCOMING:pending+=1
  contacts[rel.id]=row
  if row.tag:_tags[row.tag.to_lower()]=rel.id
 for room in channels:
  if not room is Dictionary or room.get("type") not in [1,3] or not room.get("recipients") is Array:continue
  for user in room.recipients:
   if not user is Dictionary or not link.snowflake(user.get("id")):continue
   if user.id==link.account or contacts.has(user.id) or user.get("bot",false):continue
   var row=_row(user,user.id,0)
   contacts[user.id]=row
   if row.tag:_tags[row.tag.to_lower()]=user.id
 if contacts.has(found.get("id","")):found={}

func matches(text:String)->Array:
 var q=query(text)
 if q and q in [own_tag.to_lower(),link.account]:return []
 if contacts.has(q) or _tags.has(q):
  var row=contacts.get(q,contacts.get(_tags.get(q,"")))
  return [] if row.kind==BLOCKED else [row]
 if valid_tag(q):return [{"id":"","name":q,"tag":q,"kind":0}]
 if found.get("id","")==q and q:return [found]
 var hits:=[]
 for person in contacts.values():
  if person.kind==BLOCKED:continue
  var name=person.name.to_lower()
  if q and not (q in name or q in person.tag.to_lower() or q in person.get("alias","").to_lower()):continue
  hits.append(person)
 hits.sort_custom(func(a,b):
  var x=rank(a,q);var y=rank(b,q)
  return a.name.naturalnocasecmp_to(b.name)<0 if x==y else x<y)
 return hits.slice(0,LIMIT)

static func rank(row:Dictionary,q:String)->int:
 if q and q in [row.name.to_lower(),row.tag.get_slice("#",0).to_lower()]:return -1
 return [INCOMING,FRIEND,OUTGOING,0].find(row.kind)

func lookup(text:String):
 var id=query(text)
 if not link.snowflake(id) or id==link.account or contacts.has(id) or looking==id or busy or link.state!="linked":return
 cancel_lookup()
 var token=_lookup
 looking=id;notice="Searching Fluxer…";link.changed.emit()
 var r=await link._request(HTTPClient.METHOD_GET,"/users/"+id)
 if token!=_lookup:return
 looking="";notice=""
 if r[0]==401:link._error(401,"");return
 if contacts.has(id):link.changed.emit();return
 var user=r[1]
 if r[0]==200 and user is Dictionary and user.get("id")==id and user.get("username") and not user.get("bot",false):
  found=_row(user,id,0)
 else:notice=_failure(r[0],"No available profile for this ID.")
 link.changed.emit()

static func _failure(status:int,fallback:String)->String:
 if status==429:return "Fluxer is busy. Try again shortly."
 if status==0 or status>=500:return "Cannot reach Fluxer. Try again."
 return fallback

func respond(row:Dictionary):
 if busy or link.state!="linked" or row.get("kind") not in [0,INCOMING]:return
 var id:String=row.id
 var full:String=row.tag
 var accept:bool=row.kind==INCOMING
 var path="/users/@me/relationships"
 var body={}
 if id:
  if id==link.account or not link.snowflake(id) or contacts.get(id,found)!=row:return
  path+="/"+id
  if accept:body.type=FRIEND
 else:
  if accept or not valid_tag(full) or full.to_lower()==own_tag.to_lower() or _tags.has(full.to_lower()):return
  body={"username":full.get_slice("#",0),"discriminator":full.get_slice("#",1)}
 var epoch=_revision
 busy=true;notice="Accepting…" if accept else "Sending request…";link.changed.emit()
 var r=await link._request(HTTPClient.METHOD_PUT if accept else HTTPClient.METHOD_POST,path,body)
 if epoch!=_revision:return
 busy=false
 if r[0]==401:link._error(401,"");return
 if r[0]>=200 and r[0]<300:
  # Keep the action disabled while the live roster catches up.
  var reply=r[1] if r[1] is Dictionary else {}
  var peer=reply.get("id",id)
  if link.snowflake(peer) and (not id or peer==id) and contacts.get(peer,{}).get("kind",0) not in [BLOCKED,FRIEND]:
   contacts[peer]=row.merged({"id":peer,"kind":OUTGOING},true)
   if full:_tags[full.to_lower()]=peer
  notice="Request accepted." if accept else "Friend request sent."
  link.refresh()
 else:notice=_failure(r[0],"Could not update friendship. Check the tag and privacy settings.")
 link.changed.emit()
