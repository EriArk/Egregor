# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Forward only confirmed contacts to the standalone host, and only while
## the pilot wants Friends. No names, chats or credentials in a world visit.
const LIMIT=512
var loaded:=false
var active:=false
var _serial:=0
var _pending:=false
var _renew:=0
var _until:=0
var _failed:=false

func _invalidate():
 _serial=maxi(_serial+1,Time.get_ticks_usec())
 _pending=false;_renew=0;_until=0;_failed=false

func roster_changed():
 loaded=true
 _invalidate()

func revoke(link):
 loaded=false
 _stop(link)

func _stop(link):
 if not active:return
 active=false
 _invalidate()
 if link.account:link._vault("friends",{"subject":link.account,"serial":_serial,"friends":[]})

func _refresh(link,now:int):
 _serial=maxi(_serial+1,Time.get_ticks_usec())
 var stamp=_serial
 _pending=true
 var ids=link.address_book.keys()
 ids.erase(link.account)
 ids.sort()
 var result=await link._vault("friends",{"subject":link.account,"serial":stamp,"friends":ids.slice(0,LIMIT)})
 if _serial!=stamp:return
 _pending=false
 _failed=result.get("ok")!=true
 _renew=now+(4000 if _failed else 10000)
 _until=0 if _failed else now+20000

# An empty reason permits the requested policy. Otherwise play locally until
# the bridge confirms a current snapshot, without changing the saved setting.
func reason(link,wanted:bool)->String:
 if not wanted:
  _stop(link)
  return ""
 if not link.native_field():return "Restart Egregore"
 if link.state!="linked":return "Restoring Fluxer" if link.state=="restoring" else "Connect Fluxer"
 if not link.online:return "Reconnecting"
 if not loaded:return "Refresh contacts" if link.detail else "Syncing contacts"
 if link.address_book.is_empty():
  _stop(link)
  return "Add a friend"
 active=true
 var now=Time.get_ticks_msec()
 if not _pending and now>=_renew:_refresh(link,now)
 if now<_until:return ""
 return "Retrying access" if _failed else "Syncing contacts"
