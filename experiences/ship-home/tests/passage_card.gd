# SPDX-License-Identifier: GPL-3.0-or-later
extends "atlas_route.gd"
## Use the real helm input chain and the ordinary save, price and receipt.
const L=preload("res://scripts/game_language.gd")
var ship
var nav
var chart
var book
var folder:=OS.get_environment("DECK_DEVICE_SHOTS")

func photo(label:String):
 await frames(3)
 if folder=="" or DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 check(root.get_texture().get_image().save_png(folder.path_join("passage-"+label+".png"))==OK,"Save route card")

func pointer(id:String,touchscreen:=false):
 if DisplayServer.get_name()=="headless":
  book.act(chart,id);await frames(1);return
 await RenderingServer.frame_post_draw
 check(book.face.hits.has(id),"Action exists "+id)
 if not book.face.hits.has(id):return
 var p:Vector2=chart.ui_offset()+book.face.hits[id].get_center()*chart.ui_scale()
 for down in [true,false]:
  if touchscreen:
   var e=InputEventScreenTouch.new();e.position=p;e.index=1;e.pressed=down;root.push_input(e,true)
  else:
   var e=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=down;root.push_input(e,true)
 await frames(1)

func run()->void:
 var language:=OS.get_environment("DECK_LANG")
 if language in L.LANGS:L.choose(L.LANGS.find(language))
 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://fuel-card-"+str(Time.get_ticks_usec())
 ship._load_profile("navigator");ship._pause(false);ship.training.dismiss_intro()
 var f=ship.flight
 var helm=ship.instruments
 nav=f.avionics;chart=helm.chart;book=chart.ticket
 nav.fuel=60.
 nav.world.pay_local(0,50)
 var wallet=ship.computer.wallet
 var split:int=f.Regions.PORT_CONTACT.filter(func(id):return f.Regions.CONTACTS[id].name=="Split Choir")[0]
 ship._open_quick();ship._visit("pilot");await frames(5)
 if ship.dock.visible:ship.dock.choose("back")
 check(ship.walker.seated,"At the helm")
 nav.navigate_to(1)
 helm.open("Local");chart.browse(nav,nav.CATALOG[split].sector);chart.focus=split
 helm.cursor=chart.controls().find("Flight plan")
 check(helm.cursor>=0,"Chart exposes route review")
 press(JOY_BUTTON_B);await frames(4)
 check(book.active and book.choice==1,"Suggest Cinder without plotting it")
 if not book.active:quit(1);return
 await photo("stop")
 press(JOY_BUTTON_DPAD_LEFT);await frames(3)
 check(book.choice==0 and book.bill(chart).get("cost")==6,"Show exact dock quote")
 await photo("direct")
 tap_key(KEY_ESCAPE);await frames(1)
 check(not book.active and nav.target==1 and nav.fuel==60. and wallet.total()==50 and not nav.itinerary.active(),"Back from preview")
 chart.act(chart.controls().find("Flight plan"));await frames(2)
 await pointer("left")
 await pointer("fuel",true)
 await photo("confirm")
 check(book.armed.get("cost")==6 and nav.fuel==60.,"No charge before acceptance")
 tap_key(KEY_ESCAPE)
 check(book.active and book.armed.is_empty() and nav.fuel==60.,"Cancel just the quote")
 await pointer("fuel",true)
 nav.fuel=61.
 await pointer("fuel",true)
 check(book.armed.is_empty() and wallet.total()==50 and nav.fuel==61.,"Stale quote voided")
 nav.fuel=60.;book.rebuild(chart)
 await pointer("fuel")
 await pointer("fuel")
 check(nav.fuel==84. and wallet.total()==44 and nav.world.record.maintenance.size()==1,"Only 24 units bought at the live rate")
 check(book.active and book.armed.is_empty() and book.bill(chart).is_empty() and not f.autopilot.active(),"No takeover or stale action")
 await photo("paid")
 var via:int=book.choices.find_custom(func(o):return o.stops==[11,split])
 check(via>=0,"Cinder still available")
 await pointer("tab/"+str(via))
 await pointer("plot",true)
 check(nav.itinerary.pending==[11,split] and not book.active and helm.page=="" and f.mode==f.Mode.BERTH,"Commit itinerary without launching")
 helm.open("Chart")
 var resume:int=chart.controls().find("Resume trip")
 check(resume>=0 and chart.row(resume,chart.controls().size()).end.y<=589,"Itinerary inside chart")
 chart.act(resume);await frames(1)
 check(book.active and book.selected().stops==[11,split],"Revisit the itinerary")
 tap_key(KEY_ESCAPE)
 helm.open("")
 ship._load_profile("navigator");ship._pause(false)
 check(wallet.total()==44 and nav.fuel==84. and nav.itinerary.pending==[11,split],"Receipt and plan persist together")
 print("PASSAGE CARD: ","PASS" if failures.is_empty() else str(failures))
 quit(int(not failures.is_empty()))
