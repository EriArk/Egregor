# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## An opt-in, process-local Fluxer client. Never forward this object to peers.
signal changed
signal speakers_changed
signal incoming(title:String,call:bool)
signal delivered(target:String,body:String)
const API="https://fluxer.com/api/v1"
const APPROVE="https://fluxer.com/login?handoff=1"
const GATEWAY="wss://gateway.fluxer.com/?v=1&encoding=json"
const LIMIT=40
var expected_owner:=""
var account:=""
var handle:=""
var state:="offline"
var detail:=""
var code:=""
var address_book:Dictionary={}
var access=preload("field_access.gd").new()
var people=preload("fluxer_people.gd").new()
var groups:Dictionary={}
var radio=preload("field_radio.gd").new()
var speakers:=PackedStringArray()
var present:=PackedStringArray()
var unread:Dictionary={}
var calls:Dictionary={}
var last_incoming:=""
var target:=""
var history:Array=[]
var loading:=false
var posting:=false
var online:=false
var voice:=""
var audio_state:=""
var muted:=true
var prefs=preload("voice_preferences.gd").new()
var transmitting:=false
var listeners:=0
var media=preload("fluxer_voice.gd").new()
var _token:=""
var _poll_secret:=""
var _revision:=0
var _selection:=0
var _voice_epoch:=0
var _channel:=""
var _placed:=false
var _incoming_ready:Array=[]
var _was_live:=false
var _refresh_again:=false
var _connection:=""
var _session_id:=""
var _pending_leave:=""
var _recover_channel:=""
var _recover_until:=0
var _check_at:=0
var _grant_hash:=""
var _gateway:WebSocketPeer
var _standalone:=bool(ProjectSettings.get_setting("application/egregore/desktop",false))
var _game_time:=0.0
var _sequence=null
var _heartbeat:=0.0
var _next_ping:=0.0
var _ack:=true
var _retry:=0.0
var _backoff:=2.0
var _timeout:=0.0
var _rate_until:=0
var _loading_roster:=false
var _messages_during_load:Dictionary={}

func _ready():
 process_mode=Node.PROCESS_MODE_ALWAYS
 people.link=self;radio.link=self
 add_child(media)
 media.event.connect(_audio)

static func snowflake(value)->bool:
 return value is String and not value.is_empty() and value.length()<=32 and value.is_valid_int() and value[0] not in ["+","-"]

static func label(user:Dictionary)->String:
 return str(user.get("global_name") if user.get("global_name") else user.get("username","Pilot")).strip_edges().left(45)

func _note(text:String):
 detail=text;changed.emit()

func _new_request()->HTTPRequest:
 # Compiling the cabin can take seconds per frame. Let HTTP progress even
 # then. Completion, account checks and UI stay on the main thread.
 var req:=HTTPRequest.new()
 req.use_threads=_standalone
 req.max_redirects=0;req.timeout=14;req.body_size_limit=8388608
 return req

func _request(method:int,path:String,body:Dictionary={},public:=false)->Array:
 if not public and _token.is_empty():return [401,null]
 if Time.get_ticks_msec()<_rate_until:return [429,null]
 var req:=_new_request()
 add_child(req)
 var headers:=PackedStringArray(["Accept: application/json","Content-Type: application/json","User-Agent: OctoFox-Egregore/1"])
 if not public:headers.append("Authorization: "+_token)
 var result=req.request(API+path,headers,method,"" if method==HTTPClient.METHOD_GET else JSON.stringify(body))
 if result!=OK:req.queue_free();return [0,null]
 var response=await req.request_completed
 req.queue_free()
 if response[0]!=HTTPRequest.RESULT_SUCCESS:return [0,null]
 var data=JSON.parse_string(response[3].get_string_from_utf8()) if not response[3].is_empty() else null
 if response[1]==429:
  var delay=float(data.get("retry_after",10)) if data is Dictionary else 10.0
  _rate_until=Time.get_ticks_msec()+int(1000*maxf(2,delay))
 return [response[1],data]

func _error(status:int,reason:String):
 if status==401:reset();_note("This session expired. Link Fluxer again.")
 elif status==429:_note("Fluxer is busy. Give it a moment and retry.")
 else:_note(reason)

# Only Egregore's private child can ask its native host to remember the
# session issued to this game. Nothing is passed to SDK peers or save files.
static var _bridge:PackedStringArray=[]
static func native_field()->bool:
 if _bridge.is_empty() and OS.has_environment("EGREGORE_FIELD"):
  _bridge=OS.get_environment("EGREGORE_FIELD").split(":",false)
  OS.unset_environment("EGREGORE_FIELD")
 return _bridge.size()==2

func _vault(action:String,fields:Dictionary={})->Dictionary:
 if not native_field():return {}
 var peer:=StreamPeerTCP.new()
 if peer.connect_to_host("127.0.0.1",int(_bridge[0]))!=OK:return {}
 var stop:=Time.get_ticks_msec()+(2500 if action=="friends" else 10500)
 var sent:=false
 var bytes:=PackedByteArray()
 while is_inside_tree() and Time.get_ticks_msec()<stop:
  peer.poll()
  if not sent and peer.get_status()==StreamPeerTCP.STATUS_CONNECTED:
   var request:={"action":action,"proof":_bridge[1]}
   if action=="friends":request.merge(fields)
   if action in ["link","login"]:
    request.subject=account;request.session=_token
   if peer.put_data((JSON.stringify(request)+"\n").to_utf8_buffer())!=OK:return {}
   sent=true
  var count:=peer.get_available_bytes()
  if count>0:
   if bytes.size()+count>8192:return {}
   bytes.append_array(peer.get_data(count)[1])
   if bytes.size() and bytes[-1]==10:
    var reply=JSON.parse_string(bytes.get_string_from_utf8())
    return reply if reply is Dictionary else {}
  if peer.get_status() in [StreamPeerTCP.STATUS_NONE,StreamPeerTCP.STATUS_ERROR]:break
  await get_tree().process_frame
 return {}

func _still_restoring(epoch:int,owner:String)->bool:
 if epoch!=_revision or state!="restoring":return false
 if owner==expected_owner:return true
 _token="";state="offline";_note("")
 return false

func restore():
 if not native_field() or not expected_owner or state!="offline":return
 var epoch:=_revision
 var owner:=expected_owner
 state="restoring";_note("Restoring Fluxer…")
 var reply=await _vault("read")
 if not _still_restoring(epoch,owner):return
 _token=str(reply.get("session",""))
 if not _token:
  state="offline";_note("");return
 var r=await _request(HTTPClient.METHOD_GET,"/users/@me")
 if not _still_restoring(epoch,owner):return
 # Retry only the identity read, once. Never replay a handoff, a message
 # or a rate-limited request, and never resume a cancelled pilot.
 if r[0] in [0,408,502,503,504]:
  await get_tree().create_timer(1.0,true,false,true).timeout
  if not _still_restoring(epoch,owner):return
  r=await _request(HTTPClient.METHOD_GET,"/users/@me")
  if not _still_restoring(epoch,owner):return
 if r[0]!=200 or not r[1] is Dictionary or not accepts(str(r[1].get("id",""))):
  if r[0]==401:_vault("forget")
  _token="";state="offline";_note("Could not restore Fluxer. Reconnect to try again.")
  return
 account=r[1].id;handle=label(r[1]);people.own_tag=people.tag(r[1]);prefs.bind(account);state="linked";_note("")
 _connect_gateway();refresh()

func forget():
 if native_field():_vault("forget")
 reset()

func link(pilot_login:=false):
 if state!="offline":return
 var epoch:=_revision
 state="pairing";_note("Requesting a private sign-in code…")
 var r=await _request(HTTPClient.METHOD_POST,"/auth/handoff/initiate",{},true)
 if epoch!=_revision:return
 if r[0] not in [200,201] or not r[1] is Dictionary:
  reset();_error(r[0],"Cannot reach Fluxer. Try again.");return
 code=str(r[1].get("code",""));_poll_secret=str(r[1].get("poll_secret",""))
 if code.is_empty() or code.uri_encode()!=code or _poll_secret.is_empty():
  reset();_note("Fluxer did not provide a valid code.");return
 _note("Approve this code in Fluxer within five minutes.")
 var stop:=Time.get_ticks_msec()+300000
 while epoch==_revision and Time.get_ticks_msec()<stop:
  await get_tree().create_timer(2.5,true,false,true).timeout
  if epoch!=_revision:return
  r=await _request(HTTPClient.METHOD_POST,"/auth/handoff/"+code+"/status",{"poll_secret":_poll_secret},true)
  if epoch!=_revision:return
  if r[0] in [0,429]:continue
  if r[0]!=200 or not r[1] is Dictionary or r[1].get("status") in ["denied","expired","cancelled"]:break
  if r[1].get("status")!="completed":continue
  code="";_poll_secret="";_token=str(r[1].get("token",""))
  state="verifying";_note("Verifying Fluxer account…")
  r=await _request(HTTPClient.METHOD_GET,"/users/@me")
  if epoch!=_revision:return
  if r[0]!=200 or not r[1] is Dictionary or not snowflake(r[1].get("id")):break
  if not accepts(r[1].id):
   reset();_note("Use the same Fluxer account as your pilot.");return
  account=r[1].id;handle=label(r[1]);people.own_tag=people.tag(r[1]);prefs.bind(account)
  var note:=""
  if native_field():
   var saved=await _vault("login" if pilot_login else "link")
   if epoch!=_revision:return
   if not saved.get("ok",false):
    if pilot_login:
     reset();_note("Could not connect your pilot. Please retry.");return
    note="Chat connected for this session only."
  if pilot_login:
   _token="";state="accepted";_note("Connecting your pilot…");return
  state="linked";_note(note)
  _connect_gateway();refresh();return
 if epoch==_revision:reset();_note("Sign-in cancelled or expired. Request a new code.")

func accepts(id:String)->bool:
 return snowflake(id) and (expected_owner.is_empty() or id.sha256_text()==expected_owner)

func reset():
 access.revoke(self)
 _revision+=1;_selection+=1;people.reset()
 # Cancel during restore leaves the player's existing session intact.
 if _token and state!="restoring":_request(HTTPClient.METHOD_POST,"/auth/logout")
 if not code.is_empty() and not _poll_secret.is_empty():
  _request(HTTPClient.METHOD_DELETE,"/auth/handoff/"+code,{"poll_secret":_poll_secret},true)
 hang_up();radio.clear();prefs.bind("")
 if _gateway:_gateway.close()
 _gateway=null;_retry=0;online=false;_backoff=2
 _session_id="";_sequence=null;_pending_leave=""
 last_incoming=""
 _token="";_poll_secret="";code="";handle="";account="";target="";_channel=""
 history.clear();unread.clear();calls.clear();address_book.clear();groups.clear()
 _incoming_ready.clear();_refresh_again=false;_was_live=false
 _messages_during_load.clear();_loading_roster=false;loading=false;posting=false
 state="offline";_note("")

func _exit_tree():
 if voice!="" and _placed:_placement(true)
 if _gateway:_gateway.close()
 _token="";_poll_secret=""

func roster(relationships:Array,channels:Array):
 var next:Dictionary={}
 var rooms:Dictionary={}
 for rel in relationships:
  if rel is Dictionary and rel.get("type")==1 and snowflake(rel.get("id")) and rel.id!=account and rel.get("user") is Dictionary:
   next[rel.id]={"name":label(rel.user),"channel":"","group":false}
 for c in channels:
  if not c is Dictionary or not snowflake(c.get("id")):continue
  var peers=c.get("recipients",[])
  if not peers is Array:continue
  if c.get("type")==1 and peers.size()==1 and peers[0] is Dictionary and next.has(peers[0].get("id")):
   next[peers[0].id].channel=c.id
  elif c.get("type")==3 and c.get("name") not in radio.NAMES.values():
   var title=str(c.name).left(46) if c.get("name") else ""
   if title.is_empty():
    var names:PackedStringArray=[]
    for peer in peers:
     if peer is Dictionary:names.append(label(peer))
    title=", ".join(names).left(46)
   var member_ids=[]
   for peer in peers:
    if peer is Dictionary and snowflake(peer.get("id")) and peer.id!=account:member_ids.append(peer.id)
   rooms[c.id]={"name":title if title else "Group","channel":c.id,"group":true,"peers":member_ids}
 people.index(relationships,channels)
 if not access.loaded or not address_book.has_all(next.keys()) or address_book.size()!=next.size():access.roster_changed()
 address_book=next;groups=rooms;radio.sync(channels)
 for call_info in _incoming_ready:_dispatch("CALL_CREATE",call_info)
 _incoming_ready.clear()
 if voice and not entry(voice):hang_up("Call no longer available.")
 if _recover_until and online:
  # The normal refresh already checks the DM owner, group and exact radio roster.
  if entry(voice).get("channel")!=_recover_channel:
   hang_up("Voice channel changed. Join again.")
  else:
   _recover_until=0
   _placement()
 if target and (not entry(target) or entry(target).channel!=_channel):select(target)
 changed.emit()

func refresh():
 if state!="linked":return
 if _loading_roster:_refresh_again=true;return
 _loading_roster=true
 var epoch:=_revision
 var rel=await _request(HTTPClient.METHOD_GET,"/users/@me/relationships")
 if epoch!=_revision:return
 var rooms=await _request(HTTPClient.METHOD_GET,"/users/@me/channels")
 if epoch!=_revision:return
 _loading_roster=false
 if _refresh_again:
  _refresh_again=false;refresh.call_deferred();return
 for r in [rel,rooms]:
  if r[0]!=200 or not r[1] is Array:
   access.revoke(self)
   if _recover_until:
    if r[0] in [403,404]:hang_up("Call no longer available.")
    else:_check_at=maxi(_rate_until,Time.get_ticks_msec()+5000)
   _error(r[0],"Cannot load contacts. Retry with Refresh.");return
 detail="";roster(rel[1],rooms[1])

func entry(key:String)->Dictionary:
 return address_book.get(key,groups.get(key,radio.rooms.get(key,{})))

func _find(channel:String)->String:
 if channel.is_empty():return ""
 if groups.has(channel) or radio.rooms.has(channel):return channel
 for id in address_book:
  if address_book[id].channel==channel:return id
 return ""

func select(key:String):
 _selection+=1;target=key if entry(key) else "";history=[];loading=false;detail=""
 _messages_during_load.clear();unread.erase(key)
 _channel=entry(target).get("channel","")
 if _channel.is_empty():changed.emit();return
 var selected:=_selection
 loading=true;changed.emit()
 var r=await _request(HTTPClient.METHOD_GET,"/channels/"+_channel+"/messages?limit=40")
 if selected!=_selection:return
 loading=false
 if r[0]!=200 or not r[1] is Array:_error(r[0],"Could not read messages. Reopen to retry.");return
 var recent:Array=r[1];recent.reverse()
 history.clear()
 for m in recent:
  if m is Dictionary and not _messages_during_load.has(m.get("id")):_merge(m)
 for m in _messages_during_load.values():
  if m:_merge(m)
 _messages_during_load.clear();changed.emit()

static func control_frame(text:String)->bool:
 for prefix in ["TrainerOS lobby","TrainerOS review v1","TrainerOS lobby directory","TrainerOS game party"]:
  if text.begins_with(prefix+"\n"):return true
 if text.ends_with("\n```") and "\n```json\n" in text:
  var record=JSON.parse_string(text.get_slice("\n```json\n",1).trim_suffix("\n```"))
  return record is Dictionary and record.get("ns") in ["org.traineros.link","org.traineros.party"]
 return false

func _merge(m:Dictionary):
 if not snowflake(m.get("id")) or m.get("channel_id")!=_channel or not m.get("author") is Dictionary:return
 var text=str(m.content).strip_edges() if m.get("content") else ""
 if text.is_empty() or control_frame(text):return
 var row={"name":label(m.author),"mine":m.author.get("id")==account,"text":text.left(2000),"id":m.id}
 for i in history.size():
  if history[i].id==m.id:history[i]=row;return
 history.append(row)
 if history.size()>LIMIT:history.pop_front()

func _ensure(key:String)->String:
 var row=entry(key)
 if row.is_empty():return ""
 if row.channel:return row.channel
 var r=await _request(HTTPClient.METHOD_POST,"/users/@me/channels",{"recipient_id":key})
 if r[0] in [200,201] and r[1] is Dictionary and r[1].get("type")==1 and snowflake(r[1].get("id")):
  var peers=r[1].get("recipients",[])
  if peers is Array and peers.size()==1 and peers[0] is Dictionary and peers[0].get("id")==key:return r[1].id
 return ""

func send_text(value:String):
 var text=value.strip_edges()
 if posting or text.is_empty() or text.length()>1000 or not entry(target) or control_frame(text):return
 var epoch:=_revision
 var key:=target
 posting=true;_note("Sending…")
 var id=await _ensure(key)
 if epoch!=_revision:return
 if not id or not entry(key):posting=false;_note("Cannot open this conversation.");return
 entry(key).channel=id
 if target==key:_channel=id
 var r=await _request(HTTPClient.METHOD_POST,"/channels/"+id+"/messages",{"content":text,"allowed_mentions":{"parse":[]}})
 if epoch!=_revision:return
 posting=false
 if r[0] not in [200,201] or not r[1] is Dictionary:
  _error(r[0],"Delivery unconfirmed. Check the chat before retrying.");return
 if key==target:_merge(r[1])
 delivered.emit(key,text);_note("")

func _gateway_time()->float:
 # Godot clamps process delta during slow frames. The remote gateway uses
 # elapsed time. Keep the embedded SDK's original game clock.
 return Time.get_ticks_msec()*0.001 if _standalone else _game_time

func _connect_gateway():
 _gateway=WebSocketPeer.new();_gateway.inbound_buffer_size=16777216
 _heartbeat=0;_next_ping=_gateway_time()+16;_ack=true;_retry=0
 if _gateway.connect_to_url(GATEWAY)!=OK:_lost()

func _lost():
 access.revoke(self)
 if _loading_roster:_refresh_again=true
 if _gateway:_gateway.close()
 radio.cancel()
 _gateway=null;online=false;_retry=_gateway_time()+_backoff;_backoff=minf(60,_backoff*2)
 # The chat socket and LiveKit are independent. Never redial a contact.
 if voice:
  if _placed and _connection and audio_state in ["Connected","Reconnecting"]:
   if not _recover_until:
    _recover_until=Time.get_ticks_msec()+40000
    _recover_channel=entry(voice).get("channel","")
   _silence()
  else:hang_up("Call interrupted. Join again.")
 changed.emit()

func _write(op:int,data):
 if _gateway and _gateway.get_ready_state()==WebSocketPeer.STATE_OPEN:
  _gateway.send_text(JSON.stringify({"op":op,"d":data}))

func voice_status()->String:
 return "Reconnecting" if _recover_until else audio_state

func can_speak()->bool:
 return voice_status()=="Connected" and not voice.is_empty()

func _silence():
 transmitting=false;muted=true
 media.mic(true)

func _process(delta):
 if not _standalone:_game_time+=delta
 if _recover_until:
  var now=Time.get_ticks_msec()
  if now>=_recover_until:hang_up("Could not restore the call. Join again.")
  elif online and not _loading_roster and _check_at and now>=_check_at:
   _check_at=0;refresh()
 if radio.active and not radio.fresh():hang_up("Voice paused. Refresh your team to rejoin.")
 if not voice.is_empty() and _timeout>0:
  _timeout-=delta
  if _timeout<=0:hang_up("Call timed out.")
 if not _gateway:
  if _retry>0 and _gateway_time()>=_retry and state=="linked":
   _retry=0;_connect_gateway()
  return
 _gateway.poll()
 if _gateway.get_ready_state()==WebSocketPeer.STATE_CLOSED:
  var code_id=_gateway.get_close_code()
  if code_id==4004:reset();_note("Sign in to Fluxer again.")
  else:
   if code_id in [4002,4007]:_session_id="";_sequence=null
   _lost()
  return
 for i in mini(40,_gateway.get_available_packet_count()):
  var packet=JSON.parse_string(_gateway.get_packet().get_string_from_utf8())
  if packet is Dictionary:_event(packet)
  if not _gateway:return
 if _gateway_time()>=_next_ping:
  if not _ack or _heartbeat<=0:_lost();return
  _write(1,_sequence);_next_ping=_gateway_time()+_heartbeat;_ack=false

func _event(p:Dictionary):
 var d=p.get("d")
 match int(p.get("op",-1)):
  10:
   _heartbeat=clampf(float(d.get("heartbeat_interval",30000))/1000.0,2,120)
   _next_ping=_gateway_time()+_heartbeat*0.7
   if _session_id and _sequence!=null:
    _write(6,{"token":_token,"session_id":_session_id,"seq":int(_sequence)})
   else:_write(2,{"token":_token,"properties":{"e2ee_capable":true,"os":OS.get_name(),"browser":"Egregore","device":"desktop"}})
  1:_write(1,_sequence)
  11:_ack=true
  7:_lost()
  9:
   if d!=true:_session_id="";_sequence=null
   _lost()
  0:
   # Godot decodes a JSON number as a float. Both heartbeat and resume
   # require an integer sequence, or null before the first dispatch.
   var serial=p.get("s")
   if (serial is int or serial is float) and serial>=0 and serial<=9007199254740991 and int(serial)==serial:
    _sequence=int(serial)
   if d is Dictionary:_dispatch(str(p.get("t")),d)

func _dispatch(kind:String,d:Dictionary):
 var key:=_find(str(d.get("channel_id","")))
 match kind:
  "READY","RESUMED":
   online=true;_backoff=2
   if kind=="READY":
    _session_id=d.get("session_id","")
    calls.clear();_incoming_ready.clear()
   elif _pending_leave:
    _write(4,{"guild_id":null,"channel_id":null,"connection_id":_pending_leave})
   _pending_leave="";_check_at=0
   if kind=="READY" and d.get("calls") is Array:
    for c in d.calls:
     if c is Dictionary:
      if _loading_roster:_incoming_ready.append(c)
      else:_dispatch("CALL_CREATE",c)
   if _recover_until or _was_live or (not access.loaded and not _loading_roster):refresh()
   _was_live=true
   if target and kind=="READY":select(target)
   changed.emit()
  "CHANNEL_RECIPIENT_ADD","CHANNEL_RECIPIENT_REMOVE":
   radio.membership_event(kind,d);refresh()
  "CHANNEL_CREATE","CHANNEL_DELETE","CHANNEL_UPDATE","RELATIONSHIP_ADD","RELATIONSHIP_UPDATE","RELATIONSHIP_REMOVE":
   radio.membership_event(kind,d)
   var removed=kind=="RELATIONSHIP_REMOVE" or (kind.begins_with("RELATIONSHIP") and d.get("type")!=1)
   if removed and address_book.has(d.get("id")):
    access.revoke(self)
    if voice==d.id:hang_up()
    address_book.erase(d.id)
    if target==d.id:select("")
    changed.emit()
   if kind.begins_with("RELATIONSHIP") or d.get("type") in [1,3] or radio.rooms.has(d.get("id")):refresh()
  "MESSAGE_CREATE","MESSAGE_UPDATE","MESSAGE_DELETE":
   if not key or radio.rooms.has(key) or not snowflake(d.get("id")):return
   if d.get("content") and control_frame(str(d.content)):return
   if key==target:
    if loading:_messages_during_load[d.id]=null if kind=="MESSAGE_DELETE" else d
    if kind=="MESSAGE_DELETE":history=history.filter(func(m):return m.id!=d.id)
    else:_merge(d)
    changed.emit()
   if kind=="MESSAGE_CREATE" and d.get("author",{}).get("id")!=account:
    if key!=target:unread[key]=true
    incoming.emit(entry(key).name,false);changed.emit()
  "CALL_CREATE","CALL_UPDATE","CALL_DELETE":
   if not key:return
   if d.get("unavailable")==true:return
   if kind=="CALL_DELETE":
    calls.erase(key)
    if voice==key:hang_up("Call ended.")
   else:
    calls[key]=true
    if not radio.rooms.has(key) and d.get("ringing") is Array and account in d.ringing and key!=voice:
     last_incoming=d.channel_id;incoming.emit(entry(key).name,true)
   changed.emit()
  "VOICE_SERVER_UPDATE":
   if _placed and voice and entry(voice).get("channel")==d.get("channel_id") and d.get("connection_id"):
    var fingerprint=str(d.get("token","")).sha256_text()
    if _connection==d.connection_id and _grant_hash==fingerprint:return
    _grant_hash=fingerprint
    _connection=d.connection_id;muted=true;audio_state="Connecting";_timeout=25;_audience({})
    transmitting=false
    media.grant(d.merged({"mix":prefs.settings(audience()),"audio":prefs.routes},true));changed.emit()
  "VOICE_STATE_UPDATE":
   if _connection and d.get("connection_id")==_connection and d.get("user_id")==account and d.get("channel_id")==null:hang_up("Call disconnected.")

func call_peer():
 if not online or voice or radio.pending or radio.rooms.has(target) or not entry(target):return
 _start_call(target)

func _start_call(key:String):
 voice=key;muted=true;audio_state="Preparing audio";_timeout=65;detail=""
 changed.emit()
 media.prepare()

func _join():
 var epoch:=_voice_epoch
 var key:=voice
 audio_state="Joining";_timeout=25;changed.emit()
 var id=await _ensure(key)
 if epoch!=_voice_epoch:return
 if not id or not entry(key):hang_up("Cannot open this conversation.");return
 entry(key).channel=id
 if target==key:_channel=id
 if not radio.active and not calls.has(key):
  var r=await _request(HTTPClient.METHOD_POST,"/channels/"+id+"/call/ring")
  if epoch!=_voice_epoch:return
  if r[0]<200 or r[0]>=300:hang_up("Fluxer could not start the call.");return
 _placement()

func _placement(leave:=false):
 if not online:
  if leave and _connection and _session_id:_pending_leave=_connection
  return
 if _recover_until and not leave:return
 var channel=voice if radio.active else entry(voice).get("channel","")
 if not channel and not _connection:return
 var frame={"guild_id":null,"channel_id":null if leave else channel,"self_mute":muted,"self_deaf":false,"self_video":false,"self_stream":false}
 if _connection:frame.connection_id=_connection
 _placed=not leave
 _write(4,frame)

func audience()->Array:
 var ids=[]
 if voice:
  if radio.active:ids=radio.teams.get(radio.active,{}).get("ids",[]).duplicate()
  elif address_book.has(voice):ids=[voice]
  else:ids=groups.get(voice,{}).get("peers",[]).duplicate()
  for id in present:
   if id not in ids:ids.append(id)
 ids.erase(account)
 return ids

func update_mix():
 if voice:media.apply_mix(prefs.settings(audience()))

func save_mix():
 update_mix()
 if not prefs.save():_note("Audio settings apply until you exit.")

func route_device(kind:String,id:String):
 if not prefs.routes.has(kind) or prefs.routes[kind]==id:return
 detail=""
 if voice and kind=="input":_silence()
 prefs.routes[kind]=id
 if voice and media.native():media.write(prefs.routes.merged({"op":"audio-settings"}))
 if not prefs.save():detail="Audio settings apply until you exit."
 changed.emit()

func push_mode(on:bool):
 if on==prefs.push:return
 transmitting=false
 if voice:media.mic(true)
 prefs.push=on;save_mix();changed.emit()

func push_talk(down:bool):
 if not prefs.push or transmitting==down:return
 if down and not can_speak():return
 transmitting=down
 media.mic(not down)

func toggle_mic():
 if prefs.push:return
 if can_speak():media.mic(not muted)

func _audience(event:Dictionary):
 present.clear();speakers.clear()
 var ids=event.get("people",[])
 var talking=event.get("speakers",[])
 if not ids is Array or not talking is Array:return
 var team=radio.teams.get(radio.active,{})
 for id in ids.slice(0,100):
  if not snowflake(id) or id in present:continue
  if team and id not in team.ids:
   hang_up("Unexpected listener. Voice disconnected.");return
  present.append(id)
  if id in talking and (id!=account or not muted):speakers.append(id)
 speakers_changed.emit()

func speaker_names()->PackedStringArray:
 var names:=PackedStringArray()
 var labels=radio.teams.get(radio.active,{}).get("labels",{})
 for id in speakers:
  if id!=account and prefs.gain(id)==0:continue
  var name="You" if id==account else labels.get(id,people.contacts.get(id,{}).get("name","Pilot"))
  names.append(str(name).replace("\n"," ").left(18))
 return names

func _audio(event:Dictionary):
 if not voice:return
 match event.get("event",""):
  "ready":_join()
  "connected","reconnected":audio_state="Connected";_timeout=0;_placement()
  "reconnecting":
   audio_state="Reconnecting";_timeout=25;_silence();_audience({})
  "participants":
   var count=clampi(int(event.get("count",1)),1,100)
   var same=count==listeners
   var previous=present.duplicate()
   listeners=count;_audience(event)
   if previous!=present:update_mix()
   if same:return
  "muted":
   muted=event.get("value",true);detail=""
   if not muted and (not can_speak() or (prefs.push and not transmitting)):_silence()
   _placement()
  "input-error":transmitting=false;muted=true;_placement();detail="Mic unavailable. Choose an input in Audio."
  "missing-worker":hang_up("Voice files missing. Repair or update Egregore.");return
  "output-error":detail="Output unavailable. Choose a device in Audio." if media.native() else "Enable audio in the voice tab."
  "ended","failed":hang_up("Voice disconnected. Check audio and connection.");return
 if muted and account in speakers:
  speakers.remove_at(speakers.find(account));speakers_changed.emit()
 changed.emit()

func hang_up(message:=""):
 _voice_epoch+=1
 if voice and _placed:_placement(true)
 _recover_until=0;_check_at=0;_recover_channel="";_grant_hash=""
 radio.cancel();radio.active="";speakers.clear();present.clear()
 transmitting=false;_placed=false;voice="";_connection="";audio_state="";_timeout=0;muted=true;listeners=0
 media.stop();speakers_changed.emit();_note(message)
