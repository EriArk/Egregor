# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One announcement per campaign. The server never needs an individual
## receipt, a route time, or even the outcome of a private conversation.
const PROJECT:="reed-tours-v1"
const RETRY_MS:=60000
const Owner=preload("../supper/receipt.gd")
var open:=false
var _supports:=false
var _next:=0
var _sending:Dictionary={}

func observe(data:Dictionary)->void:
 _supports=data.get("reed_tours") is bool
 if _supports:open=data.reed_tours

func poll(feed,now:int)->bool:
 if not _supports or open or now<_next or not _sending.is_empty():return false
 if not feed.ready_manifest or feed.read_required or not feed.queued.is_empty() or feed.writing:return false
 var h=feed.ship
 var pilot=feed._pilot()
 if not pilot or pilot.actor!=feed.account_id or h.profile!=feed.profile or not pilot.active():return false
 if not Owner.owner(h) or pilot.world!=h.flight.avionics.world:return false
 var book=pilot.world.record
 if book.clock_post.get("choice")!="public" or not book.Courier.question(book):return false
 # Consent is durable before we reach this frame. The bridge verifies
 # expected_player_id and adds the same era as every other dispatch.
 _sending={"profile":feed.profile,"actor":feed.account_id,"pilot":weakref(pilot)}
 _next=now+RETRY_MS
 feed._send("corridor",{"project":PROJECT,"action":"publish"})
 if feed.ticket.is_empty():
  _sending={}
  return false
 return true

func consume(feed,pilot,data:Dictionary,issue:String)->bool:
 if _sending.is_empty():return false
 var owner:Dictionary=_sending
 _sending={}
 # A timeout is ambiguous. The ordinary manifest is authoritative. Never
 # drop through to the council ballot or retry in the same update.
 feed.read_required=true
 feed.ready_manifest=false
 feed.next_poll=0
 if feed._visiting() or not pilot or owner.pilot.get_ref()!=pilot:return true
 if owner.actor!=feed.account_id or owner.profile!=feed.ship.profile or pilot.actor!=owner.actor:return true
 if issue.is_empty() and data.get("project")==PROJECT and data.get("player_id")==owner.actor \
  and is_same(data.get("reed_tours"),true):open=true
 return true
