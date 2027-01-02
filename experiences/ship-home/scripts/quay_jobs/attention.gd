# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One local lot in focus. Nothing enters a save, a manifest or the ledger.
## The simulation can skip this lot when matching idle ships or reposting.
const KEY:=&"_quay_reader"

static func present(pc,reader=null)->void:
 var h=pc.ship
 if not h.store.pilot or h.profile=="":return
 h.flight.avionics.world.set_meta(KEY,{"pc":weakref(pc),"reader":weakref(reader if reader else pc),
  "profile":h.profile,"session":h.store.pilot.get_instance_id()})

static func selected(w)->Dictionary:
 if not w.has_meta(KEY):return {}
 var seat:Dictionary=w.get_meta(KEY)
 var pc=seat.pc.get_ref()
 var reader=seat.reader.get_ref()
 if not pc or not reader:return {}
 var lot:Dictionary
 if pc==reader:
  if not pc.visible or pc.page not in [pc.BOARD,pc.WAREHOUSE] or pc.index<0 or pc.index>=pc.items.size():return {}
  if pc is CanvasItem and not pc.is_visible_in_tree():return {}
  if pc.items[pc.index].get("mark_only",false):return {}
  lot=pc.items[pc.index].get("shipment",{})
 else:lot=reader.quay_offer()
 if lot.is_empty() or lot.shared or lot.stage!=0:return {}
 return lot if _local(w,pc,seat,lot) else {}

static func _local(w,pc,seat:Dictionary,lot:Dictionary)->bool:
 var h=pc.ship
 if not is_instance_valid(h) or h.flight.avionics.world!=w or not h.store.pilot:return false
 if h.profile!=seat.profile or h.store.owner!=seat.profile or h.store.pilot.get_instance_id()!=seat.session:return false
 if not h.store.writable or h.crew.bridge.guest or h.crew.seat or h.flight.remote_helm:return false
 return pc.freight_port() in [lot.source,lot.dest] and not pc.visiting() and not pc.use_shared_freight()

# Preserve the local opportunity at an open desk even before the first
# row is selected. Only reading() can hold an already posted lot.
static func browsing(w,lot:Dictionary)->bool:
 if not w.has_meta(KEY):return false
 var seat:Dictionary=w.get_meta(KEY)
 var pc=seat.pc.get_ref()
 if not pc:return false
 if seat.reader.get_ref()!=pc and not selected(w).is_empty():return _local(w,pc,seat,lot)
 if not pc.visible or pc.page not in [pc.BOARD,pc.WAREHOUSE]:return false
 if pc is CanvasItem and not pc.is_visible_in_tree():return false
 return _local(w,pc,seat,lot)

static func reading(w,job:Dictionary)->bool:
 if not w.has_meta(KEY) or job.is_empty() or job.owner!=-1 or job.phase!="open":return false
 var lot:=selected(w)
 return not lot.is_empty() and lot.source==job.source and lot.dest==job.dest and lot.units==job.units \
  and w.Board.freight_id(job)==lot.id
