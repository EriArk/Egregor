# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Display only. The ship remembers a service, never a tally or a reservation.
const Line=preload("../public_line.gd")
const Office=preload("../transit_office.gd")
const L=preload("../game_language.gd")

static func t(words:String)->String:
 return L.t(words,"linden-plans")

static func sign_text(words:String)->String:
 return L.t(words,"port-signs")

static func ready(feed)->bool:
 return feed.office.enabled and feed.account_enabled() and feed.host.active and feed.profile==feed.ship.profile \
  and feed.account_id!="" and feed.account_id==feed.host.dispatch_player \
  and feed.ready_manifest and not feed.read_required and feed.site>=0

# The campaign manifest allows reading before the ship has been issued.
static func read_only(feed)->bool:
 return feed.spending and not feed.outfitting

static func busy(feed)->bool:
 return feed.office.action!="" or feed.ticket!="" or not feed.host.pending.is_empty()

static func current(feed,service:String)->Dictionary:
 if not ready(feed):return {}
 var office=feed.office
 var data:Dictionary=office.state
 if data.get("player_id")!=feed.account_id or data.get("project")!=Office.PROJECT:return {}
 # A failed read retains the previous payload. A failed local save after
 # a confirmed vote does not invalidate the server's reply.
 if office.read_failed:return {}
 if not data.get("done") is Dictionary or not data.get("active") is Dictionary:return {}
 if data.get("phase")=="open":
  # This is the terminal reply. The office stops polling once accepted.
  return data if service in Line.PLANS and data.get("winner")==service else {}
 if data.get("phase") not in ["works","ballot"] or not Line.whole(data.get("left")):return {}
 # Two missed 15 s polling intervals, a closing ballot or an expired lease
 # require a new reading. Never advance the council with the campaign clock.
 if office.remaining(30)==0:return {}
 if (data.phase=="ballot" or data.left!=0) and office.remaining(int(data.left))==0:return {}
 for lease in data.active.values():
  if not lease is Dictionary or not Line.whole(lease.get("left")) or office.remaining(int(lease.left))==0:return {}
 return data

static func tally(data:Dictionary,key:String)->int:
 if data.get("phase") not in ["ballot","open"] or not data.get("options") is Dictionary:return -1
 var value:Variant=data.options.get(key)
 return int(value) if Line.whole(value) and value>=0 else -1

static func may_vote(data:Dictionary,key:String)->bool:
 if data.get("phase")!="ballot" or key not in Line.PLANS or "you" not in data.done.values():return false
 if data.get("choice")==key or (data.get("choice")!="" and data.get("choice") not in Line.PLANS):return false
 for option in Line.PLANS:
  if tally(data,option)<0:return false
 return true

static func badge(data:Dictionary,key:String)->String:
 match data.get("phase",""):
  "":return t("Saved aboard")
  "works":return sign_text("Proposed")
  "open":
   if data.winner==key:return sign_text("In service")
  "ballot":
   if data.choice==key:return sign_text("Your vote")
 var n:=tally(data,key)
 if n<0:return "—"
 return sign_text("1 vote") if n==1 else sign_text("%d votes")%n

static func result(data:Dictionary,key:String)->String:
 var n:=tally(data,key)
 if n<0:return badge(data,key)
 var label:=t("Final tally · %d")%n if data.phase=="open" else t("Votes · %d")%n
 if data.choice==key:label+="  ·  "+sign_text("Your vote")
 return label

# Residents are considering the alternatives, not reporting booked seats.
const VOICES:={
 "local":"Archivist · “I’d like all three of us to change from Reed together.”",
 "research":"Lab tech · “I can wait. Let’s fly around the nests.”",
 "mail":"Fitter · “I’d send the parts ahead and follow after my shift.”"}
static func details(key:String,ballot:bool)->String:
 var interval:=2*Line.period(Line.LINK,key)
 var priority:="Then samples, food, parts." if key=="research" else "Then parts, food, samples."
 var lines:=[t("Each pier · every %d min %02d s")%[interval/60,interval%60],
  t("One seat is held for you."),t("Through cargo goes first."),t(priority)]
 if ballot:lines.push_front(t(VOICES[key]))
 return "\n".join(lines)

static func clock_text(seconds:int)->String:
 return "%02d:%02d:%02d"%[seconds/3600,(seconds/60)%60,seconds%60]
