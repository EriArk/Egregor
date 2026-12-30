# SPDX-License-Identifier: GPL-3.0-or-later
extends "../conversations/page.gd"
## Port and expedition owners keep the camera, reply list and transactions.
const Ledger=preload("ledger.gd")
const Guest=Ledger.Guest

func show(v,title:String,text:String,detail:String,who:String,emotion:="warm",kind:=-1)->void:
 # Keep terms on the same page as a confirmation. Only dialogue gets turns.
 var speech:=[text] if v.confirm else sections(text)
 begin(v.panel,v.ship,who,title,speech,{"note":detail,"mood":emotion,"role":kind,"paginate":not v.confirm})

func person(v,id:int,text:String,detail:String,emotion:="warm")->void:
 var book=v.ship.store.frontier
 show(v,Guest.caption(book,id),text,detail,Guest.identity(id),emotion,Guest.role(book,id))

func greet(v)->void:
 var book=v.ship.store.frontier
 if v.platform.talking>=0:v.platform.dialogue(v)
 elif v.contact=="worker" and v.shop:v.Shops.dialogue(v)
 elif v.contact=="garden":
  var dest:int=v.garden.target
  if dest>=0:
   person(v,dest,Guest.t(Guest.NEED[Guest.role(book,dest)]),book.address(v.id)+"   →   "+book.address(dest),"curious")
  else:
   show(v,v.garden.t("Departure garden"),v.garden.t("No tram to your village? You can ask for a specialist to fly out from here."),book.address(v.id),v.entry.key+"/garden","neutral")

func tick(v,dt:float)->void:
 if not active():return
 if v.menu.is_empty() or locale!=Ledger.Words.current():
  v.close_menu();return
 if v.ship.paused or v.ship.suspended_for_focus:
  silence();return
 step(dt,v.ship.preferences.values)
