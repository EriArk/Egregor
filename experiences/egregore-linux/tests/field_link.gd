# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
# A simulated handoff exercises the game's actual private loopback protocol.
class TestLink extends "res://addons/avatar/comms/fluxer_link.gd":
 var subject:="123456"
 var starts:=0
 var refreshes:=0
 var replies:=[]
 var reads:=0
 var logouts:=0
 var on_read:Callable
 func _request(_method:int,path:String,_body:Dictionary={},_public:=false)->Array:
  match path:
   "/auth/handoff/initiate":return [200,{"code":"test","poll_secret":"test-only"}]
   "/auth/handoff/test/status":return [200,{"status":"completed","token":"test-session"}]
   "/auth/logout":logouts+=1
   "/users/@me":
    reads+=1
    if on_read.is_valid():on_read.call_deferred()
    if not replies.is_empty():return [replies.pop_front(),null]
    return [200,{"id":subject,"username":"Sample"}]
  return [200,{}]
 func _connect_gateway():starts+=1
 func refresh():refreshes+=1

var server:=TCPServer.new()
var peer:StreamPeerTCP
var calls:=[]
var stored=""
var snapshots:=[]
func _initialize():
 if server.listen(0,"127.0.0.1")!=OK:quit(1);return
 OS.set_environment("EGREGORE_FIELD",str(server.get_local_port())+":fixture")
 run.call_deferred()
func _process(_dt):
 if server.is_connection_available():peer=server.take_connection()
 if not peer:return false
 peer.poll()
 if peer.get_available_bytes()==0:return false
 var msg=JSON.parse_string(peer.get_utf8_string(peer.get_available_bytes()))
 if not msg is Dictionary or msg.get("proof")!="fixture":quit(2);return false
 if msg.action=="friends":
  if msg.has("session") or msg.subject!="123456":quit(20);return false
  snapshots.append(msg)
 else:calls.append(msg.action)
 if msg.action=="login":stored=msg.session
 if msg.action=="forget":stored=""
 peer.put_data((JSON.stringify({"session":stored,"ok":true})+"\n").to_utf8_buffer())
 peer.disconnect_from_host();peer=null
 return false
func stalled_frame(link:TestLink)->bool:
 # This loop deliberately never yields a frame. Exercise the real HTTP
 # transport against loopback, without any account or external service.
 var local:=TCPServer.new()
 if local.listen(0,"127.0.0.1")!=OK:return false
 var req:=link._new_request()
 link.add_child(req)
 if not req.use_threads or req.max_redirects!=0 or req.timeout!=14 or req.body_size_limit!=8388608:return false
 var start:=link._gateway_time()
 if req.request("http://127.0.0.1:"+str(local.get_local_port())+"/probe")!=OK:return false
 var limit:=Time.get_ticks_msec()+2000
 var socket:StreamPeerTCP
 var data:=""
 while Time.get_ticks_msec()<limit and not data.contains("\r\n\r\n"):
  OS.delay_msec(10)
  if not socket and local.is_connection_available():socket=local.take_connection()
  if socket:
   socket.poll()
   if socket.get_available_bytes():data+=socket.get_utf8_string(socket.get_available_bytes())
 if not data.begins_with("GET /probe HTTP/1.1") or link._gateway_time()<=start:return false
 socket.put_data("HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nOK".to_utf8_buffer())
 var result=await req.request_completed
 socket.disconnect_from_host();local.stop();req.queue_free()
 return result[0]==HTTPRequest.RESULT_SUCCESS and result[1]==200 and result[3].get_string_from_utf8()=="OK"

func run():
 ProjectSettings.set_setting("application/egregore/desktop",false)
 var embedded:=TestLink.new()
 root.add_child(embedded)
 var req:=embedded._new_request()
 var shared:=req.use_threads
 req.free();embedded.queue_free()
 if shared:quit(21);return
 ProjectSettings.set_setting("application/egregore/desktop",true)
 var title:=TestLink.new()
 root.add_child(title)
 if not await stalled_frame(title):quit(22);return
 await title.link(true)
 if title.state!="accepted" or title.starts!=0 or stored!="test-session":quit(3);return
 title.queue_free()
 var radio:=TestLink.new()
 root.add_child(radio);radio.expected_owner="123456".sha256_text()
 await radio.restore()
 if radio.state!="linked" or radio.starts!=1:quit(4);return
 radio.online=true
 var contact={"id":"17","type":1,"user":{"username":"Mira"}}
 radio.roster([contact,{"id":"88","type":3,"user":{"username":"Pending"}},
  {"id":"23","type":2,"user":{"username":"Blocked"}}],[{"id":"99","type":3,"name":"Group"}])
 if radio.access.reason(radio,false) or not snapshots.is_empty():quit(7);return
 if radio.access.reason(radio,true)!="Syncing contacts":quit(8);return
 for i in 12:await process_frame
 if radio.access.reason(radio,true) or snapshots.size()!=1 or snapshots[0].friends!=["17"]:quit(9);return
 radio._dispatch("RELATIONSHIP_ADD",{"id":"33","type":3})
 if radio.access.reason(radio,true):quit(14);return
 radio._dispatch("RELATIONSHIP_REMOVE",{"id":"17","type":1})
 if radio.address_book.has("17") or not radio.access.reason(radio,true):quit(10);return
 for i in 12:await process_frame
 if snapshots.size()!=2 or not snapshots[1].friends.is_empty() or snapshots[1].serial<=snapshots[0].serial:quit(11);return
 radio.roster([contact],[]);radio.access.reason(radio,true)
 for i in 12:await process_frame
 radio._loading_roster=true
 radio._lost()
 if radio.access.reason(radio,true)!="Reconnecting":quit(12);return
 for i in 12:await process_frame
 if snapshots.size()!=4 or not snapshots[-1].friends.is_empty():quit(13);return
 if not radio._refresh_again:quit(15);return
 radio._loading_roster=false;radio._refresh_again=false
 var previous=radio.refreshes
 radio._dispatch("READY",{})
 if radio.refreshes!=previous+1 or not radio.access.reason(radio,true):quit(16);return
 radio._token="";radio.reset();radio.subject="654321"
 await radio.restore()
 if radio.state!="offline" or radio.starts!=1:quit(5);return
 radio.forget()
 for i in 8:await process_frame
 if stored!="" or calls!=["login","read","read","forget"]:quit(6);return
 var slow:=TestLink.new()
 root.add_child(slow);stored="test-session";slow.expected_owner="123456".sha256_text()
 slow.replies=[0];slow.on_read=slow.reset
 await slow.restore()
 if slow.reads!=1 or slow.starts or slow.logouts or slow._token or not stored or slow.state!="offline":quit(23);return
 slow.replies=[503];slow.on_read=func():slow.expected_owner=""
 await slow.restore()
 if slow.reads!=2 or slow.starts or slow.logouts or slow._token or not stored or slow.state!="offline":quit(24);return
 slow.expected_owner="123456".sha256_text();slow.on_read=Callable()
 slow.replies=[429]
 await slow.restore()
 if slow.reads!=3 or slow.starts or not stored:quit(25);return
 slow.replies=[0,504]
 await slow.restore()
 if slow.reads!=5 or slow.starts or slow._token or not stored:quit(26);return
 slow.replies=[502]
 await slow.restore()
 if slow.reads!=7 or slow.starts!=1 or slow.refreshes!=1 or slow.state!="linked":quit(27);return
 slow.reset()
 if slow.logouts!=1:quit(28);return
 slow.replies=[401]
 await slow.restore()
 for i in 8:await process_frame
 if slow.reads!=8 or slow.starts!=1 or stored or slow.state!="offline":quit(29);return
 radio.queue_free();slow.queue_free();await process_frame
 print("FIELD LINK: stalled frame, approval, friends, disconnect, retry, cancel, account change, expiry and unlink PASS")
 quit()
