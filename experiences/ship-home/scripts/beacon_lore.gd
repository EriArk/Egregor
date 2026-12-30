# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Private overlays on the public sounding. Stable keys, no new contact IDs.
const R:=preload("egregore_regions.gd")
const RANGE:=220.
const FILES:=[
 {"key":"bell","sector":0,"p":Vector3(1240,380,-1580),"id":894,"title":"A minute early","site":"Slack rope",
 "note":"Two returns from one pulse. Fly round the signal. If the peaks stay the same distance apart, there are two. A lone peak trails its echo right behind it.",
 "log":"Keeper’s log, 06:59. Seven just struck. Caught me buttering my toast. Yesterday I tied the clapper to the wall. Today I’ll keep a hand on the rope. Let’s see who tugs first.",
 "pair":["Belfry","Twin spurs"],"clues":["Where does a bell hang? Start with the tower.","Slack in the rope. Look down. Two teeth of stone are tugging at it."],
 "find":"One rope runs between two bells. At the far end, fingers uncurl. In sixty seconds it’s your turn.",
 "choices":["Pull once","Tie a knot"],"ends":["A minute later, a line in the keeper’s hand. ‘Thank you. Slept right through the eight o’clock bell.’","Not a twitch from the rope. The keeper’s next entry begins at 06:59 again. This time the toast has gone cold."]},
 {"key":"fruit","sector":0,"p":Vector3(-7600,710,4250),"id":201,"title":"Winter pears","site":"Glass orchard",
 "note":"Paired walks on several tiers? A surveyor will mark those ruins ‘Conservatory’. The green is the mapmaker’s doing. You’ll have to go and see what grows there.",
 "log":"A scrap of paper in a lunch tin. ‘Mum, we’ve got pears again! To see if one’s ripe, put it to your ear. Can you hear us in the kitchen? Pick that one.’ The tin is warm.",
 "pair":["Conservatory","Caldera"],"clues":["Where would you put a garden that needs a roof of glass?","Through the leaves you see a round hollow where a mountaintop blew away."],
 "find":"Glass branches curl round a black sun. From inside the biggest pear a small voice asks, ‘Can I come in for supper?’",
 "choices":["Pick the pear","Leave it"],"ends":["A spoon clinks against the receiver. In the kitchen recording you can hear a place being set for one more.","The pear splits open. A hundred tiny kitchens light up among the branches. In each one the evening is a little further along."]},
 {"key":"rain","sector":1,"p":Vector3(-1850,460,3180),"id":498,"title":"The dry side","site":"Uphill rain",
 "note":"At a delta the water fans out. At a weir it backs up. On the sounding, find the narrow end of the delta. That’s where the water came from.",
 "log":"Complaint from the pump crew. ‘We fixed the leak on Tuesday. Every drop we ever spilled is going back up. Could you find out where to? I lost my wedding ring down that sink.’",
 "pair":["River delta","Weir"],"clues":["Start where one river spreads into many fingers.","Every finger points back upstream. There’s a low dam there."],
 "find":"A silver ring climbs from raindrop to raindrop. The engraving is on the outside. ‘Tuesday.’",
 "choices":["Divert a drop","Let it climb"],"ends":["A note added to the complaint. ‘Found the ring in my tea. Could you send a smaller one? I was nineteen then.’","A second ring falls upwards to meet it. Over the dam they go round and round, always a hair’s breadth apart."]},
 {"key":"stars","sector":1,"p":Vector3(6920,930,-4120),"id":300,"title":"The blind astronomer","site":"Tin sky",
 "note":"An orrery is a sky you can set in motion. Count the tiers from the side. From above, a single ring can swallow a whole floor.",
 "log":"Lesson seven, a pupil’s recording. ‘He handed round nails and a sheet of tin. Tap where you think a star might be. Once I missed the tin altogether. He said, do that again.’",
 "pair":["Observatory","Orrery"],"clues":["First find the place where people keep watch on the stars.","Hear the tapping? It’s coming from inside a moving model of the sky."],
 "find":"A child’s tin sky. One dent hangs in midair beyond the edge. On the other side of the sheet the tapping lesson is still going on.",
 "choices":["Tap outside","Tap the rim"],"ends":["The teacher laughs. ‘Good. Now there are two of you out there.’ Another dent glints beside the first.","The tapping falls silent. From the inside, a fingertip feels its way along the rim, learning the shape of home."]},
 {"key":"nursery","sector":2,"p":Vector3(2920,570,2030),"id":1092,"title":"Small hours","site":"Cradle line",
 "note":"The first crews called this dig the Nursery. They never agreed on what grew up here. The survey confirms a low-gravity core and two ways in. That’s all.",
 "log":"Night shift. ‘Leave the lights on, please. The little ones are scared of the dark. If one cries, run a comb down the radiator. Never fails.’ No one signed in.",
 "pair":["Nursery","Ridge"],"clues":["Which signal would you follow to find the little ones?","A long ridge of stone. Run your eye along its teeth, like a comb."],
 "find":"Seven dark crescents rock together. The smallest opens one eye. A sound big enough to fill the ship comes through the hull.",
 "choices":["Hum along","Dim the lamp"],"ends":["Under the hiss of the receiver, one long low note. Seven little mouths are trying to sing it back to you.","One by one the crescents light their own lamps. The smallest waits until all the others are asleep."]},
 {"key":"boats","sector":2,"p":Vector3(-7940,950,-6250),"id":1686,"title":"Cancelled orders","site":"Paper dock",
 "note":"Pilots used to sketch a Reef vault on one face of a coin and an Inverted archive on the other. Look for paired walks on the reef side, a spiral round an axis on the back.",
 "log":"Mooring fees, disputed. ‘Sir, we scrapped all six vessels at the drawing board. Kindly explain the barnacles on the drawings.’ A wet receipt is stapled to the reply.",
 "pair":["Inverted archive","Reef vault"],"clues":["Where do they file the records upside down?","Wet pages, a smell of coral. Look for the vault on the reef."],
 "find":"Six paper hulls tug at their lines. One has folded itself a captain. He presents a bill for six lifetimes spent waiting.",
 "choices":["Sign the bill","Fold a tender"],"ends":["The fleet sails out in single file. Someone has booked a seventh berth. The handwriting is yours.","The captain steps aboard the little boat and gives his first order. He’s taking the afternoon off."]},
 {"key":"foot","sector":3,"p":Vector3(-2420,550,-2600),"id":1191,"title":"Somebody has to","site":"Last step",
 "note":"A mountain can hide a cleft right behind its summit. Before you settle for one unbroken outline, turn the sounding a quarter turn.",
 "log":"In the trail book. ‘Count the steps going up. If you find an extra one on the way down, sit on it. I’ve been holding it up for years. I could do with a rest.’ Below, a long row of tally marks.",
 "pair":["Summit","Split cliffs"],"clues":["Look for the very top of the mountain first.","Two cliffs split apart. Footsteps sound across the gap."],
 "find":"A flight of stairs hangs in empty space. Under the bottom step a pair of boots points straight down. Daylight shows through both soles.",
 "choices":["Take a shift","Remove a step"],"ends":["The boots walk off. For one breath the receiver weighs as much as a mountain. Then another pair of boots comes on duty.","The last stair meets the first. Round and round patter two bare feet, trying out what it’s like to walk on level ground."]},
 {"key":"window","sector":3,"p":Vector3(9120,820,5170),"id":1983,"title":"Facing inward","site":"Lit window",
 "note":"The archive takes its name from the way the spiral winds. A captain once tried reading the shelves from orbit. Every entry was a date of departure.",
 "log":"The glazier’s advice. ‘Nothing wrong with the glass. Your reflection rents the other half. You might knock before you put the light on.’ Three polite knocks, from inside the microphone.",
 "pair":["Split cliffs","Inverted archive"],"clues":["A cliff broke in two. Find both halves.","Where would they keep a lease? Try the room where the files hang upside down."],
 "find":"In the lit square someone is reading this very sentence. A little faster than you. Their hand is on the switch already.",
 "choices":["Knock twice","Draw curtains"],"ends":["From the other side comes the third knock. The figure turns the page and leaves the light on for you.","In the dark, two voices say ‘At last’ in perfect unison. One of them sounds remarkably like yours."]}
]

static func valid(book:Variant) -> bool:
 if not book is Dictionary or book.size()>FILES.size():return false
 for key in book:
  var v=book[key]
  if not (v is int or v is float) or not (v>=1 and v<=5) or v!=int(v):return false
  if not FILES.any(func(story):return story.key==key):return false
 return true

static func stage(a,s:Dictionary) -> int:return int(a.world.beacons.get(s.key,0))

static func lookup(a,id:int) -> Dictionary:
 for s in FILES:
  if s.id==id and stage(a,s)>0:return s
 return {}

static func position_of(s:Dictionary) -> Vector3:return R.ORIGINS[s.sector]+s.p

static func blocked(f,s:Dictionary,scan:bool) -> String:
 var a=f.avionics
 if f.remote_helm or a.transit>0 or a.charge>0:return "Helm unavailable"
 if not a.enabled[2]:return "Switch sensors on"
 if scan:
  if f.mode!=f.Mode.FLYING:return "Launch to scan"
  if a.sector!=s.sector or f.location.distance_to(position_of(s))>RANGE:return "Fly within 220 m"
 if not a.save_campaign.is_valid():return "Storage offline"
 return ""

static func record(f,s:Dictionary,signal_name:String="",answer:int=-1) -> String:
 var a=f.avionics
 var n:=stage(a,s)
 if n>=4:return "Transmission ended"
 var reason:=blocked(f,s,n==0)
 if reason!="":return reason
 if n==0 and (signal_name!="" or answer!=-1):return "Scan beacon first"
 if n in [1,2] and (signal_name!=s.pair[n-1] or answer!=-1):return "No match. Try another signal."
 if n==3 and (signal_name!=s.site or answer not in [0,1]):return "Locate the new signal"
 var book:Dictionary=a.world.beacons
 book[s.key]=n+1 if n<3 else 4+answer
 if not a.save_campaign.call():
  if n==0:book.erase(s.key)
  else:book[s.key]=n
  return "Save failed. Try again."
 return ""

static func tint(n:int) -> Color:
 return Color("a1e7ff") if n==0 else (Color("ffce88") if n<4 else (Color("85edc1") if n==4 else Color("d4adff")))

static func reveal(plan,s:Dictionary,n:int) -> void:
 if s.is_empty() or n<3 or plan.id!=s.id or plan.settled:return
 plan.echoes.append({"kind":"memory","key":s.key,"label":s.site,"p":Vector3(0,18000,0),
  "tint":tint(n),"turn":0.,"tilt":0.})
