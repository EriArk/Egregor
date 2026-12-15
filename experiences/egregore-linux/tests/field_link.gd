# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
# A simulated handoff exercises the game's actual private loopback protocol.
class TestLink extends "res://addons/avatar/comms/fluxer_link.gd":
 var subject:="123456"
 var starts:=0
 func _request(_method:int,path:String,_body:Dictionary={},_public:=false)->Array:
  match path:
   "/auth/handoff/initiate":return [200,{"code":"test","poll_secret":"test-only"}]
   "/auth/handoff/test/status":return [200,{"status":"completed","token":"test-session"}]
   "/users/@me":return [200,{"id":subject,"username":"Sample"}]
  return [200,{}]
 func _connect_gateway():starts+=1
 func refresh():pass

var server:=TCPServer.new()
var peer:StreamPeerTCP
var calls:=[]
var stored=""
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
 calls.append(msg.action)
 if msg.action=="login":stored=msg.session
 if msg.action=="forget":stored=""
 peer.put_data((JSON.stringify({"session":stored,"ok":true})+"\n").to_utf8_buffer())
 peer.disconnect_from_host();peer=null
 return false
func run():
 var title:=TestLink.new()
 root.add_child(title)
 await title.link(true)
 if title.state!="accepted" or title.starts!=0 or stored!="test-session":quit(3);return
 title.queue_free()
 var radio:=TestLink.new()
 root.add_child(radio);radio.expected_owner="123456".sha256_text()
 await radio.restore()
 if radio.state!="linked" or radio.starts!=1:quit(4);return
 radio._token="";radio.reset();radio.subject="654321"
 await radio.restore()
 if radio.state!="offline" or radio.starts!=1:quit(5);return
 radio.forget()
 for i in 8:await process_frame
 if stored!="" or calls!=["login","read","read","forget"]:quit(6);return
 print("FIELD LINK: single approval, restore, account mismatch and unlink PASS")
 quit()
