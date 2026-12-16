# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Private overlays on the public sounding. Stable keys, no new contact IDs.
const R:=preload("egregore_regions.gd")
const RANGE:=220.
const FILES:=[
 {"key":"bell","sector":0,"p":Vector3(1240,380,-1580),"id":894,"title":"A minute early","site":"Slack rope",
 "note":"Two separated peaks can return the same pulse twice. A second peak keeps its distance when you orbit the signal. An echo of a single peak stays behind it.",
 "log":"Keeper's log, 06:59. The bell just rang for seven. I was buttering toast. Yesterday I tied the clapper to the wall. Today I think I'll leave my hand on the rope and see who pulls.",
 "pair":["Belfry","Twin spurs"],"clues":["Find the tower that houses the bell.","The rope goes slack. Two stone teeth are pulling it from below."],
 "find":"Two bells share a rope. A hand on the far end is letting go. In sixty seconds it will be your turn.",
 "choices":["Pull once","Tie a knot"],"ends":["A minute later the keeper writes, ‘Thank you. I slept through eight.’","The rope hangs still. The keeper's next log is dated 06:59 again. This time the toast is cold."]},
 {"key":"fruit","sector":0,"p":Vector3(-7600,710,4250),"id":201,"title":"Winter pears","site":"Glass orchard",
 "note":"Surveyors use the name Conservatory for a tiered ruin with paired walks. Its green tint comes from the chart. It tells you nothing about what still grows there.",
 "log":"A note in a lunch tin. ‘Mum, the pears have come through again. You can tell which ones are ripe. Hold one to your ear. If you hear us in the kitchen, pick it.’ The tin is warm.",
 "pair":["Conservatory","Caldera"],"clues":["Look for a garden under glass.","Through the leaves, a round mouth where a mountain blew its top."],
 "find":"Glass branches grow round a black sun. A small voice inside the largest pear asks if it can come in for supper.",
 "choices":["Pick the pear","Leave it"],"ends":["A spoon clinks against your receiver. The recording of the kitchen now has one more place being laid.","The pear splits. A hundred tiny kitchens light up in the branches, each a little later in the evening."]},
 {"key":"rain","sector":1,"p":Vector3(-1850,460,3180),"id":498,"title":"The dry side","site":"Uphill rain",
 "note":"A delta divides a flow. A weir holds it back. On a sounding, trace the narrow end of a delta to find which way the water used to travel.",
 "log":"Complaint, pump crew. ‘We plugged the leak on Tuesday. Now all the water we ever spilled is going back up. Please find out where. I lost my wedding ring down that sink.’",
 "pair":["River delta","Weir"],"clues":["Begin where a river splits into fingers.","Each finger points upstream to a low dam."],
 "find":"A silver band climbs the rain one drop at a time. The inscription faces out. It reads ‘Tuesday’.",
 "choices":["Divert a drop","Let it climb"],"ends":["An amendment to the complaint. ‘Ring found in tea. Please send a smaller one. I was nineteen then.’","A second band falls up to meet it. The two circle each other above the dam, never quite touching."]},
 {"key":"stars","sector":1,"p":Vector3(6920,930,-4120),"id":300,"title":"The blind astronomer","site":"Tin sky",
 "note":"An orrery is a mechanical sky. Count its levels from the side. Looking straight down can hide an entire floor inside a ring.",
 "log":"Lesson seven, recorded by a pupil. ‘He gave us nails and a sheet of tin. Tap where you think the stars are, he said. I missed the sheet once. He asked me to do it again.’",
 "pair":["Observatory","Orrery"],"clues":["First, the place built to watch the stars.","A tapping sound inside a working model of the heavens."],
 "find":"A child's model sky. One dent floats beyond the rim. A tapping lesson is still in progress on the other side of the tin.",
 "choices":["Tap outside","Tap the rim"],"ends":["The teacher laughs. ‘Good. Now there are two of you out there.’ A second dent shines beside the first.","The tapping stops. A fingertip traces the edge from inside, slowly learning the shape of home."]},
 {"key":"nursery","sector":2,"p":Vector3(2920,570,2030),"id":1092,"title":"Small hours","site":"Cradle line",
 "note":"A Nursery is a name given to an excavation. The survey only confirms a low-gravity core and two approaches. The first crews disagreed over what was raised there.",
 "log":"Night shift handover. ‘Please keep the lights on. The little ones are afraid of the dark. If one starts crying, run a comb along the radiator. Works every time.’ Nobody signed for the shift.",
 "pair":["Nursery","Ridge"],"clues":["Which signal holds the young?","A long stone spine with teeth like a comb."],
 "find":"Seven dark crescents rock in time. The smallest has just opened an eye. The sound coming through the hull is enormous.",
 "choices":["Hum along","Dim the lamp"],"ends":["A low note settles under the noise of the receiver. Seven mouths are trying to match your pitch.","One by one the crescents switch on their own lights. The smallest waits until the others are asleep."]},
 {"key":"boats","sector":2,"p":Vector3(-7940,950,-6250),"id":1686,"title":"Cancelled orders","site":"Paper dock",
 "note":"Reef vaults have paired walks. Inverted archives wind around a central axis. Pilots used to draw the two shapes on opposite sides of the same coin.",
 "log":"Invoice for mooring fees, disputed. ‘Sir, all six vessels were cancelled on the drawing board. Please explain the barnacles on the plans.’ A wet receipt is stapled to the reply.",
 "pair":["Inverted archive","Reef vault"],"clues":["Find the records kept upside down.","The damp pages smell of coral. Find its vault."],
 "find":"Six paper hulls bob at their moorings. One has folded itself a captain. He holds out a bill for six lifetimes of waiting.",
 "choices":["Sign the bill","Fold a tender"],"ends":["The fleet sets sail in a neat column. A seventh berth has been reserved in your handwriting.","The captain steps into the little boat. His first order is for an afternoon off."]},
 {"key":"foot","sector":3,"p":Vector3(-2420,550,-2600),"id":1191,"title":"Somebody has to","site":"Last step",
 "note":"A summit can hide a split in the rock behind it. Rotate the sounding a quarter turn before you trust a single outline.",
 "log":"Trail book. ‘Count the stairs on your way up. If there's one extra on the way down, sit on it. I have been holding it up for years and could use a rest.’ Below, a long row of tally marks.",
 "pair":["Summit","Split cliffs"],"clues":["Start at the very top of a mountain.","Hear footsteps across the gap between two broken cliffs."],
 "find":"A staircase hangs in empty space. Under its lowest step a pair of boots points straight down. The soles are worn through.",
 "choices":["Take a shift","Remove a step"],"ends":["The boots walk away. For the length of a breath the receiver weighs as much as a mountain. Then fresh boots arrive.","The stairs join in a circle. Two bare feet patter round and round, trying out the level ground."]},
 {"key":"window","sector":3,"p":Vector3(9120,820,5170),"id":1983,"title":"Facing inward","site":"Lit window",
 "note":"The archive gets its name from the direction of its spiral. A captain once tried to read the shelves from orbit. Every entry was a date of departure.",
 "log":"A glazier's advice. ‘The glass is fine. Your reflection is renting the other half. Try knocking before you turn on the light.’ Three polite knocks follow, recorded from inside the microphone.",
 "pair":["Split cliffs","Inverted archive"],"clues":["Find the two halves of a broken cliff.","An upside-down room full of records. Look for a lease."],
 "find":"In a square of light someone is reading this very line a little faster than you. Their hand is already on the switch.",
 "choices":["Knock twice","Draw curtains"],"ends":["A third knock completes the greeting. The figure turns the page and leaves the light on for you.","In the dark, two voices say ‘finally’ at exactly the same time. One sounds very much like you."]}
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
