# SPDX-License-Identifier: GPL-3.0-or-later
extends "echo_rift.gd"
const Link=preload("res://addons/avatar/comms/fluxer_link.gd")
const People=preload("res://addons/avatar/comms/fluxer_people.gd")
const USERS=[
 {"type":1,"id":"17","user":{"id":"17","username":"glider","discriminator":"0028","global_name":"Mira"}},
 {"type":2,"id":"23","user":{"id":"23","username":"hidden","discriminator":"0023"}},
 {"type":3,"id":"31","user":{"id":"31","username":"northstar","discriminator":"0031","global_name":"Nova"}},
 {"type":4,"id":"52","user":{"id":"52","username":"pilot52","discriminator":"0052","global_name":"Sol"}}]
const ROOMS=[{"id":"194","type":3,"name":"Night shift","recipients":[{"id":"19","username":"comet","global_name":"Рысь"},{"id":"23","username":"hidden"}]}]

class Fake extends Link:
 var requests:=[]
 var delay:=false
 func refresh():pass
 func _request(method:int,path:String,body:Dictionary={},_public:=false)->Array:
  requests.append([method,path,body])
  if delay:await get_tree().process_frame
  if method==HTTPClient.METHOD_GET:return [200,{"id":"77","username":"ember","discriminator":"0037"}]
  return [200,{"id":path.get_file() if path.get_file()!="relationships" else "88"}]

func run():
 var fake=Fake.new()
 root.add_child(fake);fake.state="linked";fake.account="11"
 var book=fake.people
 book.own_tag="self#0011";fake.roster(USERS,ROOMS)
 check(book.matches("mir")[0].id=="17" and book.matches("@GLIDER#0028")[0].id=="17","Display name and exact tag")
 check(book.matches("РЫС")[0].id=="19" and book.matches("31")[0].kind==3,"Group peers, Cyrillic, pending ID")
 check(not book.matches("23") and not book.matches("hidden#0023") and not book.matches("11"),"Block and self")
 check(book.pending==1 and not fake.requests and not fake.address_book.has("19"),"Local search does not grant rights")
 await book.lookup("23");await book.lookup("../17")
 check(not fake.requests and not People.valid_tag("bad name#0001"),"No blocked or malformed lookup")
 await book.lookup("77")
 check(book.matches("77")[0].tag=="ember#0037" and fake.requests[0][1]=="/users/77","ID lookup")
 var row=book.matches("77")[0]
 await book.respond(row);await book.respond(row)
 check(fake.requests.size()==2 and fake.requests[-1][1].ends_with("/77") and book.matches("77")[0].kind==4,"One request")
 await book.respond(book.matches("31")[0])
 check(fake.requests[-1]==[HTTPClient.METHOD_PUT,"/users/@me/relationships/31",{"type":1}],"Accept")
 await book.respond(book.matches("orbit#0007")[0])
 check(fake.requests[-1][2]=={"username":"orbit","discriminator":"0007"},"Tag preserves leading zeroes")
 fake.delay=true;book.lookup("83");book.cancel_lookup();await frames(3)
 check(book.found.is_empty(),"Cancelled request")
 fake.reset();check(not book.contacts and not book.own_tag and not book.pending,"Session cleared")
 fake.queue_free()
 h=load("res://main.tscn").instantiate();root.add_child(h)
 h.avatar_client.unavailable.disconnect(h._identity_lost);h.avatar_client.disconnect_host()
 h.store.directory="user://test-finder-"+str(Time.get_ticks_usec())
 h._load_profile("trial");h._pause(false);await frames(5)
 var desk=h.comms;var panel=desk.people
 desk.open(false)
 desk.link.account="100000000000000024";desk.link.handle="Atlas"
 desk.link.people.own_tag="atlas#0124";desk.link.state="linked";desk.link.online=true
 desk.link.roster(USERS,ROOMS)
 desk._pick("17");desk.field.text="Draft"
 tap(JOY_BUTTON_X)
 check(panel.visible and not desk.devices.visible and panel.column.get_child_count()==4,"Open search")
 await frames(3)
 await shot("field-people")
 panel.input.grab_focus();tap(JOY_BUTTON_B);tap(JOY_BUTTON_B)
 check(panel.keyboard.visible and panel.input.text=="q","Gamepad search keyboard")
 tap(JOY_BUTTON_A)
 check(panel.visible and not panel.keyboard.visible,"Back exits keyboard")
 panel.input.text="Mi";panel._edit("Mi");panel.search();tap(JOY_BUTTON_B)
 check(not panel.visible and desk.link.target=="17" and desk.field.text=="Draft","Pick friend and keep draft")
 panel.toggle();panel.choose(desk.link.people.matches("31")[0])
 check(panel.confirm.kind==3 and not desk.link.people.busy,"Confirmation before external action")
 tap(JOY_BUTTON_A);check(panel.visible and not panel.confirm,"Cancel confirmation")
 desk.invitations.toggle();check(not panel.visible and desk.invitations.visible,"Invites and search exclusive")
 desk.close();desk.clear_session();h.queue_free();await process_frame
 print("FIELD PEOPLE: ","PASS" if errors.is_empty() else str(errors))
 quit(0 if errors.is_empty() else 1)
